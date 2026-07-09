import Foundation
import SwiftData

@Model
final public class Investment {
    @Attribute(.unique) public var id: UUID
    public var type: String // "GROWW_STOCK", "GROWW_MUTUAL_FUND", "PPF", "NPS"
    public var name: String // e.g., "HDFC Bank Ltd", "Parag Parikh Flexi Cap", "SBI PPF", "NPS Tier 1"
    public var units: Double // Number of units or shares (1.0 for accounts like PPF/NPS)
    public var averageBuyPrice: Double // Cost basis
    public var currentPrice: Double // Current NAV or share price
    public var currentBalance: Double // Calculated: units * currentPrice (or total ledger balance for PPF/NPS)
    public var lastUpdated: Date
    
    @Relationship(deleteRule: .cascade) public var contributions: [InvestmentContribution] = []
    
    public init(
        id: UUID = UUID(),
        type: String,
        name: String,
        units: Double = 1.0,
        averageBuyPrice: Double = 0.0,
        currentPrice: Double = 0.0,
        currentBalance: Double = 0.0,
        lastUpdated: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.units = units
        self.averageBuyPrice = averageBuyPrice
        self.currentPrice = currentPrice
        self.currentBalance = currentBalance == 0 ? (units * currentPrice) : currentBalance
        self.lastUpdated = lastUpdated
    }
    
    public func updateValue(newPrice: Double) {
        self.currentPrice = newPrice
        if self.type != "PPF" && self.type != "NPS" {
            self.currentBalance = self.units * newPrice
        }
        self.lastUpdated = Date()
    }
}

@Model
final public class InvestmentContribution {
    @Attribute(.unique) public var id: UUID
    public var date: Date
    public var amount: Double
    public var notes: String?
    
    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        amount: Double,
        notes: String? = nil
    ) {
        self.id = id
        self.date = date
        self.amount = amount
        self.notes = notes
    }
}
