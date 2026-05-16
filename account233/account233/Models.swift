import Foundation
import SwiftData

// MARK: - Enums
enum AccountType: String, Codable, CaseIterable, Comparable {
    case assets = "Assets"
    case liabilities = "Liabilities"
    case equity = "Equity"
    case revenue = "Revenue"
    case expense = "Expense"

    static func < (lhs: AccountType, rhs: AccountType) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var label: String {
        switch self {
        case .assets: return "资产"
        case .liabilities: return "负债"
        case .equity: return "权益"
        case .revenue: return "收入"
        case .expense: return "费用"
        }
    }
}

enum PlanStatus: String, Codable {
    case active = "Active"
    case completed = "Completed"
    case cancelled = "Cancelled"
}

enum RecurFrequency: String, Codable, CaseIterable {
    case daily = "Daily"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case yearly = "Yearly"

    var label: String {
        switch self {
        case .daily: return "每天"
        case .weekly: return "每周"
        case .monthly: return "每月"
        case .yearly: return "每年"
        }
    }
}

// MARK: - Account
@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var name: String
    var type: AccountType
    var prompt: String?
    var isDefault: Bool
    @Relationship(deleteRule: .nullify, inverse: \Account.parent) var children: [Account]?
    var parent: Account?
    var createdAt: Date

    init(name: String, type: AccountType, prompt: String? = nil, isDefault: Bool = false, parent: Account? = nil) {
        self.id = UUID()
        self.name = name
        self.type = type
        self.prompt = prompt
        self.isDefault = isDefault
        self.parent = parent
        self.createdAt = Date()
    }
}

// MARK: - Tag
@Model
final class Tag {
    @Attribute(.unique) var id: UUID
    var name: String
    var color: String
    var createdAt: Date

    init(name: String, color: String = "#6b7280") {
        self.id = UUID()
        self.name = name
        self.color = color
        self.createdAt = Date()
    }
}

// MARK: - Entry
@Model
final class Entry {
    @Attribute(.unique) var id: UUID
    var transaction: Transaction?
    var account: Account
    var amount: Decimal
    var currencyCode: String
    var createdAt: Date

    init(account: Account, amount: Decimal, currencyCode: String = "CNY") {
        self.id = UUID()
        self.account = account
        self.amount = amount
        self.currencyCode = currencyCode
        self.createdAt = Date()
    }
}

// MARK: - InstallmentPlan
@Model
final class InstallmentPlan {
    @Attribute(.unique) var id: UUID
    var transaction: Transaction?
    var totalMonths: Int
    var currentMonth: Int
    var interestRate: Decimal?
    var status: String
    var createdAt: Date

    init(totalMonths: Int, interestRate: Decimal? = nil) {
        self.id = UUID()
        self.totalMonths = totalMonths
        self.currentMonth = 1
        self.interestRate = interestRate
        self.status = PlanStatus.active.rawValue
        self.createdAt = Date()
    }
}

// MARK: - RecurringTemplate
@Model
final class RecurringTemplate {
    @Attribute(.unique) var id: UUID
    var transaction: Transaction?
    var frequency: String
    var nextExecutionDate: Date
    var isActive: Bool
    var createdAt: Date

    init(frequency: String, nextExecutionDate: Date) {
        self.id = UUID()
        self.frequency = frequency
        self.nextExecutionDate = nextExecutionDate
        self.isActive = true
        self.createdAt = Date()
    }
}

// MARK: - Transaction (Core)
@Model
final class Transaction {
    @Attribute(.unique) var id: UUID
    var date: Date
    var desc: String
    var currencyCode: String
    @Relationship(deleteRule: .cascade) var entries: [Entry]
    var tags: [Tag]
    @Relationship(deleteRule: .cascade) var installment: InstallmentPlan?
    @Relationship(deleteRule: .cascade) var recurring: RecurringTemplate?
    var createdAt: Date

    init(date: Date, description: String, entries: [Entry], tags: [Tag] = [], currencyCode: String = "CNY") {
        self.id = UUID()
        self.date = date
        self.desc = description
        self.currencyCode = currencyCode
        self.entries = entries
        self.tags = tags
        self.createdAt = Date()
    }
}

// MARK: - DeletedTransaction (Recycle Bin)
@Model
final class DeletedTransaction {
    @Attribute(.unique) var id: UUID
    var originalId: UUID
    var desc: String
    var date: Date
    var currencyCode: String
    var entriesJson: String
    var tagIds: String?
    var deletedAt: Date
    var recoveredAt: Date?

    init(originalId: UUID, description: String, date: Date, currencyCode: String = "CNY", entriesJson: String, tagIds: String? = nil) {
        self.id = UUID()
        self.originalId = originalId
        self.desc = description
        self.date = date
        self.currencyCode = currencyCode
        self.entriesJson = entriesJson
        self.tagIds = tagIds
        self.deletedAt = Date()
    }
}
