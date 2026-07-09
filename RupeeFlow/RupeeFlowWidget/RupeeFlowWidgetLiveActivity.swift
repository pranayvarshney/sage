import SwiftUI
import WidgetKit
import ActivityKit

// MARK: - Shared Live Activity Attributes Schema
public struct TransactionAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var merchant: String
        public var amount: Double
        public var paymentDetail: String
        
        public init(merchant: String, amount: Double, paymentDetail: String) {
            self.merchant = merchant
            self.amount = amount
            self.paymentDetail = paymentDetail
        }
    }

    public var id: UUID
    
    public init(id: UUID = UUID()) {
        self.id = id
    }
}

// MARK: - Widget Live Activity Configurations
public struct TransactionLiveActivity: Widget {
    public init() {}
    
    public var body: some WidgetConfiguration {
        ActivityConfiguration(for: TransactionAttributes.self) { context in
            // LOCK SCREEN / NOTIFICATION BANNER LAYOUT
            HStack(spacing: 12) {
                Image(systemName: "indianrupeesign.circle.fill")
                    .font(.title)
                    .foregroundColor(.cyan)
                    .shadow(color: .cyan.opacity(0.3), radius: 4)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("New Spend Captured")
                        .font(.system(.subheadline, design: .rounded).bold())
                        .foregroundColor(.white)
                    Text("₹\(context.state.amount, specifier: "%.0f") spent via \(context.state.paymentDetail)")
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(.gray)
                }
                Spacer()
                
                Text("Name It")
                    .font(.system(.caption, design: .rounded).bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.cyan)
                    .foregroundColor(.black)
                    .cornerRadius(8)
            }
            .padding()
            .background(Color.black.opacity(0.95))
        } dynamicIsland: { context in
            // NATIVE APPLE DYNAMIC ISLAND LAYOUTS
            DynamicIsland {
                // 1. Long-Pressed / Expanded State UI
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: "indianrupeesign.circle.fill")
                            .foregroundColor(.cyan)
                            .font(.title3)
                        Text("RupeeFlow")
                            .font(.system(.headline, design: .rounded).bold())
                            .foregroundColor(.cyan)
                    }
                }
                
                DynamicIslandExpandedRegion(.trailing) {
                    Text("₹\(context.state.amount, specifier: "%.0f")")
                        .font(.system(.title2, design: .rounded).bold())
                        .foregroundColor(.white)
                }
                
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Identify this transaction:")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundColor(.gray)
                        
                        HStack {
                            Text("Merchant: \(context.state.merchant)")
                                .font(.system(.subheadline, design: .rounded).bold())
                                .foregroundColor(.white)
                            Spacer()
                            Text("via \(context.state.paymentDetail)")
                                .font(.system(.caption2, design: .rounded))
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                // 2. Compact Left-side Icon
                Image(systemName: "indianrupeesign.circle.fill")
                    .foregroundColor(.cyan)
            } compactTrailing: {
                // 3. Compact Right-side Amount
                Text("₹\(context.state.amount, specifier: "%.0f")")
                    .foregroundColor(.cyan)
                    .font(.system(.caption, design: .rounded).bold())
            } minimal: {
                // 4. Minimal Circle Bubble (when other apps are sharing the island)
                Text("₹")
                    .foregroundColor(.cyan)
                    .font(.system(.caption, design: .rounded).bold())
            }
        }
    }
}
