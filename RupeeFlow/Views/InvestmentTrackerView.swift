import SwiftUI
import SwiftData
import Charts

public struct InvestmentTrackerView: View {
    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \Investment.name, order: .forward)
    private var investments: [Investment]
    
    @State private var showingAddHolding = false
    @State private var selectedAssetForDetail: Investment? = nil
    
    // Holding fields for Add Asset Sheet
    @State private var holdingType = "GROWW_STOCK" // "GROWW_STOCK", "GROWW_MUTUAL_FUND", "PPF", "NPS", "FD", "Salary", "OTHER"
    @State private var holdingName = ""
    @State private var holdingBalance = 0.0
    
    public init() {}
    
    // Group investments by category to get balances
    private var totalBalance: Double {
        investments.reduce(0.0) { $0 + $1.currentBalance }
    }
    
    private var totalMoneyIn: Double {
        investments.reduce(0.0) { sum, asset in
            sum + asset.contributions.filter { $0.amount > 0 }.reduce(0.0) { $0 + $1.amount }
        }
    }
    
    private var totalMoneyOut: Double {
        investments.reduce(0.0) { sum, asset in
            sum + asset.contributions.filter { $0.amount < 0 }.reduce(0.0) { $0 + abs($1.amount) }
        }
    }
    
    private struct AllocationPoint: Identifiable {
        let id = UUID()
        let typeName: String
        let balance: Double
        let color: Color
    }
    
    private func labelForType(_ typeStr: String) -> String {
        switch typeStr {
        case "GROWW_STOCK": return "Groww Stocks"
        case "GROWW_MUTUAL_FUND": return "Groww MFs"
        case "PPF": return "PPF"
        case "NPS": return "NPS"
        case "FD": return "Fixed Deposit"
        case "Salary": return "Salary"
        default: return typeStr.capitalized.replacingOccurrences(of: "_", with: " ")
        }
    }
    
    private func colorForType(_ typeStr: String, index: Int) -> Color {
        switch typeStr {
        case "GROWW_STOCK": return Theme.accentCyan
        case "GROWW_MUTUAL_FUND": return Theme.primaryGlow
        case "PPF": return Theme.successEmerald
        case "NPS": return Color.orange
        case "FD": return Color.purple
        case "Salary": return Color.pink
        default:
            let palette: [Color] = [
                Theme.accentCyan, Theme.primaryGlow, Theme.successEmerald,
                Color.orange, Color.purple, Color.pink, Color.blue, Color.yellow, Color.teal, Color.indigo
            ]
            return palette[index % palette.count]
        }
    }
    
    private var allocationData: [AllocationPoint] {
        let uniqueTypes = Array(Set(investments.map { $0.type })).sorted()
        
        return uniqueTypes.enumerated().compactMap { (index, typeStr) in
            let balance = investments.filter { $0.type == typeStr }.reduce(0.0) { $0 + $1.currentBalance }
            guard balance > 0 else { return nil }
            
            let label = labelForType(typeStr)
            let color = colorForType(typeStr, index: index)
            
            return AllocationPoint(typeName: label, balance: balance, color: color)
        }
    }
    
    public var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 24) {
                        
                        // PORTFOLIO METRICS CARD
                        VStack(spacing: 20) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("PORTFOLIO VALUATION")
                                    .font(.system(.caption, design: .rounded))
                                    .fontWeight(.bold)
                                    .foregroundColor(Theme.textSecondary)
                                    .tracking(1)
                                Text("₹\(totalBalance, specifier: "%.2f")")
                                    .font(.system(.largeTitle, design: .rounded))
                                    .fontWeight(.bold)
                                    .foregroundColor(Theme.textPrimary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            
                            Divider()
                                .background(Color.white.opacity(0.08))
                            
                            HStack(spacing: 24) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(Theme.successEmerald)
                                            .frame(width: 8, height: 8)
                                        Text("MONEY IN (Contributed)")
                                            .font(.system(.caption2, design: .rounded))
                                            .fontWeight(.bold)
                                            .foregroundColor(Theme.textSecondary)
                                    }
                                    Text("₹\(totalMoneyIn, specifier: "%.2f")")
                                        .font(.system(.headline, design: .rounded))
                                        .fontWeight(.bold)
                                        .foregroundColor(Theme.textPrimary)
                                }
                                
                                Spacer()
                                
                                VStack(alignment: .trailing, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text("MONEY OUT (Withdrawn)")
                                            .font(.system(.caption2, design: .rounded))
                                            .fontWeight(.bold)
                                            .foregroundColor(Theme.textSecondary)
                                        Circle()
                                            .fill(Theme.accentCyan)
                                            .frame(width: 8, height: 8)
                                    }
                                    Text("₹\(totalMoneyOut, specifier: "%.2f")")
                                        .font(.system(.headline, design: .rounded))
                                        .fontWeight(.bold)
                                        .foregroundColor(Theme.textPrimary)
                                }
                            }
                        }
                        .padding(24)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // ASSET ALLOCATION DONUT CHART (iOS 17 SectorMark)
                        VStack(alignment: .leading, spacing: 20) {
                            Text("Asset Allocation")
                                .font(.system(.headline, design: .rounded))
                                .foregroundColor(Theme.textPrimary)
                            
                            if investments.isEmpty {
                                VStack(spacing: 12) {
                                    Image(systemName: "piechart.fill")
                                        .font(.largeTitle)
                                        .foregroundColor(Theme.textSecondary.opacity(0.4))
                                    Text("Add your assets below to build allocation charts")
                                        .font(.system(.subheadline, design: .rounded))
                                        .foregroundColor(Theme.textSecondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: 180)
                            } else {
                                HStack(spacing: 24) {
                                    // Custom Donut Chart using iOS 17 SectorMark
                                    Chart(allocationData) { item in
                                        SectorMark(
                                            angle: .value("Balance", item.balance),
                                            innerRadius: .ratio(0.65),
                                            angularInset: 2.0
                                        )
                                        .cornerRadius(6)
                                        .foregroundStyle(item.color)
                                    }
                                    .frame(width: 140, height: 140)
                                    
                                    // Legend list
                                    VStack(alignment: .leading, spacing: 10) {
                                        ForEach(allocationData) { item in
                                            HStack(spacing: 8) {
                                                Circle()
                                                    .fill(item.color)
                                                    .frame(width: 10, height: 10)
                                                
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(item.typeName)
                                                        .font(.system(.caption, design: .rounded))
                                                        .foregroundColor(Theme.textSecondary)
                                                    Text("₹\(item.balance, specifier: "%.0f") (\(totalBalance > 0 ? Int((item.balance / totalBalance) * 100) : 0)%)")
                                                        .font(.system(.caption2, design: .rounded))
                                                        .fontWeight(.bold)
                                                        .foregroundColor(Theme.textPrimary)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(20)
                        .glassCardStyle()
                        .padding(.horizontal)
                        
                        // DETAILED HOLDINGS LEDGER
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                Text("Your Assets Portfolio")
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundColor(Theme.textPrimary)
                                Spacer()
                                
                                Button {
                                    showingAddHolding = true
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "plus")
                                        Text("Add Asset")
                                    }
                                    .font(.system(.caption, design: .rounded))
                                    .fontWeight(.bold)
                                    .foregroundColor(Theme.accentCyan)
                                }
                            }
                            
                            if investments.isEmpty {
                                Text("No assets logged yet. Use the 'Add Asset' button above to track your FD, Salary, PPF, NPS, or Groww portfolios.")
                                    .font(.system(.subheadline, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.vertical, 24)
                                    .frame(maxWidth: .infinity)
                            } else {
                                VStack(spacing: 0) {
                                    ForEach(investments) { asset in
                                        Button {
                                            selectedAssetForDetail = asset
                                        } label: {
                                            AssetHoldingRow(asset: asset)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                        
                                        if asset.id != investments.last?.id {
                                            Divider()
                                                .background(Color.white.opacity(0.05))
                                                .padding(.leading, 64)
                                        }
                                    }
                                }
                                .glassCardStyle()
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 100)
                    }
                }
            }
            .navigationTitle("Investments")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingAddHolding) {
                AddAssetSheet(
                    holdingType: $holdingType,
                    holdingName: $holdingName,
                    holdingBalance: $holdingBalance
                ) {
                    saveNewAsset()
                }
            }
            .sheet(item: $selectedAssetForDetail) { asset in
                AssetDetailSheet(asset: asset)
            }
        }
    }
    
    private func saveNewAsset() {
        let asset = Investment(
            type: holdingType,
            name: holdingName,
            units: 1.0,
            averageBuyPrice: 0.0,
            currentPrice: holdingBalance,
            currentBalance: holdingBalance
        )
        
        // Add a primary contribution record if initial balance > 0
        if holdingBalance > 0 {
            let contribution = InvestmentContribution(amount: holdingBalance, notes: "Initial Balance Logged")
            asset.contributions.append(contribution)
        }
        
        modelContext.insert(asset)
        try? modelContext.save()
        
        // Reset inputs
        holdingName = ""
        holdingBalance = 0.0
        showingAddHolding = false
    }
}

// MARK: - Sub-Component: Asset Holding Row

struct AssetHoldingRow: View {
    @Environment(\.modelContext) private var modelContext
    let asset: Investment
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon Class
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.12))
                    .frame(width: 46, height: 46)
                
                Image(systemName: iconName)
                    .font(.system(.subheadline))
                    .foregroundColor(iconColor)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text(asset.name)
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textPrimary)
                
                Text(subtitleText)
                    .font(.system(.caption, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 6) {
                Text("₹\(asset.currentBalance, specifier: "%.2f")")
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.textPrimary)
                
                Text("Last Updated: \(asset.lastUpdated, style: .relative)")
                    .font(.system(.caption2, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) {
                modelContext.delete(asset)
                try? modelContext.save()
            } label: {
                Label("Remove Asset", systemImage: "trash")
            }
        }
    }
    
    // UI Visual helpers
    private var iconName: String {
        switch asset.type {
        case "GROWW_STOCK": return "chart.xyaxis.line"
        case "GROWW_MUTUAL_FUND": return "chart.line.uptrend.xyaxis.circle.fill"
        case "PPF": return "building.columns.fill"
        case "NPS": return "shield.fill"
        case "FD": return "creditcard.and.123"
        case "Salary": return "indianrupeesign.circle.fill"
        default: return "indianrupeesign.circle.fill"
        }
    }
    
    private var iconColor: Color {
        switch asset.type {
        case "GROWW_STOCK": return Theme.accentCyan
        case "GROWW_MUTUAL_FUND": return Theme.primaryGlow
        case "PPF": return Theme.successEmerald
        case "NPS": return Color.orange
        case "FD": return Color.purple
        case "Salary": return Color.pink
        default: return Theme.textSecondary
        }
    }
    
    private var subtitleText: String {
        switch asset.type {
        case "GROWW_STOCK": return "Stocks"
        case "GROWW_MUTUAL_FUND": return "Mutual Funds"
        case "PPF": return "Public Provident Fund"
        case "NPS": return "National Pension System"
        case "FD": return "Fixed Deposit"
        case "Salary": return "Salary Account"
        default: return asset.type.capitalized.replacingOccurrences(of: "_", with: " ")
        }
    }
}

// MARK: - Sheet: Add Asset Sheet

struct AddAssetSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    @Binding var holdingType: String
    @Binding var holdingName: String
    @Binding var holdingBalance: Double
    
    let onSave: () -> Void
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                Form {
                    Section {
                        Picker("Asset Type", selection: $holdingType) {
                            Text("Groww Stocks").tag("GROWW_STOCK")
                            Text("Groww Mutual Funds").tag("GROWW_MUTUAL_FUND")
                            Text("Public Provident Fund (PPF)").tag("PPF")
                            Text("National Pension System (NPS)").tag("NPS")
                            Text("Fixed Deposit (FD)").tag("FD")
                            Text("Salary Account").tag("Salary")
                            Text("Other / Custom").tag("OTHER")
                        }
                        .listRowBackground(Theme.surfaceSecondary)
                        .foregroundColor(.white)
                        
                        TextField("Asset Name (e.g. SBI FD, Salary Account, Reliance)", text: $holdingName)
                            .listRowBackground(Theme.surfaceSecondary)
                            .foregroundColor(.white)
                    } header: {
                        Text("BASIC INFO").foregroundColor(Theme.textSecondary)
                    }
                    
                    Section {
                        HStack {
                            Text("Initial Balance")
                            Spacer()
                            TextField("₹0.0", value: $holdingBalance, format: .number)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.decimalPad)
                        }
                        .listRowBackground(Theme.surfaceSecondary)
                        .foregroundColor(.white)
                    } header: {
                        Text("VALUATION").foregroundColor(Theme.textSecondary)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Theme.background)
            }
            .navigationTitle("Add New Asset")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(Theme.accentCyan)
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save Asset") {
                        onSave()
                    }
                    .foregroundColor(Theme.successEmerald)
                    .fontWeight(.bold)
                    .disabled(holdingName.isEmpty)
                }
            }
        }
    }
}

// MARK: - Sheet: Asset Detail Sheet

struct AssetDetailSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let asset: Investment
    
    @State private var showingLogSheet = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        // HEADER CARD
                        VStack(spacing: 12) {
                            Text(asset.type.replacingOccurrences(of: "_", with: " ").capitalized)
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                                .fontWeight(.bold)
                                .tracking(1)
                            
                            Text("₹\(asset.currentBalance, specifier: "%.2f")")
                                .font(.system(.largeTitle, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.textPrimary)
                            
                            Text(asset.name)
                                .font(.system(.title3, design: .rounded))
                                .fontWeight(.semibold)
                                .foregroundColor(Theme.accentCyan)
                        }
                        .padding(.top, 24)
                        
                        // LOG TRANSACTION BUTTON
                        Button {
                            showingLogSheet = true
                        } label: {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                Text("Log Cash Flow (In / Out)")
                            }
                            .font(.system(.subheadline, design: .rounded))
                            .fontWeight(.bold)
                            .foregroundColor(.black)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Theme.mainGradient)
                            .cornerRadius(16)
                        }
                        .padding(.horizontal)
                        
                        // TRANSACTION LEDGER
                        VStack(alignment: .leading, spacing: 16) {
                            Text("CASH FLOW LEDGER")
                                .font(.system(.caption, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.textSecondary)
                                .tracking(1)
                                .padding(.horizontal)
                            
                            if asset.contributions.isEmpty {
                                Text("No transactions logged yet.")
                                    .font(.system(.subheadline, design: .rounded))
                                    .foregroundColor(Theme.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, 24)
                            } else {
                                VStack(spacing: 0) {
                                    ForEach(asset.contributions.sorted(by: { $0.date > $1.date })) { contribution in
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(contribution.notes ?? (contribution.amount >= 0 ? "Money In" : "Money Out"))
                                                    .font(.system(.subheadline, design: .rounded))
                                                    .fontWeight(.bold)
                                                    .foregroundColor(Theme.textPrimary)
                                                
                                                Text(contribution.date, style: .date)
                                                    .font(.system(.caption, design: .rounded))
                                                    .foregroundColor(Theme.textSecondary)
                                            }
                                            
                                            Spacer()
                                            
                                            Text("\(contribution.amount >= 0 ? "+" : "-")₹\(abs(contribution.amount), specifier: "%.2f")")
                                                .font(.system(.subheadline, design: .rounded))
                                                .fontWeight(.bold)
                                                .foregroundColor(contribution.amount >= 0 ? Theme.successEmerald : .red)
                                        }
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 14)
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                deleteContribution(contribution)
                                            } label: {
                                                Label("Delete Transaction", systemImage: "trash")
                                            }
                                        }
                                        
                                        if contribution.id != asset.contributions.sorted(by: { $0.date > $1.date }).last?.id {
                                            Divider()
                                                .background(Color.white.opacity(0.05))
                                        }
                                    }
                                }
                                .glassCardStyle()
                                .padding(.horizontal)
                            }
                        }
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
            }
            .sheet(isPresented: $showingLogSheet) {
                LogInvestmentTransactionSheet(asset: asset) {
                    // Reload view context after save
                    try? modelContext.save()
                }
            }
        }
    }
    
    private func deleteContribution(_ contribution: InvestmentContribution) {
        // Subtract this contribution from current balance
        asset.currentBalance -= contribution.amount
        
        if let index = asset.contributions.firstIndex(where: { $0.id == contribution.id }) {
            asset.contributions.remove(at: index)
        }
        
        modelContext.delete(contribution)
        try? modelContext.save()
    }
}

// MARK: - Sheet: Log Investment Transaction Sheet

struct LogInvestmentTransactionSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let asset: Investment
    let onSave: () -> Void
    
    @State private var type = "Money In" // "Money In", "Money Out"
    @State private var amountString = ""
    @State private var notes = ""
    @State private var date = Date()
    
    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                Form {
                    Section {
                        Picker("Transaction Type", selection: $type) {
                            Text("Money In (Deposit)").tag("Money In")
                            Text("Money Out (Withdraw)").tag("Money Out")
                        }
                        .listRowBackground(Theme.surfaceSecondary)
                        .foregroundColor(.white)
                        
                        HStack {
                            Text("Amount")
                            Spacer()
                            TextField("₹0.00", text: $amountString)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.decimalPad)
                                .foregroundColor(.white)
                        }
                        .listRowBackground(Theme.surfaceSecondary)
                        .foregroundColor(.white)
                        
                        TextField("Notes (e.g. SIP Payment, Bonus deposit)", text: $notes)
                            .listRowBackground(Theme.surfaceSecondary)
                            .foregroundColor(.white)
                        
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                            .listRowBackground(Theme.surfaceSecondary)
                            .foregroundColor(.white)
                            .tint(Theme.accentCyan)
                    } header: {
                        Text("TRANSACTION DETAILS").foregroundColor(Theme.textSecondary)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Theme.background)
            }
            .navigationTitle("Log Cash Flow")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(Theme.accentCyan)
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveTransaction()
                    }
                    .foregroundColor(Theme.successEmerald)
                    .fontWeight(.bold)
                    .disabled(amountString.isEmpty || Double(amountString) == nil)
                }
            }
        }
    }
    
    private func saveTransaction() {
        guard let amount = Double(amountString) else { return }
        let signedAmount = type == "Money In" ? amount : -amount
        
        let contribution = InvestmentContribution(
            date: date,
            amount: signedAmount,
            notes: notes.isEmpty ? type : notes
        )
        
        asset.contributions.append(contribution)
        asset.currentBalance += signedAmount
        asset.lastUpdated = Date()
        
        try? modelContext.save()
        onSave()
        dismiss()
    }
}
