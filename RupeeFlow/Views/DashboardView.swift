import SwiftUI
import SwiftData
import Charts

public struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    
    // Fetch all transactions, sorted by date (newest first)
    @Query(sort: \Transaction.date, order: .reverse)
    private var transactions: [Transaction]
    
    @State private var showingAddManualTransaction = false
    @State private var showingQuickSMSImport = false
    @State private var reviewingTransaction: Transaction? = nil
    
    // Dynamic trend range selection: "7 Days", "30 Days", "This Month"
    @State private var selectedTrendRange = "7 Days"
    
    public init() {}
    
    // Helper: Filter transactions needing review (Uncategorized or General)
    private var pendingReviewTransactions: [Transaction] {
        transactions.filter { ($0.category == "Uncategorized" || $0.category == "General" || $0.category == "Card Spend" || $0.category == "UPI Spends") && !$0.isOTP }
    }
    
    // Helper: Filter transactions for the selected trend range
    private var trendTransactions: [Transaction] {
        let calendar = Calendar.current
        let limitDate: Date
        switch selectedTrendRange {
        case "30 Days":
            limitDate = calendar.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        case "This Month":
            limitDate = calendar.date(from: calendar.dateComponents([.year, .month], from: Date())) ?? Date()
        default: // "7 Days"
            limitDate = calendar.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        }
        return transactions.filter { $0.date >= limitDate && !$0.isOTP }
    }
    
    // Helper: Total spending in the selected range
    private var totalTrendSpend: Double {
        trendTransactions.reduce(0) { $0 + $1.amount }
    }
    
    // Dynamic Budget limit based on range selection
    private var rangeBudgetLimit: Double {
        switch selectedTrendRange {
        case "30 Days": return 100000.0
        case "This Month": return 100000.0
        default: return 25000.0 // 7 Days
        }
    }
    
    // Helper: Spending breakdown by payment method for Charting
    private struct ChartDataPoint: Identifiable {
        let id = UUID()
        let day: String
        let amount: Double
        let method: String
    }
    
    private var chartData: [ChartDataPoint] {
        let calendar = Calendar.current
        let dateFormatter = DateFormatter()
        
        let rangeLimit: Int
        if selectedTrendRange == "7 Days" {
            rangeLimit = 7
            dateFormatter.dateFormat = "E" // Mon, Tue
        } else if selectedTrendRange == "30 Days" {
            rangeLimit = 30
            dateFormatter.dateFormat = "d MMM" // 24 May
        } else {
            // This Month
            let components = calendar.dateComponents([.day], from: Date())
            rangeLimit = components.day ?? 30
            dateFormatter.dateFormat = "d" // Just day number
        }
        
        var points: [ChartDataPoint] = []
        
        for i in (0..<rangeLimit).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -i, to: Date()) else { continue }
            let label = dateFormatter.string(from: date)
            
            let dayTxns = trendTransactions.filter { calendar.isDate($0.date, inSameDayAs: date) }
            
            let upiAmount = dayTxns.filter { $0.paymentMethod == "UPI" }.reduce(0.0) { $0 + $1.amount }
            let cardAmount = dayTxns.filter { $0.paymentMethod == "Credit Card" }.reduce(0.0) { $0 + $1.amount }
            let transferAmount = dayTxns.filter { $0.paymentMethod == "Bank Transfer" }.reduce(0.0) { $0 + $1.amount }
            
            if upiAmount > 0 { points.append(ChartDataPoint(day: label, amount: upiAmount, method: "UPI")) }
            if cardAmount > 0 { points.append(ChartDataPoint(day: label, amount: cardAmount, method: "Cards")) }
            if transferAmount > 0 { points.append(ChartDataPoint(day: label, amount: transferAmount, method: "Transfers")) }
            
            if upiAmount == 0 && cardAmount == 0 && transferAmount == 0 {
                // To keep the chart clean, only push empty days for short 7-day range
                if rangeLimit == 7 {
                    points.append(ChartDataPoint(day: label, amount: 0.0, method: "UPI"))
                }
            }
        }
        
        return points
    }
    
    // Helper: Dynamic stats per payment channel
    private func spendFor(method: String) -> Double {
        trendTransactions.filter { $0.paymentMethod == method }.reduce(0.0) { $0 + $1.amount }
    }
    
    public var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            
            // Overlapping premium mesh background
            RadialGradient(
                colors: [Theme.primaryGlow.opacity(0.15), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 400
            )
            .ignoresSafeArea()
            
            RadialGradient(
                colors: [Theme.accentCyan.opacity(0.08), .clear],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 450
            )
            .ignoresSafeArea()
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 24) {
                    headerSection
                    
                    if !pendingReviewTransactions.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(Theme.accentCyan)
                                Text("\(pendingReviewTransactions.count) Spends Need Review")
                                    .font(.system(.subheadline, design: .rounded))
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                Spacer()
                            }
                            
                            Text("Some parsed SMS messages need a category or details complete. Tap to review:")
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                            
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(pendingReviewTransactions.prefix(5)) { txn in
                                        Button {
                                            reviewingTransaction = txn
                                        } label: {
                                            HStack(spacing: 8) {
                                                Text(txn.merchant)
                                                    .font(.system(.caption, design: .rounded))
                                                    .fontWeight(.bold)
                                                    .foregroundColor(.white)
                                                Text("₹\(txn.amount, specifier: "%.0f")")
                                                    .font(.system(.caption, design: .rounded))
                                                    .foregroundColor(Theme.accentCyan)
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(Theme.surfaceSecondary)
                                            .cornerRadius(10)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10)
                                                    .stroke(Theme.accentCyan.opacity(0.3), lineWidth: 1)
                                            )
                                        }
                                    }
                                }
                            }
                        }
                        .padding(18)
                        .glassCardStyle()
                        .padding(.horizontal)
                        .transition(.scale.combined(with: .opacity))
                    }
                    
                    weeklySpentCard
                    trendsChartSection
                    categorySpendsGrid
                    recentSpendsSection
                }
                .padding(.bottom, 100)
            }
        }
        .sheet(isPresented: $showingQuickSMSImport) {
            // Simulator sheet for interactive testing
            SMSImportSimulatorSheet()
        }
        .sheet(isPresented: $showingAddManualTransaction) {
            AddManualTransactionSheet()
        }
        .sheet(item: $reviewingTransaction) { txn in
            TransactionDetailSheet(transaction: txn)
        }
    }
    
    // MARK: - Subviews
    
    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Welcome Back")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
                Text("RupeeFlow Dashboard")
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textPrimary)
            }
            Spacer()
            
            HStack(spacing: 12) {
                // Manual add shortcut
                Button {
                    showingAddManualTransaction = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundColor(Theme.accentCyan)
                        .padding(8)
                        .background(Theme.accentCyan.opacity(0.12))
                        .clipShape(Circle())
                }
                
                // SMS simulator shortcut
                Button {
                    showingQuickSMSImport = true
                } label: {
                    Image(systemName: "bolt.horizontal.circle.fill")
                        .font(.title)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Theme.accentCyan, Theme.surfaceSecondary)
                }
            }
        }
        .padding(.horizontal)
    }
    
    private var weeklySpentCard: some View {
        let title: String
        let subtitle: String
        switch selectedTrendRange {
        case "30 Days":
            title = "30-Day Budget Status"
            subtitle = "Spent over the last 30 days"
        case "This Month":
            title = "Monthly Budget Status"
            subtitle = "Spent during this calendar month"
        default:
            title = "Weekly Budget Status"
            subtitle = "Spent over the last 7 days"
        }
        
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(.caption, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(Theme.accentCyan)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Theme.primaryGlow.opacity(0.2))
                        .cornerRadius(12)
                    
                    Text("₹\(totalTrendSpend, specifier: "%.2f")")
                        .font(.system(.largeTitle, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text(subtitle)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                }
                Spacer()
                
                // Circular progress indicator relative to dynamic limit
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 8)
                        .frame(width: 70, height: 70)
                    
                    Circle()
                        .trim(from: 0.0, to: min(totalTrendSpend / rangeBudgetLimit, 1.0))
                        .stroke(
                            Theme.mainGradient,
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .frame(width: 70, height: 70)
                        .rotationEffect(.degrees(-90))
                    
                    Text("\(min(Int((totalTrendSpend / rangeBudgetLimit) * 100), 100))%")
                        .font(.system(.caption, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(Theme.textPrimary)
                }
            }
        }
        .padding(24)
        .glassCardStyle()
        .padding(.horizontal)
    }
    
    private var trendsChartSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Spending Trends")
                    .font(.system(.headline, design: .rounded))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                
                Picker("Range", selection: $selectedTrendRange.animation()) {
                    Text("7D").tag("7 Days")
                    Text("30D").tag("30 Days")
                    Text("Month").tag("This Month")
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }
            
            if trendTransactions.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.largeTitle)
                        .foregroundColor(Theme.textSecondary.opacity(0.5))
                    Text("No transactions logged in this range")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 180)
                .glassCardStyle()
            } else {
                Chart {
                    ForEach(chartData) { point in
                        BarMark(
                            x: .value("Date", point.day),
                            y: .value("Amount", point.amount)
                        )
                        .foregroundStyle(by: .value("Method", point.method))
                        .cornerRadius(4)
                    }
                }
                .chartForegroundStyleScale([
                    "UPI": Theme.primaryGlow,
                    "Cards": Theme.accentCyan,
                    "Transfers": Color.purple
                ])
                .frame(height: 200)
                .chartXAxis {
                    AxisMarks(values: .automatic) { _ in
                        AxisValueLabel()
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .automatic) { _ in
                        AxisGridLine().foregroundStyle(Color.white.opacity(0.04))
                        AxisValueLabel()
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .padding(20)
        .glassCardStyle()
        .padding(.horizontal)
    }
    
    private var categorySpendsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
            CategorySpentMiniCard(
                title: "UPI Spends",
                amount: spendFor(method: "UPI"),
                icon: "iphone.radiowaves.left.and.right",
                color: Theme.primaryGlow
            )
            
            CategorySpentMiniCard(
                title: "Credit Cards",
                amount: spendFor(method: "Credit Card"),
                icon: "creditcard.fill",
                color: Theme.accentCyan
            )
        }
        .padding(.horizontal)
    }
    
    private var recentSpendsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Spending")
                    .font(.system(.headline, design: .rounded))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
            }
            .padding(.horizontal)
            
            if transactions.isEmpty {
                VStack(spacing: 8) {
                    Text("No transactions captured yet")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                    Text("Setup your SMS Shortcuts or add one manually below.")
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(Theme.textSecondary.opacity(0.7))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
                .glassCardStyle()
                .padding(.horizontal)
            } else {
                VStack(spacing: 0) {
                    ForEach(transactions.prefix(5)) { txn in
                        RecentTransactionRow(transaction: txn)
                        if txn.id != transactions.prefix(5).last?.id {
                            Divider()
                                .background(Color.white.opacity(0.05))
                                .padding(.leading, 64)
                        }
                    }
                }
                .glassCardStyle()
                .padding(.horizontal)
            }
        }
    }
    
    // MARK: - Supporting Component Views
    
    struct CategorySpentMiniCard: View {
        let title: String
        let amount: Double
        let icon: String
        let color: Color
        
        var body: some View {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.15))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: icon)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundColor(color)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                    Text("₹\(amount, specifier: "%.2f")")
                        .font(.system(.subheadline, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(Theme.textPrimary)
                }
                Spacer()
            }
            .padding(16)
            .glassCardStyle()
        }
    }
    
    struct RecentTransactionRow: View {
        let transaction: Transaction
        
        var body: some View {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(transaction.paymentMethod == "Credit Card" ? Theme.accentCyan.opacity(0.1) : Theme.primaryGlow.opacity(0.1))
                        .frame(width: 48, height: 48)
                    
                    Image(systemName: transaction.paymentMethod == "Credit Card" ? "creditcard.fill" : "iphone.radiowaves.left.and.right")
                        .foregroundColor(transaction.paymentMethod == "Credit Card" ? Theme.accentCyan : Theme.primaryGlow)
                        .font(.system(.subheadline))
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(transaction.merchant)
                        .font(.system(.subheadline, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text(transaction.paymentDetail)
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    Text("₹\(transaction.amount, specifier: "%.2f")")
                        .font(.system(.subheadline, design: .rounded))
                        .fontWeight(.bold)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text(transaction.date, style: .date)
                        .font(.system(.caption2, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }
    
    // MARK: - Dummy Play Sandbox SMS Import Sheet
    
    struct SMSImportSimulatorSheet: View {
        @Environment(\.modelContext) private var modelContext
        @Environment(\.dismiss) private var dismiss
        @State private var smsText = ""
        @State private var resultMessage = ""
        @State private var showingResult = false
        
        var body: some View {
            NavigationStack {
                ZStack {
                    Theme.background.ignoresSafeArea()
                    
                    VStack(spacing: 24) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("SMS Parser Playground")
                                .font(.system(.title2, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.textPrimary)
                            
                            Text("Paste a transactional SMS from HDFC, ICICI, SBI or any UPI notification to test how the on-device parser behaves.")
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                        }
                        .padding(.top)
                        
                        // Input Text Area
                        TextEditor(text: $smsText)
                            .padding(12)
                            .background(Theme.surfaceSecondary)
                            .cornerRadius(16)
                            .foregroundColor(.white)
                            .frame(height: 150)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                            )
                        
                        // Sample Buttons
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Try Sample Messages:")
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                            
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    SampleSMSButton(title: "HDFC Card debit") {
                                        smsText = "INR 12,500 spent on HDFC Bank Credit Card ending 9999 at AMAZON INDIA on 24-05-26. Avail Limit INR 85,000."
                                    }
                                    SampleSMSButton(title: "SBI UPI debited") {
                                        smsText = "Dear Customer, SBI A/c XX1234 debited for Rs 1200.00 on 24-May-26 towards UPI Ref 67890 to Zomato."
                                    }
                                    SampleSMSButton(title: "OTP Alert") {
                                        smsText = "OTP for transaction of Rs.450.00 at Swiggy is 654321. OTP is valid for 5 mins. Do not share."
                                    }
                                }
                            }
                        }
                        
                        // Perform Parse Action
                        Button {
                            if let parsed = SMSParser.parse(smsBody: smsText) {
                                if parsed.isOTP {
                                    resultMessage = "Detected OTP for ₹\(parsed.amount) at \(parsed.merchant). OTPs are isolated to prevent double counting."
                                } else if !parsed.isDebit {
                                    // Credit handling
                                    let lower = smsText.lowercased()
                                    let isInv = lower.contains("ppf") || lower.contains("nps") || lower.contains("groww") || lower.contains("mutual fund") || lower.contains("fixed deposit") || lower.contains(" fd ") || lower.contains("provident fund") || lower.contains("investment")
                                    
                                    if isInv {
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
                                        let existingInvs = (try? modelContext.fetch(descriptor)) ?? []
                                        var targetInv = existingInvs.first { $0.type == assetType }
                                        
                                        if targetInv == nil {
                                            let newInv = Investment(type: assetType, name: assetName, currentBalance: 0.0)
                                            modelContext.insert(newInv)
                                            targetInv = newInv
                                        }
                                        
                                        if let inv = targetInv {
                                            let contribution = InvestmentContribution(
                                                date: parsed.date,
                                                amount: parsed.amount,
                                                notes: "Auto-logged from SMS Sandbox"
                                            )
                                            inv.contributions.append(contribution)
                                            inv.currentBalance += parsed.amount
                                            
                                            try? modelContext.save()
                                            BackupManager.triggerBackup(modelContext: modelContext)
                                            resultMessage = "Auto-added contribution of ₹\(parsed.amount) to your \(inv.name) portfolio. Bypassed spends!"
                                        }
                                    } else {
                                        resultMessage = "Ignored standard bank credit alert of ₹\(parsed.amount) to keep spends ledger accurate."
                                    }
                                } else {
                                    // Deduplication Check (within 5 minutes / 300 seconds)
                                    let parsedDate = parsed.date
                                    let parsedAmount = parsed.amount
                                    let txnDescriptor = FetchDescriptor<Transaction>()
                                    let existingTxns = (try? modelContext.fetch(txnDescriptor)) ?? []
                                    let duplicate = existingTxns.first { existing in
                                        existing.amount == parsedAmount &&
                                        abs(existing.date.timeIntervalSince(parsedDate)) < 300 &&
                                        !existing.isOTP
                                    }
                                    
                                    if let dup = duplicate {
                                        // Enrich details
                                        if (dup.merchant == "Unknown Merchant" || dup.merchant.lowercased() == "unknown") && parsed.merchant != "Unknown Merchant" {
                                            dup.merchant = parsed.merchant
                                        }
                                        if (dup.paymentDetail.contains("Bank Account") || dup.paymentDetail == "SMS Alert") && !parsed.paymentDetail.contains("Bank Account") {
                                            dup.paymentDetail = parsed.paymentDetail
                                            dup.paymentMethod = parsed.paymentMethod
                                        }
                                        try? modelContext.save()
                                        BackupManager.triggerBackup(modelContext: modelContext)
                                        resultMessage = "Deduplicated: Transaction for ₹\(parsed.amount) already logged. Merged details successfully!"
                                    } else {
                                        let newTxn = Transaction(
                                            amount: parsed.amount,
                                            date: parsed.date,
                                            merchant: parsed.merchant,
                                            category: parsed.paymentMethod == "Credit Card" ? "Card Spend" : "UPI Spends",
                                            paymentMethod: parsed.paymentMethod,
                                            paymentDetail: parsed.paymentDetail,
                                            rawSMS: smsText,
                                            isOTP: parsed.isOTP
                                        )
                                        modelContext.insert(newTxn)
                                        try? modelContext.save()
                                        
                                        // Trigger Apple native Dynamic Island Live Activity
                                        LiveActivityManager.shared.startLiveActivity(
                                            merchant: parsed.merchant,
                                            amount: parsed.amount,
                                            paymentDetail: parsed.paymentDetail
                                        )
                                        resultMessage = "Logged ₹\(parsed.amount) spent at \(parsed.merchant) using \(parsed.paymentDetail) successfully in SQLite!"
                                    }
                                }
                            } else {
                                resultMessage = "Failed to parse. SMS text format not supported."
                            }
                            showingResult = true
                        } label: {
                            Text("Process SMS")
                                .font(.system(.headline, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(Theme.mainGradient)
                                .cornerRadius(27)
                        }
                        .disabled(smsText.isEmpty)
                        .opacity(smsText.isEmpty ? 0.6 : 1.0)
                        
                        if showingResult {
                            Text(resultMessage)
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundColor(resultMessage.contains("successfully") ? Theme.successEmerald : .orange)
                                .multilineTextAlignment(.center)
                                .padding()
                                .background(Theme.surfaceSecondary.opacity(0.5))
                                .cornerRadius(12)
                                .transition(.scale)
                        }
                        
                        Spacer()
                    }
                    .padding()
                }
                .navigationTitle("SMS Engine Simulator")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Dismiss") {
                            dismiss()
                        }
                        .foregroundColor(Theme.accentCyan)
                    }
                }
            }
        }
    }
    
    struct SampleSMSButton: View {
        let title: String
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                Text(title)
                    .font(.system(.caption, design: .rounded))
                    .foregroundColor(Theme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Theme.surfaceSecondary)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            }
        }
    }
}
