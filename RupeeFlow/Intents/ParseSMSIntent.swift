import Foundation
import AppIntents
import SwiftData

@available(iOS 17.0, macOS 14.0, watchOS 10.0, tvOS 17.0, *)
public struct ParseSMSTransactionIntent: AppIntent {
    public static var title: LocalizedStringResource = "Parse Transaction SMS"
    public static var description = IntentDescription("Parses incoming Indian transaction SMS messages and automatically logs them locally in RupeeFlow.")

    @Parameter(title: "SMS Text", description: "The raw text of the incoming SMS message received.")
    public var smsText: String

    @Parameter(title: "Sender ID", description: "The sender info or number (e.g., AD-HDFCBK).", default: nil)
    public var sender: String?

    public init() {}
    
    public init(smsText: String, sender: String? = nil) {
        self.smsText = smsText
        self.sender = sender
    }

    @MainActor
    public func perform() async throws -> some ReturnsValue<String> {
        guard !smsText.isEmpty else {
            return .result(value: "No SMS content provided.")
        }
        
        // 1. Run Parser
        guard let parsed = SMSParser.parse(smsBody: smsText) else {
            return .result(value: "SMS content did not match any transactional patterns.")
        }
        
        // OTP Guard: Log but treat differently, or skip
        if parsed.isOTP {
            return .result(value: "Detected OTP from \(parsed.paymentDetail). Skipped logging to prevent double counting.")
        }
        
        // Credit (Inflow) Handling: Ignore from spends, auto-add to investments if investment-related
        if !parsed.isDebit {
            let lower = smsText.lowercased()
            let isInv = lower.contains("ppf") || lower.contains("nps") || lower.contains("groww") || lower.contains("mutual fund") || lower.contains("fixed deposit") || lower.contains(" fd ") || lower.contains("provident fund") || lower.contains("investment")
            
            if isInv {
                do {
                    let schema = Schema([Transaction.self, Investment.self, InvestmentContribution.self, RecurringTransaction.self])
                    let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
                    let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
                    let context = container.mainContext
                    
                    var assetType = "PPF"
                    var assetName = "PPF Account"
                    
                    if lower.contains("nps") {
                        assetType = "NPS"
                        assetName = "NPS Portfolio"
                    } else if lower.contains("groww") || lower.contains("mutual fund") {
                        assetType = "GROWW_MUTUAL_FUND"
                        assetName = "Groww Mutual Funds"
                    } else if lower.contains("fd") || lower.contains("fixed deposit") {
                        assetType = "GROWW_STOCK"
                        assetName = "Fixed Deposits"
                    }
                    
                    let descriptor = FetchDescriptor<Investment>()
                    let existingInvs = (try? context.fetch(descriptor)) ?? []
                    var targetInv = existingInvs.first { $0.type == assetType }
                    
                    if targetInv == nil {
                        let newInv = Investment(type: assetType, name: assetName, currentBalance: 0.0)
                        context.insert(newInv)
                        targetInv = newInv
                    }
                    
                    if let inv = targetInv {
                        let contribution = InvestmentContribution(
                            date: parsed.date,
                            amount: parsed.amount,
                            notes: "Auto-logged from SMS: \(parsed.merchant)"
                        )
                        inv.contributions.append(contribution)
                        inv.currentBalance += parsed.amount
                        
                        try context.save()
                        BackupManager.triggerBackup(modelContext: context)
                        
                        let currencyFormatter = NumberFormatter()
                        currencyFormatter.numberStyle = .currency
                        currencyFormatter.currencyCode = "INR"
                        let formattedAmount = currencyFormatter.string(from: NSNumber(value: parsed.amount)) ?? "₹\(parsed.amount)"
                        
                        return .result(value: "Auto-added contribution of \(formattedAmount) to your \(inv.name) portfolio. Bypassed spends ledger!")
                    }
                } catch {
                    return .result(value: "Failed to write investment contribution: \(error.localizedDescription)")
                }
            }
            
            return .result(value: "Ignored standard bank credit alert of ₹\(parsed.amount) to keep spends ledger accurate.")
        }
        
        // 2. Initialize SwiftData Container
        do {
            let schema = Schema([Transaction.self, Investment.self, InvestmentContribution.self, RecurringTransaction.self])
            // Store locally in the app's standard documents directory
            let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            let context = container.mainContext
            
            // 3. Deduplication Check (within 5 minutes / 300 seconds)
            let parsedDate = parsed.date
            let parsedAmount = parsed.amount
            
            let txnDescriptor = FetchDescriptor<Transaction>()
            if let existingTxns = try? context.fetch(txnDescriptor) {
                let duplicate = existingTxns.first { existing in
                    existing.amount == parsedAmount &&
                    abs(existing.date.timeIntervalSince(parsedDate)) < 300 &&
                    !existing.isOTP
                }
                
                if let dup = duplicate {
                    // Enrich existing transaction with better parsed info
                    if (dup.merchant == "Unknown Merchant" || dup.merchant.lowercased() == "unknown") && parsed.merchant != "Unknown Merchant" {
                        dup.merchant = parsed.merchant
                    }
                    if (dup.paymentDetail.contains("Bank Account") || dup.paymentDetail == "SMS Alert") && !parsed.paymentDetail.contains("Bank Account") {
                        dup.paymentDetail = parsed.paymentDetail
                        dup.paymentMethod = parsed.paymentMethod
                    }
                    try? context.save()
                    BackupManager.triggerBackup(modelContext: context)
                    return .result(value: "Deduplicated: Transaction for ₹\(parsed.amount) already logged. Merged details successfully!")
                }
            }
            
            // 4. Create Transaction
            let transaction = Transaction(
                amount: parsed.amount,
                date: parsed.date,
                merchant: parsed.merchant,
                category: parsed.paymentMethod == "Credit Card" ? "Card Spend" : "General",
                paymentMethod: parsed.paymentMethod,
                paymentDetail: parsed.paymentDetail,
                rawSMS: smsText,
                isOTP: parsed.isOTP
            )
            
            // 5. Insert and Save to SQLite
            context.insert(transaction)
            try context.save()
            
            // 5. Trigger secure Keychain backup
            BackupManager.triggerBackup(modelContext: context)
            
            // Start Apple native Dynamic Island Live Activity
            LiveActivityManager.shared.startLiveActivity(
                merchant: parsed.merchant,
                amount: parsed.amount,
                paymentDetail: parsed.paymentDetail
            )
            
            let currencyFormatter = NumberFormatter()
            currencyFormatter.numberStyle = .currency
            currencyFormatter.currencyCode = "INR"
            let formattedAmount = currencyFormatter.string(from: NSNumber(value: parsed.amount)) ?? "₹\(parsed.amount)"
            
            return .result(value: "Successfully logged: \(formattedAmount) spent at \(parsed.merchant) using \(parsed.paymentDetail).")
            
        } catch {
            return .result(value: "Failed to write transaction to database: \(error.localizedDescription)")
        }
    }
}

// Conforming to AppShortcutsProvider so that it is instantly visible in the Shortcuts App
@available(iOS 17.0, macOS 14.0, *)
public struct RupeeFlowShortcutsProvider: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ParseSMSTransactionIntent(),
            phrases: [
                "Log transaction in \(.applicationName)",
                "Process SMS in \(.applicationName)"
            ],
            shortTitle: "Parse SMS",
            systemImageName: "indianrupeesign.circle"
        )
    }
}
