import SwiftUI
import SwiftData
import Combine

@main
struct RupeeFlowApp: App {
    // Standard SwiftData Model Container
    let container: ModelContainer
    
    init() {
        do {
            let schema = Schema([Transaction.self, Investment.self, InvestmentContribution.self, RecurringTransaction.self])
            let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            
            // Restore from Keychain backup if the app was reinstalled
            let containerRef = container
            Task { @MainActor in
                _ = BackupManager.restoreIfEmpty(modelContext: containerRef.mainContext)
            }
        } catch {
            fatalError("Could not initialize SwiftData Model Container: \(error)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            MainTabView()
                .preferredColorScheme(.dark) // Lock to premium dark mode
        }
        .modelContainer(container)
    }
    
    // Seed helper for premium user experience immediately upon open
    @MainActor
    private func seedSampleDataIfEmpty() {
        let context = container.mainContext
        
        // Check if transactions are empty
        let txnDescriptor = FetchDescriptor<Transaction>()
        let investmentDescriptor = FetchDescriptor<Investment>()
        
        guard let existingTxns = try? context.fetch(txnDescriptor), existingTxns.isEmpty else {
            return
        }
        
        // 1. Seed Transactions (simulating Indian UPI and Credit Card spends)
        let sampleTransactions = [
            Transaction(
                amount: 320.00,
                date: Calendar.current.date(byAdding: .hour, value: -3, to: Date()) ?? Date(),
                merchant: "ZOMATO",
                category: "Food",
                paymentMethod: "UPI",
                paymentDetail: "HDFC (A/c xx1234)"
            ),
            Transaction(
                amount: 4500.00,
                date: Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date(),
                merchant: "AMAZON INDIA",
                category: "Shopping",
                paymentMethod: "Credit Card",
                paymentDetail: "ICICI Amazon Pay (CC 9876)"
            ),
            Transaction(
                amount: 80.00,
                date: Calendar.current.date(byAdding: .day, value: -2, to: Date()) ?? Date(),
                merchant: "GPAY*AMRIT CHAI",
                category: "Drinks",
                paymentMethod: "UPI",
                paymentDetail: "SBI (A/c xx5678)"
            ),
            Transaction(
                amount: 1450.00,
                date: Calendar.current.date(byAdding: .day, value: -4, to: Date()) ?? Date(),
                merchant: "SWIGGY INSTAMART",
                category: "Groceries",
                paymentMethod: "UPI",
                paymentDetail: "HDFC (A/c xx1234)"
            ),
            Transaction(
                amount: 25000.00,
                date: Calendar.current.date(byAdding: .day, value: -6, to: Date()) ?? Date(),
                merchant: "LANDLORD RENT",
                category: "Rent",
                paymentMethod: "Bank Transfer",
                paymentDetail: "HDFC (A/c xx1234)"
            )
        ]
        
        for txn in sampleTransactions {
            context.insert(txn)
        }
        
        // 2. Seed Investments (Groww Stocks, Mutual Funds, PPF, NPS)
        guard let existingInvestments = try? context.fetch(investmentDescriptor), existingInvestments.isEmpty else {
            return
        }
        
        let sampleInvestments = [
            Investment(
                type: "GROWW_STOCK",
                name: "HDFC Bank Ltd",
                units: 12.0,
                averageBuyPrice: 1480.0,
                currentPrice: 1540.0
            ),
            Investment(
                type: "GROWW_MUTUAL_FUND",
                name: "Parag Parikh Flexi Cap Fund",
                units: 145.23,
                averageBuyPrice: 58.2,
                currentPrice: 66.8
            ),
            Investment(
                type: "PPF",
                name: "SBI PPF Account",
                currentBalance: 150000.0
            ),
            Investment(
                type: "NPS",
                name: "NPS Tier 1 Scheme G",
                currentBalance: 85000.0
            )
        ]
        
        for inv in sampleInvestments {
            context.insert(inv)
            
            // Log initial contribution
            let contrib = InvestmentContribution(amount: inv.currentBalance, notes: "Initial portfolio import")
            inv.contributions.append(contrib)
        }
        
        try? context.save()
    }
}

// MARK: - Main Tab View Wrapper

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var selectedTab = 0
    
    @Query(sort: \Transaction.date, order: .reverse)
    private var transactions: [Transaction]
    
    private let mockTimer = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()
    
    @State private var isIslandExpanded = false
    @State private var customMerchantName = ""
    @State private var showIsland = false
    @State private var activeTxnId: UUID? = nil
    
    private var pendingReviewTransactions: [Transaction] {
        transactions.filter { ($0.category == "Uncategorized" || $0.category == "General" || $0.category == "Card Spend" || $0.category == "UPI Spends") && !$0.isOTP }
    }
    
    private var livePendingTransactions: [Transaction] {
        pendingReviewTransactions.filter { Date().timeIntervalSince($0.date) < 300 }
    }
    
    init() {
        // Standard styling for dark-themed navigation & Tab Bar
        UITabBar.appearance().unselectedItemTintColor = UIColor(Theme.textSecondary)
        UITabBar.appearance().backgroundColor = UIColor(Theme.surface)
    }
    
    private func checkAndTriggerIsland() {
        if let firstPending = livePendingTransactions.first {
            activeTxnId = firstPending.id
            customMerchantName = firstPending.merchant == "Unknown Merchant" ? "" : firstPending.merchant
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7, blendDuration: 0)) {
                showIsland = true
            }
        } else {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7, blendDuration: 0)) {
                showIsland = false
                isIslandExpanded = false
            }
        }
    }
    
    private func checkForMockSMS() {
        let fileManager = FileManager.default
        guard let docsDir = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let mockURL = docsDir.appendingPathComponent("mock_sms.txt")
        
        if fileManager.fileExists(atPath: mockURL.path) {
            guard let smsText = try? String(contentsOf: mockURL, encoding: .utf8) else { return }
            
            // Delete immediately
            try? fileManager.removeItem(at: mockURL)
            
            let trimmedText = smsText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedText.isEmpty else { return }
            
            if let parsed = SMSParser.parse(smsBody: trimmedText) {
                if !parsed.isOTP {
                    if !parsed.isDebit {
                        // Credit handling
                        let lower = trimmedText.lowercased()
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
                                    notes: "Auto-logged from CLI mock_sms"
                                )
                                inv.contributions.append(contribution)
                                inv.currentBalance += parsed.amount
                                try? modelContext.save()
                                BackupManager.triggerBackup(modelContext: modelContext)
                            }
                        }
                    } else {
                        // Spend debit handling (with deduplication)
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
                            if (dup.merchant == "Unknown Merchant" || dup.merchant.lowercased() == "unknown") && parsed.merchant != "Unknown Merchant" {
                                dup.merchant = parsed.merchant
                            }
                            if (dup.paymentDetail.contains("Bank Account") || dup.paymentDetail == "SMS Alert") && !parsed.paymentDetail.contains("Bank Account") {
                                dup.paymentDetail = parsed.paymentDetail
                                dup.paymentMethod = parsed.paymentMethod
                            }
                            try? modelContext.save()
                            BackupManager.triggerBackup(modelContext: modelContext)
                        } else {
                            let newTxn = Transaction(
                                amount: parsed.amount,
                                date: parsed.date,
                                merchant: parsed.merchant,
                                category: parsed.paymentMethod == "Credit Card" ? "Card Spend" : "UPI Spends",
                                paymentMethod: parsed.paymentMethod,
                                paymentDetail: parsed.paymentDetail,
                                rawSMS: trimmedText,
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
                        }
                    }
                }
            }
        }
    }
    
    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selectedTab) {
                DashboardView()
                    .tabItem {
                        Label("Dashboard", systemImage: "square.grid.2x2.fill")
                    }
                    .tag(0)
                
                TransactionListView()
                    .tabItem {
                        Label("Ledger", systemImage: "list.bullet.rectangle.fill")
                    }
                    .tag(1)
                
                InvestmentTrackerView()
                    .tabItem {
                        Label("Investments", systemImage: "chart.pie.fill")
                    }
                    .tag(2)
                
                ShortcutsSetupView()
                    .tabItem {
                        Label("Shortcuts Setup", systemImage: "slider.horizontal.3")
                    }
                    .tag(3)
            }
            .tint(Theme.accentCyan)
            
            // Premium Dynamic Island Overlay
            if showIsland, let firstPending = livePendingTransactions.first(where: { $0.id == activeTxnId }) ?? livePendingTransactions.first {
                dynamicIslandView(for: firstPending)
                    .padding(.top, 12)
                    .transition(.asymmetric(
                        insertion: .move(edge: .top).combined(with: .opacity),
                        removal: .move(edge: .top).combined(with: .opacity)
                    ))
                    .zIndex(99)
            }
        }
        .onAppear {
            // Process any due recurring transactions when tab view opens
            RecurringTransaction.processRecurring(modelContext: modelContext)
            checkAndTriggerIsland()
        }
        .onChange(of: livePendingTransactions.count) { _, _ in
            checkAndTriggerIsland()
        }
        .onReceive(mockTimer) { _ in
            checkForMockSMS()
        }
    }
    
    @ViewBuilder
    private func dynamicIslandView(for transaction: Transaction) -> some View {
        VStack(spacing: 0) {
            if isIslandExpanded {
                // EXPANDED STATE (Dynamic Island stretches beautifully into a micro-editor card)
                VStack(spacing: 12) {
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "indianrupeesign.circle.fill")
                                .font(.title3)
                                .foregroundColor(Theme.accentCyan)
                                .shadow(color: Theme.accentCyan.opacity(0.4), radius: 6)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("New Spend Alert")
                                    .font(.system(.caption2, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                    .fontWeight(.bold)
                                Text("₹\(transaction.amount, specifier: "%.0f") via \(transaction.paymentDetail)")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundColor(.white)
                                    .fontWeight(.semibold)
                            }
                        }
                        
                        Spacer()
                        
                        // Close button to collapse
                        Button {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                                isIslandExpanded = false
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(Color.white.opacity(0.4))
                                .font(.system(size: 20))
                        }
                    }
                    
                    // Quick input field with glowing borders
                    HStack(spacing: 8) {
                        TextField("Name Merchant (e.g. Kariman Sah)", text: $customMerchantName)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.08))
                            .cornerRadius(10)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Theme.accentCyan.opacity(0.3), lineWidth: 1)
                            )
                        
                        // Approve & Save Button
                        Button {
                            let name = customMerchantName.trimmingCharacters(in: .whitespacesAndNewlines)
                            transaction.merchant = name.isEmpty ? "Unknown Merchant" : name
                            
                            // Remove from review by updating categories
                            if transaction.category == "Uncategorized" || transaction.category == "General" || transaction.category == "Card Spend" || transaction.category == "UPI Spends" {
                                if transaction.paymentMethod == "Credit Card" {
                                    transaction.category = "Card Spend Reviewed"
                                } else if transaction.paymentMethod == "UPI" {
                                    transaction.category = "UPI Spend Reviewed"
                                } else {
                                    transaction.category = "General Spend"
                                }
                            }
                            
                            try? modelContext.save()
                            BackupManager.triggerBackup(modelContext: modelContext)
                            
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                                isIslandExpanded = false
                                showIsland = false
                            }
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.system(.footnote, design: .rounded).bold())
                                .foregroundColor(.black)
                                .frame(width: 32, height: 32)
                                .background(Theme.mainGradient)
                                .clipShape(Circle())
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            } else {
                // COLLAPSED PILLED STATE (Floats elegantly like standard native Dynamic Island)
                HStack(spacing: 8) {
                    Image(systemName: "indianrupeesign.circle.fill")
                        .foregroundColor(Theme.accentCyan)
                        .font(.system(size: 16))
                        .shadow(color: Theme.accentCyan.opacity(0.4), radius: 4)
                    
                    Text("Spend Needs Name")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundColor(.white)
                        .fontWeight(.bold)
                    
                    Spacer()
                    
                    // Small pulsating neon notification dot
                    Circle()
                        .fill(Theme.primaryGlow)
                        .frame(width: 8, height: 8)
                        .shadow(color: Theme.primaryGlow.opacity(0.8), radius: 3)
                }
                .padding(.horizontal, 16)
                .frame(height: 40)
            }
        }
        .frame(maxWidth: isIslandExpanded ? .infinity : 190)
        .padding(.horizontal, isIslandExpanded ? 16 : 0)
        .background(Color.black)
        .cornerRadius(isIslandExpanded ? 24 : 20)
        .overlay(
            RoundedRectangle(cornerRadius: isIslandExpanded ? 24 : 20)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.5), radius: 10, y: 5)
        .onTapGesture {
            if !isIslandExpanded {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                    isIslandExpanded = true
                }
            }
        }
    }
}
