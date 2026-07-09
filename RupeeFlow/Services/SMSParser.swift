import Foundation

public struct ParsedTransaction {
    public var amount: Double
    public var date: Date
    public var merchant: String
    public var paymentMethod: String // "UPI", "Credit Card", "Bank Transfer"
    public var paymentDetail: String // e.g., "HDFC 1234", "SBI A/c 5678"
    public var isDebit: Bool
    public var isOTP: Bool
    public var otpCode: String?
}

public final class SMSParser {
    
    /// Parses an Indian bank SMS transaction message using advanced heuristics and regex patterns.
    public static func parse(smsBody: String) -> ParsedTransaction? {
        let text = smsBody.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        
        let lowercased = text.lowercased()
        
        // 1. Detect and ignore bill notices / due reminders / statements
        let isBillNotice = (lowercased.contains("bill of") && (lowercased.contains("is due") || lowercased.contains("due on") || lowercased.contains("due date"))) ||
                           lowercased.contains("bill due") ||
                           lowercased.contains("due reminder") ||
                           lowercased.contains("minimum due") ||
                           (lowercased.contains("statement") && lowercased.contains("due date")) ||
                           lowercased.contains("payment due")
        if isBillNotice {
            return nil
        }
        
        // 2. Detect and ignore internal transfers (bank-to-bank self transfers)
        let isInternalTransfer = (lowercased.contains("debited") && lowercased.contains("credited")) ||
                                 lowercased.contains("internal transfer") ||
                                 lowercased.contains("self transfer") ||
                                 lowercased.contains("transfer to self") ||
                                 lowercased.contains("transfer to own") ||
                                 lowercased.contains("own a/c")
        if isInternalTransfer {
            return nil
        }
        
        // 3. Detect if it's an OTP message
        let (isOTP, otpCode) = detectOTP(text: text)
        
        // 4. Extract Amount using advanced Context Candidate Scoring
        guard let amount = extractAmount(text: text) else {
            // If it's an OTP message we might still want to parse it even without debit flags
            if isOTP {
                return ParsedTransaction(
                    amount: 0.0,
                    date: Date(),
                    merchant: extractMerchant(text: text) ?? "Authentication",
                    paymentMethod: "Security",
                    paymentDetail: extractBankName(text: text) ?? "SMS Alert",
                    isDebit: false,
                    isOTP: true,
                    otpCode: otpCode
                )
            }
            return nil
        }
        
        // 5. Detect Debit/Credit
        let isDebit = detectDebit(text: text)
        
        // 6. Detect Payment Method & Detail
        let (paymentMethod, paymentDetail) = detectPaymentDetails(text: text)
        
        // 7. Extract Merchant
        let merchant = extractMerchant(text: text) ?? "Unknown Merchant"
        
        return ParsedTransaction(
            amount: amount,
            date: Date(),
            merchant: merchant,
            paymentMethod: paymentMethod,
            paymentDetail: paymentDetail,
            isDebit: isDebit,
            isOTP: isOTP,
            otpCode: otpCode
        )
    }
    
    // MARK: - Core Parser Helpers
    
    private static func detectOTP(text: String) -> (Bool, String?) {
        let otpKeywords = ["otp", "one time password", "verification code", "verification otp", "code is"]
        let lowercased = text.lowercased()
        
        let hasOTPKeyword = otpKeywords.contains { keyword in
            lowercased.contains(keyword)
        }
        
        if hasOTPKeyword {
            // Attempt to extract numeric code (usually 4-6 digits)
            let otpPattern = "\\b(\\d{4,6})\\b"
            if let regex = try? NSRegularExpression(pattern: otpPattern, options: []),
               let match = regex.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)) {
                if let range = Range(match.range(at: 1), in: text) {
                    return (true, String(text[range]))
                }
            }
            return (true, nil)
        }
        
        return (false, nil)
    }
    
    private static func extractAmount(text: String) -> Double? {
        // Regex supporting formats: "Rs 150.00", "Rs. 1,500.25", "INR 500", "INR. 2,000", "Rs.500"
        let pattern = "(?i)(?:Rs|INR|MRP)\\.?\\s*([\\d,]+\\.?\\d{0,2})"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        
        let nsText = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
        
        guard !matches.isEmpty else { return nil }
        
        var candidates: [(amount: Double, score: Int)] = []
        
        for match in matches {
            guard match.numberOfRanges > 1 else { continue }
            let amountRange = match.range(at: 1)
            let fullRange = match.range(at: 0)
            
            let amountStr = nsText.substring(with: amountRange)
                .replacingOccurrences(of: ",", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            guard let amount = Double(amountStr) else { continue }
            
            // Look at context window up to 35 characters preceding the match
            let start = max(0, fullRange.location - 35)
            let len = min(35, fullRange.location)
            let context = nsText.substring(with: NSRange(location: start, length: len)).lowercased()
            
            var score = 100 // baseline
            
            // Penalize balance or credit limit context
            let balanceKeywords = ["balance", "bal", "limit", "avl", "avail", "passbook", "holding", "valuation"]
            if balanceKeywords.contains(where: { context.contains($0) }) {
                score -= 80
            }
            
            // Reward transaction action context
            let transactionKeywords = ["contribution of", "received", "debited", "spent", "paid", "transferred", "withdrawn", "payment of", "purchase of", "charges", "value of"]
            if transactionKeywords.contains(where: { context.contains($0) }) {
                score += 50
            }
            
            candidates.append((amount, score))
        }
        
        // Choose candidate with highest priority score
        if let best = candidates.sorted(by: { $0.score > $1.score }).first {
            return best.amount
        }
        
        return nil
    }
    
    private static func detectDebit(text: String) -> Bool {
        let lowercased = text.lowercased()
        
        let creditKeywords = ["credited", "received", "deposited", "added to", "refunded", "received contribution"]
        let debitKeywords = ["debited", "spent", "paid", "withdrawn", "sent to", "transferred", "payment of", "purchase of"]
        
        // Check for credit keywords first to avoid false-positive debit matches
        if creditKeywords.contains(where: { lowercased.contains($0) }) {
            return false
        }
        
        if debitKeywords.contains(where: { lowercased.contains($0) }) {
            return true
        }
        
        // Default to debit for transaction alerts if undefined
        return true
    }
    
    private static func detectPaymentDetails(text: String) -> (method: String, detail: String) {
        let lowercased = text.lowercased()
        let bankName = extractBankName(text: text) ?? "Bank Account"
        
        // 1. Credit Card detection
        if lowercased.contains("card") || lowercased.contains("cc") {
            let cardSuffix = extractCardOrAcSuffix(text: text) ?? "CC"
            return ("Credit Card", "\(bankName) (\(cardSuffix))")
        }
        
        // 2. UPI detection
        if lowercased.contains("upi") || lowercased.contains("vpa") || lowercased.contains("@") || lowercased.contains("phonepe") || lowercased.contains("gpay") || lowercased.contains("paytm") {
            let acSuffix = extractCardOrAcSuffix(text: text)
            let details = acSuffix != nil ? "\(bankName) (A/c \(acSuffix!))" : bankName
            return ("UPI", details)
        }
        
        // 3. Standard Bank Account Debit / Transfer
        let acSuffix = extractCardOrAcSuffix(text: text) ?? "A/c"
        return ("Bank Transfer", "\(bankName) (A/c \(acSuffix))")
    }
    
    private static func extractBankName(text: String) -> String? {
        let banks = [
            "HDFC": ["hdfc"],
            "ICICI": ["icici"],
            "SBI": ["sbi", "state bank"],
            "Axis Bank": ["axis"],
            "Kotak": ["kotak"],
            "Paytm Bank": ["paytm"],
            "IndusInd": ["indusind"],
            "Citi": ["citi"],
            "Amex": ["amex", "american express"],
            "IDFC First": ["idfc"],
            "Federal Bank": ["federal"],
            "HSBC": ["hsbc"],
            "PNB": ["pnb", "punjab national"]
        ]
        
        let lowercased = text.lowercased()
        for (bankName, keywords) in banks {
            for keyword in keywords {
                if lowercased.contains(keyword) {
                    return bankName
                }
            }
        }
        
        return nil
    }
    
    private static func extractCardOrAcSuffix(text: String) -> String? {
        // Match numbers, dashes, dots, stars followed by 4-6 digits, e.g. XXX...XX0698, XXX....560698
        let patterns = [
            "(?i)(?:ending\\s*(?:in|with)?\\s*|ending\\s+|xx|\\.\\.\\.|[xX*\\.]+)(\\d{4,6})",
            "(?i)a/c\\s*(?:no\\.?)?\\s*[xX*\\.\\-]*(\\d{4,6})",
            "(?i)card\\s*(?:no\\.?)?\\s*[xX*\\.\\-]*(\\d{4,6})"
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: []),
               let match = regex.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)) {
                if let range = Range(match.range(at: 1), in: text) {
                    let digits = String(text[range])
                    if digits.count >= 4 {
                        return String(digits.suffix(4)) // ALWAYS take the last 4 digits to normalize!
                    }
                    return digits
                }
            }
        }
        
        return nil
    }
    
    private static func extractMerchant(text: String) -> String? {
        // Regex looking for patterns like:
        // "spent ... at MERCHANT on 24-May-26"
        // "transferred to MERCHANT"
        // "paid to MERCHANT"
        // "towards MERCHANT"
        let patterns = [
            "(?i)ist\\s+([A-Z0-9\\s&#\\.\\-]+?)\\s+(?:avl|bal|limit|not\\s+you|sms)",
            "(?i)\\b\\d{2}-\\d{2}-\\d{2,4}\\s+\\d{2}:\\d{2}(?::\\d{2})?\\s*(?:ist)?\\s+([A-Z0-9\\s&#\\.\\-]+?)\\s+(?:avl|bal|limit|not\\s+you|sms)",
            "(?i)spent\\s+(?:on|at|in)?\\s*(?:[\\d,\\.]+)?\\s*(?:at|in)\\s+([^\\son]+)",
            "(?i)paid\\s+to\\s+([^\\s]+)",
            "(?i)transferred\\s+to\\s+([^\\s]+)",
            "(?i)\\bto\\s+([^\\s]+)",
            "(?i)towards\\s+([^\\s]+)",
            "(?i)txn\\s+at\\s+([^\\s]+)",
            "(?i)info\\*([^\\s]+)"
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: []),
               let match = regex.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)) {
                if let range = Range(match.range(at: 1), in: text) {
                    var merchantName = String(text[range])
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    
                    // Clean up trailing characters/punctuation
                    merchantName = merchantName.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:-*"))
                    
                    // Avoid matching numeric reference IDs
                    if Double(merchantName) == nil && merchantName.count > 2 {
                        return merchantName.uppercased()
                    }
                }
            }
        }
        
        // Fallback: Check if we can identify common merchants directly from keywords
        let commonMerchants = ["ZOMATO", "SWIGGY", "AMAZON", "FLIPKART", "UBER", "OLA", "NETFLIX", "SPOTIFY", "GROWW", "NPS", "PPF", "CRED"]
        let upperText = text.uppercased()
        for merchant in commonMerchants {
            if upperText.contains(merchant) {
                return merchant
            }
        }
        
        return nil
    }
}
