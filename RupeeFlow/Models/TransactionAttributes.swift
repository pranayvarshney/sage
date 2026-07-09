import Foundation
import ActivityKit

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
