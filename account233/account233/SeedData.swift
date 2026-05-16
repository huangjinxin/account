import Foundation
import SwiftData

// MARK: - Account Type + Display
struct CategoryDisplay: Identifiable {
    let id: UUID
    let name: String
    let icon: String

    static let iconMap: [String: String] = [
        "餐饮": "fork.knife",
        "交通": "car.fill",
        "购物": "bag.fill",
        "娱乐": "gamecontroller.fill",
        "居住": "house.fill",
        "工资收入": "dollarsign.circle.fill",
    ]

    init(account: Account) {
        self.id = account.id
        self.name = account.name
        self.icon = Self.iconMap[account.name] ?? "circle.fill"
    }
}

// MARK: - Seed Data
struct SeedData {

    /// Insert preset accounts and tags if the database is empty
    static func insertIfNeeded(modelContext: Context) {
        let accountCount = try? modelContext.fetchCount(FetchDescriptor<Account>())
        if accountCount ?? 0 > 0 { return }

        // Create parent accounts first
        let 资产 = Account(name: "资产", type: .assets)
        let 负债 = Account(name: "负债", type: .liabilities)
        let 权益 = Account(name: "权益", type: .equity)
        let 收入 = Account(name: "收入", type: .revenue)
        let 费用 = Account(name: "费用", type: .expense)

        let 现金 = Account(name: "现金", type: .assets, isDefault: true, parent: 资产)
        let 银行存款 = Account(name: "银行存款", type: .assets, parent: 资产)
        let 应收款 = Account(name: "应收款", type: .assets, parent: 资产)

        let 应付款 = Account(name: "应付款", type: .liabilities, parent: 负债)

        let 工资收入 = Account(name: "工资收入", type: .revenue, parent: 收入)

        let 餐饮 = Account(name: "餐饮", type: .expense, prompt: "亲爱的吃了什么？", parent: 费用)
        let 交通 = Account(name: "交通", type: .expense, prompt: "去哪里？坐了什么？", parent: 费用)
        let 购物 = Account(name: "购物", type: .expense, prompt: "买了什么好东西？", parent: 费用)
        let 娱乐 = Account(name: "娱乐", type: .expense, prompt: "今天玩了什么？", parent: 费用)
        let 居住 = Account(name: "居住", type: .expense, prompt: "关于家的什么开销？", parent: 费用)

        for account in [资产, 负债, 权益, 收入, 费用, 现金, 银行存款, 应收款, 应付款, 工资收入, 餐饮, 交通, 购物, 娱乐, 居住] {
            modelContext.insert(account)
        }

        // Tags
        let tags = [
            Tag(name: "日常", color: "#6b7280"),
            Tag(name: "必需", color: "#f59e0b"),
            Tag(name: "享受", color: "#ec4899"),
            Tag(name: "工作", color: "#3b82f6"),
            Tag(name: "学习", color: "#8b5cf6"),
        ]
        for tag in tags {
            modelContext.insert(tag)
        }

        try? modelContext.save()
    }

    /// Helper type alias for SwiftData context
    typealias Context = ModelContext

    /// Fetch all leaf expense accounts (children of 费用)
    static func expenseAccounts(in context: Context) -> [Account] {
        let rawType = AccountType.expense.rawValue
        let predicate = #Predicate<Account> { $0.type.rawValue == rawType }
        let descriptor = FetchDescriptor<Account>(predicate: predicate, sortBy: [SortDescriptor(\.name)])
        return ((try? context.fetch(descriptor)) ?? []).filter { $0.parent != nil }
    }

    /// Fetch all leaf revenue accounts (children of 收入)
    static func incomeAccounts(in context: Context) -> [Account] {
        let rawType = AccountType.revenue.rawValue
        let predicate = #Predicate<Account> { $0.type.rawValue == rawType }
        let descriptor = FetchDescriptor<Account>(predicate: predicate, sortBy: [SortDescriptor(\.name)])
        return ((try? context.fetch(descriptor)) ?? []).filter { $0.parent != nil }
    }

    /// Fetch the default asset account
    static func defaultAssetAccount(in context: Context) -> Account? {
        let predicate = #Predicate<Account> { $0.isDefault == true }
        let descriptor = FetchDescriptor<Account>(predicate: predicate)
        return (try? context.fetch(descriptor)).flatMap { $0.first { $0.parent != nil } }
    }

    /// Fetch all tags
    static func allTags(in context: Context) -> [Tag] {
        let descriptor = FetchDescriptor<Tag>(sortBy: [SortDescriptor(\.name)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Fetch all leaf accounts (for account management)
    static func allLeafAccounts(in context: Context) -> [Account] {
        let descriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\.type), SortDescriptor(\.name)])
        return ((try? context.fetch(descriptor)) ?? []).filter { $0.parent != nil }
    }
}
