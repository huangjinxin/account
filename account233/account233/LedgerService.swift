import Foundation
import SwiftData

// MARK: - Errors
enum LedgerError: LocalizedError {
    case unbalanced(net: Decimal)
    case noDefaultAsset
    case transactionNotFound
    case accountNotFound

    var errorDescription: String? {
        switch self {
        case .unbalanced(let net): return "分录不平，差额 ¥\(net)"
        case .noDefaultAsset: return "没有默认资产账户"
        case .transactionNotFound: return "交易不存在"
        case .accountNotFound: return "账户不存在"
        }
    }
}

// MARK: - Entry Analysis Result
struct TransactionDisplay: Identifiable {
    let id: UUID
    let date: Date
    let description: String
    let amount: Decimal
    let type: TransactionType
    let categoryName: String
    let counterpartyName: String
    let tags: [Tag]
    let entries: [Entry]

    enum TransactionType: String {
        case expense, income
    }
}

// MARK: - Transaction Filter
struct TransactionFilter {
    var type: TransactionDisplay.TransactionType? = nil
    var search: String = ""
    var dateFrom: Date? = nil
    var dateTo: Date? = nil
    var limit: Int = 50
}

// MARK: - Core Ledger Service
struct LedgerService {

    // MARK: Build Entries (mirrors Web: entries.ts/buildEntries)
    static func buildEntries(
        type: TransactionDisplay.TransactionType,
        categoryId: UUID,
        assetAccountId: UUID,
        amount: Decimal,
        in context: ModelContext
    ) throws -> [Entry] {
        guard let asset = fetchAccount(id: assetAccountId, in: context) else {
            throw LedgerError.accountNotFound
        }
        guard let category = fetchAccount(id: categoryId, in: context) else {
            throw LedgerError.accountNotFound
        }

        switch type {
        case .expense:
            return [
                Entry(account: category, amount: -amount),
                Entry(account: asset, amount: amount),
            ]
        case .income:
            return [
                Entry(account: asset, amount: -amount),
                Entry(account: category, amount: amount),
            ]
        }
    }

    // MARK: Create Transaction (mirrors Web: ledger.ts/createDoubleEntryTransaction)
    @discardableResult
    static func createTransaction(
        in context: ModelContext,
        date: Date,
        description: String,
        entries: [Entry],
        tags: [Tag] = [],
        installment: InstallmentPlan? = nil,
        recurring: RecurringTemplate? = nil
    ) throws -> Transaction {
        let net = entries.reduce(Decimal(0)) { $0 + $1.amount }
        guard abs(net) < Decimal(0.001) else {
            throw LedgerError.unbalanced(net: net)
        }

        let tx = Transaction(
            date: date,
            description: description,
            entries: entries,
            tags: tags
        )
        entries.forEach { $0.transaction = tx }
        installment?.transaction = tx
        recurring?.transaction = tx
        tx.installment = installment
        tx.recurring = recurring

        context.insert(tx)
        return tx
    }

    // MARK: Quick Entry (mirrors Web: ledger.ts/quickEntry)
    @discardableResult
    static func quickEntry(
        in context: ModelContext,
        type: TransactionDisplay.TransactionType,
        amount: Decimal,
        description: String,
        categoryId: UUID,
        assetAccountId: UUID,
        tags: [Tag] = []
    ) throws -> Transaction {
        let entries = try buildEntries(
            type: type,
            categoryId: categoryId,
            assetAccountId: assetAccountId,
            amount: amount,
            in: context
        )
        return try createTransaction(
            in: context,
            date: Date(),
            description: description,
            entries: entries,
            tags: tags
        )
    }

    // MARK: Delete Transaction (move to recycle bin)
    static func deleteTransaction(_ transaction: Transaction, in context: ModelContext) throws {
        let encoder = JSONEncoder()
        let entryData = transaction.entries.map { EntrySnapshot(
            accountId: $0.account.id,
            accountName: $0.account.name,
            accountType: $0.account.type.rawValue,
            amount: ($0.amount as NSDecimalNumber).doubleValue,
            currencyCode: $0.currencyCode
        )}
        let entriesJson = String(data: try encoder.encode(entryData), encoding: .utf8) ?? "[]"

        let tagIds = transaction.tags.map(\.id.uuidString)
        let tagIdsJson = tagIds.isEmpty ? nil : String(data: try encoder.encode(tagIds), encoding: .utf8)

        let deleted = DeletedTransaction(
            originalId: transaction.id,
            description: transaction.desc,
            date: transaction.date,
            entriesJson: entriesJson,
            tagIds: tagIdsJson
        )
        context.insert(deleted)
        context.delete(transaction)
    }

    // MARK: Recover Transaction
    static func recoverTransaction(deletedId: UUID, in context: ModelContext) throws {
        let fd = FetchDescriptor<DeletedTransaction>(
            predicate: #Predicate { $0.id == deletedId }
        )
        guard let deleted = try context.fetch(fd).first else {
            throw LedgerError.transactionNotFound
        }

        let decoder = JSONDecoder()
        guard let entryData = try? decoder.decode([EntrySnapshot].self, from: Data(deleted.entriesJson.utf8)) else {
            throw LedgerError.transactionNotFound
        }

        var entries: [Entry] = []
        for snap in entryData {
            guard let account = fetchAccount(id: snap.accountId, in: context) else { continue }
            entries.append(Entry(account: account, amount: Decimal(snap.amount)))
        }

        var tags: [Tag] = []
        if let tagIdsJson = deleted.tagIds,
           let tagIdStrings = try? decoder.decode([String].self, from: Data(tagIdsJson.utf8)) {
            for idStr in tagIdStrings {
                guard let uuid = UUID(uuidString: idStr) else { continue }
                let tagFd = FetchDescriptor<Tag>(predicate: #Predicate { $0.id == uuid })
                if let tag = try context.fetch(tagFd).first {
                    tags.append(tag)
                }
            }
        }

        let tx = Transaction(
            date: deleted.date,
            description: deleted.desc,
            entries: entries,
            tags: tags
        )
        entries.forEach { $0.transaction = tx }
        context.insert(tx)

        deleted.recoveredAt = Date()
    }

    // MARK: Query Transactions
    static func fetchTransactions(filter: TransactionFilter = TransactionFilter(), in context: ModelContext) -> [Transaction] {
        var predicate: Predicate<Transaction>?

        if let type = filter.type {
            let typeRaw = type == .expense ? AccountType.expense.rawValue : AccountType.revenue.rawValue
            predicate = #Predicate { transaction in
                transaction.entries.contains { entry in
                    entry.account.type.rawValue == typeRaw
                }
            }
        }

        if !filter.search.isEmpty {
            let search = filter.search
            if let existingPredicate = predicate {
                predicate = #Predicate { transaction in
                    transaction.desc.localizedStandardContains(search) && existingPredicate.evaluate(transaction)
                }
            } else {
                predicate = #Predicate { transaction in
                    transaction.desc.localizedStandardContains(search)
                }
            }
        }

        var descriptor = FetchDescriptor<Transaction>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = filter.limit

        return (try? context.fetch(descriptor)) ?? []
    }

    // MARK: Analyze Entries (mirrors Web: entries.ts/analyzeEntries)
    static func analyze(transaction: Transaction) -> TransactionDisplay {
        let entries = transaction.entries
        let catEntry = entries.first { $0.account.type == .expense || $0.account.type == .revenue }
        guard let cat = catEntry else {
            return TransactionDisplay(
                id: transaction.id, date: transaction.date,
                description: transaction.desc,
                amount: 0, type: .expense,
                categoryName: "未知", counterpartyName: "",
                tags: transaction.tags, entries: entries
            )
        }
        let isExpense = cat.account.type == .expense
        let other = entries.first { $0.id != cat.id }
        return TransactionDisplay(
            id: transaction.id,
            date: transaction.date,
            description: transaction.desc,
            amount: abs(cat.amount),
            type: isExpense ? .expense : .income,
            categoryName: cat.account.name,
            counterpartyName: other?.account.name ?? "",
            tags: transaction.tags,
            entries: entries
        )
    }

    // MARK: Distribution (monthly)
    struct CategoryTotal: Identifiable {
        let id = UUID()
        let name: String
        let total: Decimal
    }

    static func expenseDistribution(year: Int, month: Int, in context: ModelContext) -> [CategoryTotal] {
        let start = Calendar.current.date(from: DateComponents(year: year, month: month, day: 1))!
        let end = Calendar.current.date(from: DateComponents(year: year, month: month + 1, day: 0))!

        let predicate = #Predicate<Transaction> { transaction in
            transaction.date >= start && transaction.date <= end
        }
        let descriptor = FetchDescriptor<Transaction>(predicate: predicate)
        let transactions = (try? context.fetch(descriptor)) ?? []

        var grouped: [String: Decimal] = [:]
        for tx in transactions {
            for entry in tx.entries where entry.account.type == .expense && entry.amount < 0 {
                let name = entry.account.name
                grouped[name] = (grouped[name] ?? 0) + abs(entry.amount)
            }
        }
        return grouped.map { CategoryTotal(name: $0.key, total: $0.value) }
            .sorted { $0.total > $1.total }
    }

    static func incomeDistribution(year: Int, month: Int, in context: ModelContext) -> [CategoryTotal] {
        let start = Calendar.current.date(from: DateComponents(year: year, month: month, day: 1))!
        let end = Calendar.current.date(from: DateComponents(year: year, month: month + 1, day: 0))!

        let predicate = #Predicate<Transaction> { transaction in
            transaction.date >= start && transaction.date <= end
        }
        let descriptor = FetchDescriptor<Transaction>(predicate: predicate)
        let transactions = (try? context.fetch(descriptor)) ?? []

        var grouped: [String: Decimal] = [:]
        for tx in transactions {
            for entry in tx.entries where entry.account.type == .revenue {
                grouped[entry.account.name] = (grouped[entry.account.name] ?? 0) + abs(entry.amount)
            }
        }
        return grouped.map { CategoryTotal(name: $0.key, total: $0.value) }
            .sorted { $0.total > $1.total }
    }

    // MARK: Helpers
    private static func fetchAccount(id: UUID, in context: ModelContext) -> Account? {
        let fd = FetchDescriptor<Account>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(fd).first
    }

    // MARK: Account summary
    struct AccountSummary {
        let totalExpense: Decimal
        let totalIncome: Decimal
        let netBalance: Decimal
    }

    static func accountSummary(in context: ModelContext) -> AccountSummary {
        let descriptor = FetchDescriptor<Transaction>()
        let transactions = (try? context.fetch(descriptor)) ?? []

        var expense: Decimal = 0
        var income: Decimal = 0
        var net: Decimal = 0

        for tx in transactions {
            for entry in tx.entries {
                net += entry.amount
                if entry.account.type == .expense && entry.amount < 0 {
                    expense += abs(entry.amount)
                }
                if entry.account.type == .revenue && entry.amount > 0 {
                    income += entry.amount
                }
            }
        }
        return AccountSummary(totalExpense: expense, totalIncome: income, netBalance: net)
    }
}

// MARK: - Helper Codable
private struct EntrySnapshot: Codable {
    let accountId: UUID
    let accountName: String
    let accountType: String
    let amount: Double
    let currencyCode: String
}
