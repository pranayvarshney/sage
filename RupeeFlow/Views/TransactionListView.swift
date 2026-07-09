import SwiftUI
import SwiftData
import PhotosUI

public struct TransactionListView: View {
    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \Transaction.date, order: .reverse)
    private var allTransactions: [Transaction]
    
    @Query(sort: \RecurringTransaction.nextDueDate, order: .forward)
    private var allRecurringTransactions: [RecurringTransaction]
    
    @State private var searchText = ""
    @State private var selectedFilter = "All" // "All", "Credit Card", "UPI", "Bank Transfer"
    @State private var selectedSubFilter: String? = nil
    @State private var selectedTransaction: Transaction? = nil
    @State private var showingAddManualTransaction = false
    @State private var dateFilter = "All Time" // "All Time", "This Week", "This Month", "Last 30 Days"
    @State private var sortBy = "Newest" // "Newest", "Oldest", "Highest Amount", "Lowest Amount"
    
    public init() {}
    
    private var availableSubFilters: [String] {
        guard selectedFilter != "All" && selectedFilter != "Recurring" else { return [] }
        let details = allTransactions
            .filter { $0.paymentMethod == selectedFilter && !$0.isOTP }
            .map { $0.paymentDetail }
        return Array(Set(details)).sorted()
    }
    
    private var filteredTransactions: [Transaction] {
        let now = Date()
        let txns = allTransactions.filter { txn in
            // Search text check
            let matchesSearch = searchText.isEmpty ||
                txn.merchant.localizedCaseInsensitiveContains(searchText) ||
                txn.paymentDetail.localizedCaseInsensitiveContains(searchText) ||
                (txn.notes?.localizedCaseInsensitiveContains(searchText) ?? false)
            
            // Filter check
            let matchesFilter = selectedFilter == "All" || txn.paymentMethod == selectedFilter
            
            // Sub-filter check
            let matchesSubFilter = selectedSubFilter == nil || txn.paymentDetail == selectedSubFilter
            
            // Exclude OTPs from standard ledger unless searched specifically
            let isNormalTxn = !txn.isOTP
            
            // Date Filter Check
            let matchesDate: Bool
            switch dateFilter {
            case "This Week":
                if let aWeekAgo = Calendar.current.date(byAdding: .day, value: -7, to: now) {
                    matchesDate = txn.date >= aWeekAgo
                } else {
                    matchesDate = true
                }
            case "This Month":
                if let aMonthAgo = Calendar.current.date(byAdding: .month, value: -1, to: now) {
                    matchesDate = txn.date >= aMonthAgo
                } else {
                    matchesDate = true
                }
            case "Last 30 Days":
                if let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: now) {
                    matchesDate = txn.date >= thirtyDaysAgo
                } else {
                    matchesDate = true
                }
            default: // "All Time"
                matchesDate = true
            }
            
            return matchesSearch && matchesFilter && matchesSubFilter && isNormalTxn && matchesDate
        }
        
        // Sorting Logic
        switch sortBy {
        case "Oldest":
            return txns.sorted { $0.date < $1.date }
        case "Highest Amount":
            return txns.sorted { $0.amount > $1.amount }
        case "Lowest Amount":
            return txns.sorted { $0.amount < $1.amount }
        default: // "Newest"
            return txns.sorted { $0.date > $1.date }
        }
    }
    
    public var body: some View {
        NavigationStack {
            ZStack {
                // PREMIUM DESIGN BACKDROP: Overlapping mesh gradients
                Theme.background.ignoresSafeArea()
                
                RadialGradient(
                    colors: [Theme.primaryGlow.opacity(0.12), .clear],
                    center: .topLeading,
                    startRadius: 0,
                    endRadius: 350
                )
                .ignoresSafeArea()
                
                RadialGradient(
                    colors: [Theme.accentCyan.opacity(0.08), .clear],
                    center: .bottomTrailing,
                    startRadius: 0,
                    endRadius: 400
                )
                .ignoresSafeArea()
                
                VStack(spacing: 16) {
                    // SEARCH BAR (Premium custom design)
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(Theme.textSecondary)
                        TextField("Search merchants, cards, or notes...", text: $searchText)
                            .foregroundColor(.white)
                            .tint(Theme.accentCyan)
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(Theme.textSecondary)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Theme.surfaceSecondary.opacity(0.6))
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .padding(.horizontal)
                    
                    // HORIZONTAL FILTER CHIPS
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            FilterChip(title: "All Spends", isSelected: selectedFilter == "All") {
                                withAnimation {
                                    selectedFilter = "All"
                                    selectedSubFilter = nil
                                }
                            }
                            FilterChip(title: "UPI", isSelected: selectedFilter == "UPI") {
                                withAnimation {
                                    selectedFilter = "UPI"
                                    selectedSubFilter = nil
                                }
                            }
                            FilterChip(title: "Credit Cards", isSelected: selectedFilter == "Credit Card") {
                                withAnimation {
                                    selectedFilter = "Credit Card"
                                    selectedSubFilter = nil
                                }
                            }
                            FilterChip(title: "Bank Transfers", isSelected: selectedFilter == "Bank Transfer") {
                                withAnimation {
                                    selectedFilter = "Bank Transfer"
                                    selectedSubFilter = nil
                                }
                            }
                            FilterChip(title: "Perpetual Spends", isSelected: selectedFilter == "Recurring") {
                                withAnimation {
                                    selectedFilter = "Recurring"
                                    selectedSubFilter = nil
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    // SUB-FILTERS
                    if selectedFilter != "All" && !availableSubFilters.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                SubFilterChip(title: "All \(selectedFilter)s", isSelected: selectedSubFilter == nil) {
                                    withAnimation {
                                        selectedSubFilter = nil
                                    }
                                }
                                ForEach(availableSubFilters, id: \.self) { subFilter in
                                    SubFilterChip(title: subFilter, isSelected: selectedSubFilter == subFilter) {
                                        withAnimation {
                                            selectedSubFilter = subFilter
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    
                    // DATE & SORT FILTER BAR (Premium glassmorphic picker row)
                    HStack(spacing: 12) {
                        // Date Filter Menu
                        Menu {
                            Button("All Time") {
                                withAnimation { dateFilter = "All Time" }
                            }
                            Button("This Week") {
                                withAnimation { dateFilter = "This Week" }
                            }
                            Button("This Month") {
                                withAnimation { dateFilter = "This Month" }
                            }
                            Button("Last 30 Days") {
                                withAnimation { dateFilter = "Last 30 Days" }
                            }
                        } label: {
                            HStack {
                                Image(systemName: "calendar")
                                    .foregroundColor(Theme.accentCyan)
                                Text(dateFilter)
                                    .fontWeight(.semibold)
                                Image(systemName: "chevron.down")
                                    .font(.caption2)
                            }
                            .font(.system(.caption, design: .rounded))
                            .foregroundColor(Theme.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Theme.surfaceSecondary.opacity(0.6))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                            )
                        }
                        
                        Spacer()
                        
                        // Sort By Menu
                        Menu {
                            Button("Newest First") {
                                withAnimation { sortBy = "Newest" }
                            }
                            Button("Oldest First") {
                                withAnimation { sortBy = "Oldest" }
                            }
                            Button("Highest Spend") {
                                withAnimation { sortBy = "Highest Amount" }
                            }
                            Button("Lowest Spend") {
                                withAnimation { sortBy = "Lowest Amount" }
                            }
                        } label: {
                            HStack {
                                Image(systemName: "arrow.up.and.down.text.horizontal")
                                    .foregroundColor(Theme.primaryGlow)
                                Text(sortBy == "Newest" ? "Newest" : sortBy == "Oldest" ? "Oldest" : sortBy == "Highest Amount" ? "Highest Spend" : "Lowest Spend")
                                    .fontWeight(.semibold)
                                Image(systemName: "chevron.down")
                                    .font(.caption2)
                            }
                            .font(.system(.caption, design: .rounded))
                            .foregroundColor(Theme.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Theme.surfaceSecondary.opacity(0.6))
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                            )
                        }
                    }
                    .padding(.horizontal)
                    
                    // LEDGER LIST
                    if selectedFilter == "Recurring" {
                        if allRecurringTransactions.isEmpty {
                            VStack(spacing: 16) {
                                Image(systemName: "repeat.circle")
                                    .font(.system(size: 48))
                                    .foregroundColor(Theme.textSecondary.opacity(0.4))
                                Text("No perpetual spends setup")
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                Text("Add a manual spend and toggle 'Make Recurring' to see your perpetual rules here.")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundColor(Theme.textSecondary.opacity(0.7))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal)
                            }
                            .frame(maxHeight: .infinity)
                        } else {
                            ScrollView(.vertical, showsIndicators: false) {
                                LazyVStack(spacing: 12) {
                                    ForEach(allRecurringTransactions) { rec in
                                        RecurringCardRow(recurring: rec)
                                    }
                                }
                                .padding(.horizontal)
                                .padding(.bottom, 100)
                            }
                        }
                    } else if filteredTransactions.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 48))
                                .foregroundColor(Theme.textSecondary.opacity(0.4))
                            Text("No matching transactions")
                                .font(.system(.headline, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredTransactions) { txn in
                                    Button {
                                        selectedTransaction = txn
                                    } label: {
                                        LedgerCardRow(transaction: txn)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                            .padding(.horizontal)
                            .padding(.bottom, 100)
                        }
                    }
                }
                .padding(.top, 10)
            }
            .navigationTitle("Ledger")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddManualTransaction = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                                .fontWeight(.semibold)
                            Text("Add Spend")
                                .font(.system(.subheadline, design: .rounded))
                                .fontWeight(.bold)
                        }
                        .foregroundColor(Theme.accentCyan)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Theme.accentCyan.opacity(0.12))
                        .cornerRadius(16)
                    }
                }
            }
            .sheet(item: $selectedTransaction) { txn in
                TransactionDetailSheet(transaction: txn)
            }
            .sheet(isPresented: $showingAddManualTransaction) {
                AddManualTransactionSheet()
            }
        }
    }
}

// MARK: - Sub-Component: Filter Chip

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(.caption, design: .rounded))
                .fontWeight(.bold)
                .foregroundColor(isSelected ? .black : Theme.textSecondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(isSelected ? Theme.mainGradient : LinearGradient(colors: [Theme.surfaceSecondary], startPoint: .top, endPoint: .bottom))
                .cornerRadius(20)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(isSelected ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                )
        }
    }
}

// MARK: - Sub-Component: Sub-Filter Chip

struct SubFilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.semibold)
                .foregroundColor(isSelected ? Theme.accentCyan : Theme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Theme.accentCyan.opacity(0.15) : Color.white.opacity(0.05))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isSelected ? Theme.accentCyan.opacity(0.5) : Color.white.opacity(0.05), lineWidth: 1)
                )
        }
    }
}

// MARK: - Sub-Component: Ledger Card Row

struct LedgerCardRow: View {
    let transaction: Transaction
    
    var body: some View {
        HStack(spacing: 16) {
            // Channel Icon
            ZStack {
                Circle()
                    .fill(transaction.paymentMethod == "Credit Card" ? Theme.accentCyan.opacity(0.1) : Theme.primaryGlow.opacity(0.1))
                    .frame(width: 48, height: 48)
                
                Image(systemName: transaction.paymentMethod == "Credit Card" ? "creditcard.fill" : "iphone.radiowaves.left.and.right")
                    .foregroundColor(transaction.paymentMethod == "Credit Card" ? Theme.accentCyan : Theme.primaryGlow)
                    .font(.system(.subheadline))
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text(transaction.merchant)
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textPrimary)
                
                HStack(spacing: 8) {
                    Text(transaction.paymentDetail)
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                    
                    if transaction.screenshotPath != nil {
                        Image(systemName: "paperclip")
                            .font(.caption2)
                            .foregroundColor(Theme.accentCyan)
                    }
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 6) {
                Text("₹\(transaction.amount, specifier: "%.2f")")
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textPrimary)
                
                Text(transaction.date, style: .date)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .padding(16)
        .glassCardStyle()
    }
}

// MARK: - Sheet: Transaction Detail Sheet

struct TransactionDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var transaction: Transaction
    
    @State private var notesText = ""
    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var selectedImageData: Data? = nil
    @State private var showingMoveToInvestment = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        
                        // Transaction summary bubble
                        VStack(spacing: 12) {
                            Text("Transaction Details")
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                                .fontWeight(.semibold)
                                .textCase(.uppercase)
                            
                            Text("₹\(transaction.amount, specifier: "%.2f")")
                                .font(.system(.largeTitle, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.textPrimary)
                            
                            Text(transaction.merchant)
                                .font(.system(.title3, design: .rounded))
                                .fontWeight(.semibold)
                                .foregroundColor(Theme.accentCyan)
                        }
                        .padding(.top, 24)
                        
                        // Specs metadata card
                        VStack(spacing: 16) {
                            DetailSpecRow(title: "Payment Channel", value: transaction.paymentMethod)
                            Divider().background(Color.white.opacity(0.06))
                            DetailSpecRow(title: "Account Used", value: transaction.paymentDetail)
                            Divider().background(Color.white.opacity(0.06))
                            DetailSpecRow(title: "Date & Time", value: transaction.date.formatted(date: .abbreviated, time: .shortened))
                            Divider().background(Color.white.opacity(0.06))
                            DetailSpecRow(title: "Category", value: transaction.category)
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // Receipt / Screenshot Card
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Receipt Screenshot")
                                .font(.system(.headline, design: .rounded))
                                .foregroundColor(Theme.textPrimary)
                            
                            if let selectedImageData, let uiImage = UIImage(data: selectedImageData) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxHeight: 250)
                                    .cornerRadius(16)
                                    .shadow(radius: 5)
                            } else if let screenshotPath = transaction.screenshotPath,
                                      let uiImage = UIImage(contentsOfFile: screenshotPath) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxHeight: 250)
                                    .cornerRadius(16)
                                    .shadow(radius: 5)
                            } else {
                                VStack(spacing: 12) {
                                    Image(systemName: "photo.badge.plus")
                                        .font(.largeTitle)
                                        .foregroundColor(Theme.textSecondary.opacity(0.5))
                                    Text("No receipt screenshot attached")
                                        .font(.system(.caption, design: .rounded))
                                        .foregroundColor(Theme.textSecondary)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 120)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                                )
                            }
                            
                            PhotosPicker(selection: $selectedItem, matching: .images, photoLibrary: .shared()) {
                                HStack {
                                    Spacer()
                                    Image(systemName: "camera.fill")
                                    Text(transaction.screenshotPath == nil && selectedImageData == nil ? "Attach Screenshot" : "Change Screenshot")
                                    Spacer()
                                }
                                .font(.system(.subheadline, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .padding(.vertical, 12)
                                .background(Theme.surfaceSecondary)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                )
                            }
                            .onChange(of: selectedItem) { _, newItem in
                                Task {
                                    if let data = try? await newItem?.loadTransferable(type: Data.self) {
                                        selectedImageData = data
                                        // Save photo locally inside Documents directory
                                        saveImageLocally(data: data)
                                    }
                                }
                            }
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // Notes field
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Transaction Notes")
                                .font(.system(.headline, design: .rounded))
                                .foregroundColor(Theme.textPrimary)
                            
                            TextField("Add details like items bought or friends shared with...", text: $notesText)
                                .padding()
                                .background(Theme.surfaceSecondary)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                )
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // Raw SMS inspectors
                        if let raw = transaction.rawSMS {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Original Transaction SMS")
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundColor(Theme.textPrimary)
                                
                                Text(raw)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(Theme.textSecondary)
                                    .padding()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.black.opacity(0.3))
                                    .cornerRadius(12)
                            }
                            .padding(20)
                            .glassCardStyle()
                            .padding(.horizontal)
                        }
                        
                        // MOVE TO INVESTMENT BUTTON
                        Button {
                            showingMoveToInvestment = true
                        } label: {
                            HStack {
                                Image(systemName: "chart.line.uptrend.xyaxis")
                                Text("Move to Investment Portfolio")
                            }
                            .font(.system(.subheadline, design: .rounded))
                            .fontWeight(.bold)
                            .foregroundColor(Theme.accentCyan)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Theme.accentCyan.opacity(0.08))
                            .cornerRadius(16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Theme.accentCyan.opacity(0.3), lineWidth: 1)
                            )
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                        
                        // DELETE BUTTON
                        Button(role: .destructive) {
                            modelContext.delete(transaction)
                            try? modelContext.save()
                            BackupManager.triggerBackup(modelContext: modelContext)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "trash")
                                  Text("Delete Transaction")
                            }
                            .font(.system(.subheadline, design: .rounded))
                            .fontWeight(.bold)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.red.opacity(0.3), lineWidth: 1)
                            )
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundColor(Theme.accentCyan)
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        transaction.notes = notesText
                        try? modelContext.save()
                        BackupManager.triggerBackup(modelContext: modelContext)
                        dismiss()
                    }
                    .font(.system(.body, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.successEmerald)
                }
            }
            .onAppear {
                notesText = transaction.notes ?? ""
            }
            .sheet(isPresented: $showingMoveToInvestment) {
                MoveToInvestmentSheet(transaction: transaction)
            }
        }
    }
    
    // Helper: Save screenshot locally and map file path to model
    private func saveImageLocally(data: Data) {
        let fileName = "\(transaction.id.uuidString).jpg"
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        guard let documentsDirectory = paths.first else { return }
        
        let fileURL = documentsDirectory.appendingPathComponent(fileName)
        do {
            try data.write(to: fileURL)
            transaction.screenshotPath = fileURL.path
            try modelContext.save()
        } catch {
            print("Failed to save image locally: \(error.localizedDescription)")
        }
    }
}

struct DetailSpecRow: View {
    let title: String
    let value: String
    
    var body: some View {
        HStack {
            Text(title)
                .font(.system(.subheadline, design: .rounded))
                .foregroundColor(Theme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(.subheadline, design: .rounded))
                .fontWeight(.semibold)
                .foregroundColor(Theme.textPrimary)
        }
    }
}

// MARK: - Sheet: Add Manual Transaction Sheet

struct AddManualTransactionSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var amountString = ""
    @State private var merchant = ""
    @State private var selectedCategory = "Shopping"
    @State private var selectedMethod = "UPI"
    @State private var paymentDetail = ""
    
    // Perpetual / Recurring spend toggles
    @State private var isRecurring = false
    @State private var recurrenceInterval = "Monthly"
    @State private var recurrenceDay = 13
    @State private var transactionDate = Date()
    @State private var notes = ""
    
    let categories = ["Shopping", "Food", "Rent", "Investments", "Bills", "Groceries", "Entertainment", "Travel", "Salary", "Other"]
    let methods = ["UPI", "Credit Card", "Bank Transfer"]
    let intervals = ["Daily", "Weekly", "Monthly"]
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                RadialGradient(
                    colors: [Theme.primaryGlow.opacity(0.08), .clear],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: 300
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        
                        // 1. AMOUNT HEADER INPUT (Premium Clean Cash-App look)
                        VStack(spacing: 8) {
                            Text("ENTER SPEND AMOUNT")
                                .font(.system(.caption, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.textSecondary)
                                .tracking(1)
                            
                            HStack(spacing: 4) {
                                Text("₹")
                                    .font(.system(.largeTitle, design: .rounded))
                                    .fontWeight(.bold)
                                    .foregroundColor(Theme.textPrimary)
                                
                                TextField("0.00", text: $amountString)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 44, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: 200)
                            }
                            .padding(.vertical, 8)
                        }
                        .padding(.top, 20)
                        
                        // 2. TRANSACTION SPECS CARD
                        VStack(spacing: 16) {
                            // Merchant / Description
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Merchant / Description")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                    .fontWeight(.semibold)
                                
                                TextField("e.g. Landlord Rent, HDFC SIP, Swiggy", text: $merchant)
                                    .padding()
                                    .background(Theme.surfaceSecondary)
                                    .cornerRadius(12)
                                    .foregroundColor(.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                    )
                            }
                            
                            // Category Picker
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Category")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                    .fontWeight(.semibold)
                                
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(categories, id: \.self) { cat in
                                            Button {
                                                selectedCategory = cat
                                            } label: {
                                                Text(cat)
                                                    .font(.system(.caption, design: .rounded))
                                                    .fontWeight(.semibold)
                                                    .foregroundColor(selectedCategory == cat ? .black : Theme.textPrimary)
                                                    .padding(.horizontal, 14)
                                                    .padding(.vertical, 8)
                                                    .background(selectedCategory == cat ? Theme.mainGradient : LinearGradient(colors: [Theme.surfaceSecondary], startPoint: .top, endPoint: .bottom))
                                                    .cornerRadius(12)
                                            }
                                        }
                                    }
                                }
                            }
                            
                            // Date picker
                            DatePicker("Date of Spend", selection: $transactionDate, displayedComponents: [.date, .hourAndMinute])
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                                .fontWeight(.semibold)
                                .tint(Theme.accentCyan)
                                .padding(.vertical, 4)
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // 3. PAYMENT CHANNEL DETAILS CARD
                        VStack(spacing: 16) {
                            // Method Picker
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Payment Method")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                    .fontWeight(.semibold)
                                
                                Picker("Method", selection: $selectedMethod) {
                                    ForEach(methods, id: \.self) { m in
                                        Text(m).tag(m)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(4)
                                .background(Theme.surfaceSecondary)
                                .cornerRadius(12)
                            }
                            
                            // Detail input (e.g. HDFC card, SBI account)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Card or Bank Account details")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                    .fontWeight(.semibold)
                                
                                TextField("e.g. HDFC Bank (xx1234), IDFC Card", text: $paymentDetail)
                                    .padding()
                                    .background(Theme.surfaceSecondary)
                                    .cornerRadius(12)
                                    .foregroundColor(.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                    )
                            }
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // 4. RECURRING / PERPETUAL AUTO-POSTING SETTING
                        VStack(spacing: 16) {
                            Toggle(isOn: $isRecurring.animation()) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Make Recurring / Perpetual")
                                        .font(.system(.subheadline, design: .rounded))
                                        .fontWeight(.bold)
                                        .foregroundColor(Theme.textPrimary)
                                    Text("Auto-generate this spend periodically (e.g. Rent, SIP)")
                                        .font(.system(.caption2, design: .rounded))
                                        .foregroundColor(Theme.textSecondary)
                                }
                            }
                            .tint(Theme.successEmerald)
                            
                            if isRecurring {
                                Divider().background(Color.white.opacity(0.06))
                                
                                HStack {
                                    Text("Recurrence Cycle")
                                        .font(.system(.subheadline, design: .rounded))
                                        .foregroundColor(Theme.textSecondary)
                                    Spacer()
                                    Picker("Cycle", selection: $recurrenceInterval) {
                                        ForEach(intervals, id: \.self) { val in
                                            Text(val).tag(val)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .tint(Theme.accentCyan)
                                }
                                
                                if recurrenceInterval == "Monthly" {
                                    HStack {
                                        Text("Post on day of Month")
                                            .font(.system(.subheadline, design: .rounded))
                                            .foregroundColor(Theme.textSecondary)
                                        Spacer()
                                        Stepper("\(recurrenceDay)\(recurrenceDaySuffix)", value: $recurrenceDay, in: 1...28)
                                            .foregroundColor(Theme.textPrimary)
                                            .fontWeight(.bold)
                                    }
                                }
                            }
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // 5. NOTES CARD
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Transaction Notes")
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                                .fontWeight(.semibold)
                            
                            TextField("Add friends split, items, or descriptions...", text: $notes)
                                .padding()
                                .background(Theme.surfaceSecondary)
                                .cornerRadius(12)
                                .foregroundColor(.white)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                )
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // 6. SAVE BUTTON
                        Button(action: saveTransaction) {
                            Text(isRecurring ? "Set Perpetual Spend & Log" : "Log Transaction")
                                .font(.system(.headline, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(Theme.mainGradient)
                                .cornerRadius(27)
                                .shadow(color: Theme.accentCyan.opacity(0.3), radius: 10, x: 0, y: 5)
                        }
                        .padding(.horizontal)
                        .disabled(amountString.isEmpty || merchant.isEmpty)
                        .opacity(amountString.isEmpty || merchant.isEmpty ? 0.6 : 1.0)
                        .padding(.bottom, 50)
                    }
                }
            }
            .navigationTitle("Add Spend Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(Theme.textSecondary)
                }
            }
        }
    }
    
    private var recurrenceDaySuffix: String {
        switch recurrenceDay {
        case 1, 21, 31: return "st"
        case 2, 22: return "nd"
        case 3, 23: return "rd"
        default: return "th"
        }
    }
    
    private func saveTransaction() {
        guard let amount = Double(amountString), !merchant.isEmpty else { return }
        
        if isRecurring {
            let calendar = Calendar.current
            var nextDate = Date()
            if recurrenceInterval == "Monthly" {
                var comps = calendar.dateComponents([.year, .month], from: Date())
                comps.day = recurrenceDay
                if let targetDate = calendar.date(from: comps) {
                    if targetDate < Date() {
                        nextDate = calendar.date(byAdding: .month, value: 1, to: targetDate) ?? Date()
                    } else {
                        nextDate = targetDate
                    }
                }
            } else if recurrenceInterval == "Weekly" {
                nextDate = calendar.date(byAdding: .day, value: 7, to: Date()) ?? Date()
            } else {
                nextDate = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
            }
            
            let rec = RecurringTransaction(
                amount: amount,
                merchant: merchant,
                category: selectedCategory,
                paymentMethod: selectedMethod,
                paymentDetail: paymentDetail.isEmpty ? "Recurring Template" : paymentDetail,
                recurrenceInterval: recurrenceInterval,
                recurrenceDay: recurrenceDay,
                nextDueDate: nextDate,
                isActive: true,
                notes: notes
            )
            modelContext.insert(rec)
            
            // Also log the initial transaction
            let initialTxn = Transaction(
                amount: amount,
                date: transactionDate,
                merchant: merchant,
                category: selectedCategory,
                paymentMethod: selectedMethod,
                paymentDetail: paymentDetail.isEmpty ? "Recurring" : paymentDetail,
                notes: notes.isEmpty ? "First recurring payment" : notes
            )
            modelContext.insert(initialTxn)
        } else {
            let txn = Transaction(
                amount: amount,
                date: transactionDate,
                merchant: merchant,
                category: selectedCategory,
                paymentMethod: selectedMethod,
                paymentDetail: paymentDetail.isEmpty ? "Manual Log" : paymentDetail,
                notes: notes
            )
            modelContext.insert(txn)
        }
        
        try? modelContext.save()
        BackupManager.triggerBackup(modelContext: modelContext)
        dismiss()
    }
}

// MARK: - Sub-Component: Recurring Spends Row

struct RecurringCardRow: View {
    @Environment(\.modelContext) private var modelContext
    let recurring: RecurringTransaction
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Theme.successEmerald.opacity(0.1))
                    .frame(width: 48, height: 48)
                
                Image(systemName: "repeat")
                    .foregroundColor(Theme.successEmerald)
                    .font(.system(.subheadline))
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text(recurring.merchant)
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textPrimary)
                
                HStack(spacing: 6) {
                    Text(recurring.recurrenceInterval)
                        .font(.system(.caption2, design: .rounded))
                        .foregroundColor(Theme.accentCyan)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.accentCyan.opacity(0.12))
                        .cornerRadius(6)
                    
                    Text("Next: \(recurring.nextDueDate, style: .date)")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundColor(Theme.textSecondary)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 8) {
                Text("₹\(recurring.amount, specifier: "%.2f")")
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textPrimary)
                
                Button(role: .destructive) {
                    modelContext.delete(recurring)
                    try? modelContext.save()
                    BackupManager.triggerBackup(modelContext: modelContext)
                } label: {
                    Image(systemName: "trash")
                        .font(.caption2)
                        .foregroundColor(Color.red.opacity(0.8))
                        .padding(6)
                        .background(Color.red.opacity(0.1))
                        .clipShape(Circle())
                }
            }
        }
        .padding(16)
        .glassCardStyle()
    }
}

// MARK: - Sheet: Move Spend to Investment Sheet

struct MoveToInvestmentSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let transaction: Transaction
    @Query(sort: \Investment.name, order: .forward) private var investments: [Investment]
    
    @State private var selectedInvestment: Investment? = nil
    @State private var showingAddAsset = false
    @State private var newAssetName = ""
    @State private var selectedAssetType = "PPF"
    
    let assetTypes = ["GROWW_STOCK", "GROWW_MUTUAL_FUND", "PPF", "NPS", "FD", "Other"]
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        VStack(spacing: 8) {
                            Text("Convert Spend to Investment")
                                .font(.system(.subheadline, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.accentCyan)
                            Text("₹\(transaction.amount, specifier: "%.2f")")
                                .font(.system(.largeTitle, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            Text("Originally spent at \(transaction.merchant)")
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                        }
                        .padding(.vertical)
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Select Target Portfolio Asset")
                                .font(.system(.headline, design: .rounded))
                                .foregroundColor(.white)
                            
                            if investments.isEmpty {
                                Text("No investment accounts setup yet. Create one below first!")
                                    .font(.system(.caption, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                            } else {
                                ForEach(investments) { inv in
                                    Button {
                                        selectedInvestment = inv
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(inv.name)
                                                    .font(.system(.subheadline, design: .rounded))
                                                    .fontWeight(.bold)
                                                    .foregroundColor(.white)
                                                Text(inv.type.replacingOccurrences(of: "GROWW_", with: ""))
                                                    .font(.system(.caption2, design: .rounded))
                                                    .foregroundColor(Theme.textSecondary)
                                            }
                                            Spacer()
                                            if selectedInvestment?.id == inv.id {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundColor(Theme.successEmerald)
                                            }
                                        }
                                        .padding()
                                        .background(selectedInvestment?.id == inv.id ? Theme.surfaceSecondary : Color.white.opacity(0.04))
                                        .cornerRadius(12)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(selectedInvestment?.id == inv.id ? Theme.accentCyan.opacity(0.4) : Color.clear, lineWidth: 1)
                                        )
                                    }
                                }
                            }
                        }
                        .padding()
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // ADD NEW ASSET SUB-CARD
                        VStack(alignment: .leading, spacing: 14) {
                            Button {
                                withAnimation {
                                    showingAddAsset.toggle()
                                }
                            } label: {
                                HStack {
                                    Image(systemName: showingAddAsset ? "minus.circle" : "plus.circle")
                                    Text("Create New Investment Asset")
                                    Spacer()
                                }
                                .font(.system(.subheadline, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.accentCyan)
                            }
                            
                            if showingAddAsset {
                                VStack(spacing: 12) {
                                    TextField("Asset Name (e.g. Fixed Deposit, Mutual Fund)", text: $newAssetName)
                                        .padding()
                                        .background(Theme.surfaceSecondary)
                                        .cornerRadius(12)
                                        .foregroundColor(.white)
                                    
                                    Picker("Type", selection: $selectedAssetType) {
                                        ForEach(assetTypes, id: \.self) { type in
                                            Text(type.replacingOccurrences(of: "GROWW_", with: "")).tag(type)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .tint(Theme.accentCyan)
                                    
                                    Button {
                                        guard !newAssetName.isEmpty else { return }
                                        let newAsset = Investment(
                                            type: selectedAssetType,
                                            name: newAssetName,
                                            currentBalance: 0.0
                                        )
                                        modelContext.insert(newAsset)
                                        selectedInvestment = newAsset
                                        newAssetName = ""
                                        showingAddAsset = false
                                    } label: {
                                        Text("Create & Select Asset")
                                            .font(.system(.caption, design: .rounded))
                                            .fontWeight(.bold)
                                            .foregroundColor(.black)
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 8)
                                            .background(Theme.mainGradient)
                                            .cornerRadius(8)
                                    }
                                }
                                .padding(.top, 8)
                            }
                        }
                        .padding()
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // MOVE CONFIRMATION BUTTON
                        Button {
                            guard let inv = selectedInvestment else { return }
                            
                            // 1. Add Contribution log to selected investment
                            let contribution = InvestmentContribution(
                                date: transaction.date,
                                amount: transaction.amount,
                                notes: "Converted spend at \(transaction.merchant)"
                            )
                            inv.contributions.append(contribution)
                            
                            // Update current valuation / balance of the investment
                            inv.currentBalance += transaction.amount
                            
                            // 2. Delete raw transaction from spends ledger
                            modelContext.delete(transaction)
                            
                            try? modelContext.save()
                            BackupManager.triggerBackup(modelContext: modelContext)
                            dismiss()
                        } label: {
                            Text("Confirm & Move to Portfolio")
                                .font(.system(.headline, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(Theme.mainGradient)
                                .cornerRadius(27)
                                .shadow(color: Theme.accentCyan.opacity(0.3), radius: 10, y: 5)
                        }
                        .padding()
                        .disabled(selectedInvestment == nil)
                        .opacity(selectedInvestment == nil ? 0.6 : 1.0)
                    }
                }
            }
            .navigationTitle("Transfer to Investment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}
