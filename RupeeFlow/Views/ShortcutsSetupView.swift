import SwiftUI
import SwiftData

public struct ShortcutsSetupView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @State private var showingResetConfirmation = false
    
    public init() {}
    
    public var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                
                // PREMIUM DESIGN BACKDROP: Overlapping mesh gradients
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
                
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        
                        // Header intro
                        VStack(alignment: .leading, spacing: 8) {
                            Text("BACKGROUND AUTOMATION")
                                .font(.system(.caption, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(Theme.accentCyan)
                            
                            Text("Zero-Click SMS Loggers")
                                .font(.system(.title2, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            Text("Follow this quick 1-minute guide to configure iOS to parse bank transactions instantly and silently in the background.")
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                        }
                        .padding(.top)
                        
                        // DEEP-LINK BUTTON
                        Button {
                            if let url = URL(string: "shortcuts://") {
                                openURL(url)
                            }
                        } label: {
                            HStack {
                                Image(systemName: "square.2.layers.3d.bottom.filled")
                                    .font(.body)
                                Text("Open Apple Shortcuts App")
                            }
                            .font(.system(.subheadline, design: .rounded))
                            .fontWeight(.bold)
                            .foregroundColor(.black)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Theme.mainGradient)
                            .cornerRadius(16)
                            .shadow(color: Theme.accentCyan.opacity(0.3), radius: 10, y: 5)
                        }
                        
                        // STEP BY STEP CARDS
                        VStack(spacing: 16) {
                            StepCard(
                                stepNumber: "1",
                                title: "Create a Personal Automation",
                                description: "Open the Shortcuts app, tap the 'Automation' tab at the bottom, and click the '+' or 'Create Personal Automation' button.",
                                iconName: "plus.circle.fill"
                            )
                            
                            StepCard(
                                stepNumber: "2",
                                title: "Set the SMS Trigger",
                                description: "Choose 'Message' as the trigger. Set the Sender to 'Any' and set the Message Contains filter to common transactional terms (see keyword bank below). Select 'Run Immediately' and turn off 'Notify When Run'!",
                                iconName: "envelope.fill"
                            )
                            
                            StepCard(
                                stepNumber: "3",
                                title: "Bind the RupeeFlow Intent",
                                description: "In the Actions library, search for 'RupeeFlow' and select the 'Parse Transaction SMS' action. Link the SMS text input to the 'Shortcut Input' parameter.",
                                iconName: "arrow.triangle.2.circlepath.circle.fill"
                            )
                        }
                        
                        // ONE-TIME BACKFILL CARD
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(Theme.successEmerald.opacity(0.15))
                                        .frame(width: 38, height: 38)
                                    Image(systemName: "clock.arrow.circlepath")
                                        .foregroundColor(Theme.successEmerald)
                                        .font(.subheadline)
                                }
                                Text("Backfill Past SMS Spends (1 Month)")
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundColor(.white)
                            }
                            
                            Text("Since iOS sandboxing restricts standard apps from scanning your SMS inbox automatically, you can run a simple one-time loop Shortcut to scan and parse your past 30 days of messages completely offline:")
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                                .lineSpacing(3)
                            
                            VStack(alignment: .leading, spacing: 12) {
                                BulletPoint(number: "1", text: "Create a standard new **Shortcut** (tap '+' in the Shortcuts tab).")
                                BulletPoint(number: "2", text: "Add the **'Find Messages'** action.")
                                BulletPoint(number: "3", text: "Set filters: `Date is in the last 30 days` and click '+' to add a filter `Body contains` with bank keywords (e.g. 'spent', 'debited', 'UPI Ref').")
                                BulletPoint(number: "4", text: "Add a **'Repeat with Each'** loop action under the found messages.")
                                BulletPoint(number: "5", text: "Inside the repeat loop, drag our custom **'Parse Transaction SMS'** (RupeeFlow) action and pass the `Repeat Item`'s `Content` as the parameter.")
                                BulletPoint(number: "6", text: "Tap **Run**! Watch your ledger instantly populate with all your past 30 days of bank logs.")
                            }
                        }
                        .padding(20)
                        .glassCardStyle()
                        
                        // KEYWORD BANK SECTION
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Recommended Trigger Keywords")
                                .font(.system(.headline, design: .rounded))
                                .foregroundColor(.white)
                            
                            Text("Since you don't want OTP notifications or casual spam texts logging into your spending records, create the Shortcuts trigger for messages containing any of these keywords:")
                                .font(.system(.caption, design: .rounded))
                                .foregroundColor(Theme.textSecondary)
                            
                            HStack(spacing: 8) {
                                KeywordLabel(text: "debited")
                                KeywordLabel(text: "spent")
                                KeywordLabel(text: "withdrawn")
                                KeywordLabel(text: "paid to")
                            }
                            
                            HStack(spacing: 8) {
                                KeywordLabel(text: "UPI Ref")
                                KeywordLabel(text: "A/c")
                                KeywordLabel(text: "Credit Card")
                            }
                            
                            Text("Tip: You can create a single Shortcut that handles all messages, or separate automated tasks for each specific bank (e.g. 'HDFCBK', 'ICICIB').")
                                .font(.system(.caption2, design: .rounded))
                                .italic()
                                .foregroundColor(Theme.accentCyan)
                        }
                        .padding(20)
                        .padding(20)
                        .glassCardStyle()
                        
                        // WIPE DATABASE BUTTON (To clear test data for physical use)
                        Button(role: .destructive) {
                            showingResetConfirmation = true
                        } label: {
                            HStack {
                                Image(systemName: "trash.circle.fill")
                                Text("Reset / Clear Sandbox Data")
                            }
                            .font(.system(.subheadline, design: .rounded))
                            .fontWeight(.bold)
                            .foregroundColor(.red)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.red.opacity(0.08))
                            .cornerRadius(16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.red.opacity(0.2), lineWidth: 1)
                            )
                        }
                        .alert("Clear Sandbox Data?", isPresented: $showingResetConfirmation) {
                            Button("Cancel", role: .cancel) {}
                            Button("Wipe Everything", role: .destructive) {
                                resetDatabase()
                            }
                        } message: {
                            Text("This will permanently clear all simulated transactions, investments, and recurring schedules from your local database so you can start fresh with your real SMS backfill.")
                        }
                        
                        Spacer()
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 100)
                }
            }
            .navigationTitle("Setup Guide")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    private func resetDatabase() {
        // Clear normal Transactions
        if let txns = try? modelContext.fetch(FetchDescriptor<Transaction>()) {
            for txn in txns {
                modelContext.delete(txn)
            }
        }
        
        // Clear Investments
        if let invs = try? modelContext.fetch(FetchDescriptor<Investment>()) {
            for inv in invs {
                modelContext.delete(inv)
            }
        }
        
        // Clear Recurring Spends templates
        if let recs = try? modelContext.fetch(FetchDescriptor<RecurringTransaction>()) {
            for rec in recs {
                modelContext.delete(rec)
            }
        }
        
        try? modelContext.save()
        
        // Also wipe Keychain Backup so they can start fresh
        BackupManager.wipeKeychainBackup()
    }
}

// MARK: - Sub-Component: Step Card

struct StepCard: View {
    let stepNumber: String
    let title: String
    let description: String
    let iconName: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                Circle()
                    .fill(Theme.surfaceSecondary)
                    .frame(width: 44, height: 44)
                
                Text(stepNumber)
                    .font(.system(.body, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(Theme.accentCyan)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                
                Text(description)
                    .font(.system(.caption, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
                    .lineSpacing(3)
            }
            Spacer()
        }
        .padding(18)
        .glassCardStyle()
    }
}

// MARK: - Sub-Component: Keyword Label

struct KeywordLabel: View {
    let text: String
    
    var body: some View {
        Text(text)
            .font(.system(.caption, design: .monospaced))
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Theme.surfaceSecondary)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
    }
}

// MARK: - Sub-Component: Bullet Point

struct BulletPoint: View {
    let number: String
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(.caption2, design: .rounded))
                .fontWeight(.bold)
                .foregroundColor(Theme.successEmerald)
                .frame(width: 18, height: 18)
                .background(Theme.successEmerald.opacity(0.12))
                .clipShape(Circle())
                .padding(.top, 2)
            
            Text(text)
                .font(.system(.caption, design: .rounded))
                .foregroundColor(Theme.textSecondary)
                .lineSpacing(2)
        }
    }
}
