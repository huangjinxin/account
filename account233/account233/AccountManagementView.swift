import SwiftUI
import SwiftData

struct AccountManagementView: View {
    var body: some View {
        NavigationStack {
            AccountListContent()
                .navigationTitle("账户管理")
                .navigationBarTitleDisplayMode(.large)
        }
    }
}

struct AccountListContent: View {
    @Environment(\.modelContext) private var modelContext
    @State private var allAccounts: [Account] = []

    private let typeOrder: [AccountType] = [.assets, .liabilities, .equity, .revenue, .expense]

    var body: some View {
        let summary = LedgerService.accountSummary(in: modelContext)

        List {
            // Summary cards
            Section {
                HStack(spacing: 12) {
                    SummaryCard(title: "总支出", amount: summary.totalExpense, color: .red)
                    SummaryCard(title: "总收入", amount: summary.totalIncome, color: .green)
                    SummaryCard(title: "总余额", amount: summary.netBalance, color: .blue)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            // Account groups
            ForEach(typeOrder, id: \.self) { type in
                let accounts = allAccounts.filter { $0.type == type && $0.parent != nil }
                if !accounts.isEmpty {
                    Section(type.label) {
                        ForEach(accounts) { account in
                            AccountRowView(account: account, balance: accountBalance(account))
                        }
                    }
                }
            }
        }
        .onAppear {
            loadAccounts()
        }
    }

    private func loadAccounts() {
        let descriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)])
        allAccounts = (try? modelContext.fetch(descriptor)) ?? []
    }

    private func accountBalance(_ account: Account) -> Decimal {
        let allEntries = (try? modelContext.fetch(FetchDescriptor<Entry>())) ?? []
        let filtered = allEntries.filter { $0.account.id == account.id }
        return filtered.reduce(Decimal(0)) { $0 + $1.amount }
    }
}

struct AccountRowView: View {
    let account: Account
    let balance: Decimal

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(account.name)
                        .font(.subheadline.weight(.medium))
                    if account.isDefault {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundColor(.yellow)
                    }
                    if let parent = account.parent {
                        Text(parent.name)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                if let prompt = account.prompt {
                    Text(prompt)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Text("¥\(NSDecimalNumber(decimal: balance).doubleValue, specifier: "%.2f")")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(balance >= 0 ? .primary : .red)
        }
    }
}

struct SummaryCard: View {
    let title: String
    let amount: Decimal
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(color.opacity(0.7))
            Text("¥\(NSDecimalNumber(decimal: amount).doubleValue, specifier: "%.2f")")
                .font(.title3.weight(.bold))
                .foregroundColor(amount >= 0 ? color : .red)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
