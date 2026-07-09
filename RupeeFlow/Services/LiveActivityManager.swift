import Foundation
import ActivityKit

public final class LiveActivityManager {
    public static let shared = LiveActivityManager()
    private init() {}
    
    #if canImport(ActivityKit)
    private var activeActivity: Activity<TransactionAttributes>? = nil
    
    public func startLiveActivity(merchant: String, amount: Double, paymentDetail: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("Live Activities are not authorized/enabled on this device.")
            return
        }
        
        // 1. End any existing transaction live activity first
        endLiveActivity()
        
        // 2. Setup attributes and initial state
        let attributes = TransactionAttributes(id: UUID())
        let state = TransactionAttributes.ContentState(
            merchant: merchant,
            amount: amount,
            paymentDetail: paymentDetail
        )
        
        // 3. Request launch of the native system Live Activity
        do {
            activeActivity = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: nil)
            )
            print("Successfully started native Dynamic Island Live Activity for ₹\(amount) spent!")
        } catch {
            print("Error starting Apple Live Activity: \(error.localizedDescription)")
        }
    }
    
    public func endLiveActivity() {
        guard let activity = activeActivity else { return }
        
        Task {
            await activity.end(dismissPolicy: .immediate)
            activeActivity = nil
            print("Ended Apple native Live Activity.")
        }
    }
    #endif
}
