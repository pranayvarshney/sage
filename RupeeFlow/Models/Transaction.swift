import Foundation
import SwiftData

@Model
final public class Transaction {
    @Attribute(.unique) public var id: UUID
    public var amount: Double
    public var date: Date
    public var merchant: String
    public var category: String
    public var paymentMethod: String // "UPI", "Credit Card", "Bank Transfer"
    public var paymentDetail: String // e.g., "HDFC 1234", "ICICI Card"
    public var rawSMS: String?
    public var screenshotPath: String? // Local file path of attached receipt
    public var isOTP: Bool
    public var notes: String?
    
    public init(
        id: UUID = UUID(),
        amount: Double,
        date: Date = Date(),
        merchant: String,
        category: String = "Uncategorized",
        paymentMethod: String,
        paymentDetail: String,
        rawSMS: String? = nil,
        screenshotPath: String? = nil,
        isOTP: Bool = false,
        notes: String? = nil
    ) {
        self.id = id
        self.amount = amount
        self.date = date
        self.merchant = merchant
        self.category = category
        self.paymentMethod = paymentMethod
        self.paymentDetail = paymentDetail
        self.rawSMS = rawSMS
        self.screenshotPath = screenshotPath
        self.isOTP = isOTP
        self.notes = notes
    }
}

@Model
final public class RecurringTransaction {
    @Attribute(.unique) public var id: UUID
    public var amount: Double
    public var merchant: String
    public var category: String
    public var paymentMethod: String // "UPI", "Credit Card", "Bank Transfer"
    public var paymentDetail: String
    public var recurrenceInterval: String // "Daily", "Weekly", "Monthly"
    public var recurrenceDay: Int // e.g. 13 for Monthly, or day of week
    public var nextDueDate: Date
    public var isActive: Bool
    public var notes: String?
    
    public init(
        id: UUID = UUID(),
        amount: Double,
        merchant: String,
        category: String = "Uncategorized",
        paymentMethod: String,
        paymentDetail: String,
        recurrenceInterval: String = "Monthly",
        recurrenceDay: Int = 1,
        nextDueDate: Date = Date(),
        isActive: Bool = true,
        notes: String? = nil
    ) {
        self.id = id
        self.amount = amount
        self.merchant = merchant
        self.category = category
        self.paymentMethod = paymentMethod
        self.paymentDetail = paymentDetail
        self.recurrenceInterval = recurrenceInterval
        self.recurrenceDay = recurrenceDay
        self.nextDueDate = nextDueDate
        self.isActive = isActive
        self.notes = notes
    }
    
    /// Checks and creates new Transactions for active recurring templates whose due dates have passed
    @MainActor
    public static func processRecurring(modelContext: ModelContext) {
        let descriptor = FetchDescriptor<RecurringTransaction>()
        guard let list = try? modelContext.fetch(descriptor) else { return }
        
        let now = Date()
        var madeChanges = false
        
        for rec in list {
            guard rec.isActive else { continue }
            
            var currentDueDate = rec.nextDueDate
            var safetyCounter = 0
            
            while currentDueDate <= now && safetyCounter < 50 {
                safetyCounter += 1
                
                // Create actual transaction
                let txn = Transaction(
                    amount: rec.amount,
                    date: currentDueDate,
                    merchant: rec.merchant,
                    category: rec.category,
                    paymentMethod: rec.paymentMethod,
                    paymentDetail: rec.paymentDetail,
                    notes: "Perpetual: \(rec.merchant) (\(rec.recurrenceInterval))"
                )
                modelContext.insert(txn)
                madeChanges = true
                
                // Calculate next occurrence
                let calendar = Calendar.current
                if rec.recurrenceInterval == "Monthly" {
                    if let next = calendar.date(byAdding: .month, value: 1, to: currentDueDate) {
                        currentDueDate = next
                    } else {
                        break
                    }
                } else if rec.recurrenceInterval == "Weekly" {
                    if let next = calendar.date(byAdding: .day, value: 7, to: currentDueDate) {
                        currentDueDate = next
                    } else {
                        break
                    }
                } else if rec.recurrenceInterval == "Daily" {
                    if let next = calendar.date(byAdding: .day, value: 1, to: currentDueDate) {
                        currentDueDate = next
                    } else {
                        break
                    }
                } else {
                    break
                }
            }
            
            if currentDueDate != rec.nextDueDate {
                rec.nextDueDate = currentDueDate
                madeChanges = true
            }
        }
        
        if madeChanges {
            try? modelContext.save()
        }
    }
}

// MARK: - Keychain Backup Helper Structures

public struct BackupTransaction: Codable {
    public var id: UUID
    public var amount: Double
    public var date: Date
    public var merchant: String
    public var category: String
    public var paymentMethod: String
    public var paymentDetail: String
    public var rawSMS: String?
    public var screenshotPath: String?
    public var isOTP: Bool
    public var notes: String?
    
    public init(from txn: Transaction) {
        self.id = txn.id
        self.amount = txn.amount
        self.date = txn.date
        self.merchant = txn.merchant
        self.category = txn.category
        self.paymentMethod = txn.paymentMethod
        self.paymentDetail = txn.paymentDetail
        self.rawSMS = txn.rawSMS
        self.screenshotPath = txn.screenshotPath
        self.isOTP = txn.isOTP
        self.notes = txn.notes
    }
    
    public func toTransaction() -> Transaction {
        Transaction(
            id: self.id,
            amount: self.amount,
            date: self.date,
            merchant: self.merchant,
            category: self.category,
            paymentMethod: self.paymentMethod,
            paymentDetail: self.paymentDetail,
            rawSMS: self.rawSMS,
            screenshotPath: self.screenshotPath,
            isOTP: self.isOTP,
            notes: self.notes
        )
    }
}

public struct BackupRecurring: Codable {
    public var id: UUID
    public var amount: Double
    public var merchant: String
    public var category: String
    public var paymentMethod: String
    public var paymentDetail: String
    public var recurrenceInterval: String
    public var recurrenceDay: Int
    public var nextDueDate: Date
    public var isActive: Bool
    public var notes: String?
    
    public init(from rec: RecurringTransaction) {
        self.id = rec.id
        self.amount = rec.amount
        self.merchant = rec.merchant
        self.category = rec.category
        self.paymentMethod = rec.paymentMethod
        self.paymentDetail = rec.paymentDetail
        self.recurrenceInterval = rec.recurrenceInterval
        self.recurrenceDay = rec.recurrenceDay
        self.nextDueDate = rec.nextDueDate
        self.isActive = rec.isActive
        self.notes = rec.notes
    }
    
    public func toRecurring() -> RecurringTransaction {
        RecurringTransaction(
            id: self.id,
            amount: self.amount,
            merchant: self.merchant,
            category: self.category,
            paymentMethod: self.paymentMethod,
            paymentDetail: self.paymentDetail,
            recurrenceInterval: self.recurrenceInterval,
            recurrenceDay: self.recurrenceDay,
            nextDueDate: self.nextDueDate,
            isActive: self.isActive,
            notes: self.notes
        )
    }
}

public struct MasterBackup: Codable {
    public var transactions: [BackupTransaction]
    public var recurring: [BackupRecurring]
}

public final class KeychainHelper {
    public static let standard = KeychainHelper()
    private init() {}
    
    public func save(_ data: Data, service: String, account: String) {
        let query = [
            kSecClass as String: kSecClassGenericPassword as String,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data
        ] as [String: Any]
        
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }
    
    public func read(service: String, account: String) -> Data? {
        let query = [
            kSecClass as String: kSecClassGenericPassword as String,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ] as [String: Any]
        
        var dataTypeRef: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)
        
        if status == noErr {
            return dataTypeRef as? Data
        }
        return nil
    }
    
    public func delete(service: String, account: String) {
        let query = [
            kSecClass as String: kSecClassGenericPassword as String,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ] as [String: Any]
        SecItemDelete(query as CFDictionary)
    }
}

public final class BackupManager {
    private static let service = "personal.RupeeFlow"
    private static let account = "masterBackup"
    
    @MainActor
    public static func triggerBackup(modelContext: ModelContext) {
        let txns = (try? modelContext.fetch(FetchDescriptor<Transaction>())) ?? []
        let recs = (try? modelContext.fetch(FetchDescriptor<RecurringTransaction>())) ?? []
        
        // Don't back up if it is only seeded data and they haven't modified it
        // We only back up when they manually log, modify, or do their personal SMS parses
        let backupTxns = txns.map { BackupTransaction(from: $0) }
        let backupRecs = recs.map { BackupRecurring(from: $0) }
        
        let master = MasterBackup(transactions: backupTxns, recurring: backupRecs)
        
        if let data = try? JSONEncoder().encode(master) {
            KeychainHelper.standard.save(data, service: service, account: account)
            print("Successfully backed up \(txns.count) transactions and \(recs.count) schedules to secure Keychain!")
        }
    }
    
    @MainActor
    public static func restoreIfEmpty(modelContext: ModelContext) -> Bool {
        let txnDescriptor = FetchDescriptor<Transaction>()
        guard let existing = try? modelContext.fetch(txnDescriptor), existing.isEmpty else {
            return false
        }
        
        guard let data = KeychainHelper.standard.read(service: service, account: account),
              let master = try? JSONDecoder().decode(MasterBackup.self, from: data) else {
            return false
        }
        
        print("Restoring \(master.transactions.count) transactions and \(master.recurring.count) templates from secure Keychain...")
        
        for bTxn in master.transactions {
            modelContext.insert(bTxn.toTransaction())
        }
        
        for bRec in master.recurring {
            modelContext.insert(bRec.toRecurring())
        }
        
        try? modelContext.save()
        return true
    }
    
    public static func wipeKeychainBackup() {
        KeychainHelper.standard.delete(service: service, account: account)
    }
}

// MARK: - Apple native Dynamic Island Live Activity Attributes
#if canImport(ActivityKit)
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

public final class LiveActivityManager {
    public static let shared = LiveActivityManager()
    private init() {}
    
    private var activeActivity: Activity<TransactionAttributes>? = nil
    
    public func startLiveActivity(merchant: String, amount: Double, paymentDetail: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("Live Activities are not authorized/enabled on this device.")
            return
        }
        
        // End any existing transaction live activity first
        endLiveActivity()
        
        let attributes = TransactionAttributes(id: UUID())
        let state = TransactionAttributes.ContentState(
            merchant: merchant,
            amount: amount,
            paymentDetail: paymentDetail
        )
        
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
            await activity.end(nil, dismissalPolicy: .immediate)
            activeActivity = nil
            print("Ended Apple native Live Activity.")
        }
    }
}
#endif
