import SwiftUI
import SwiftData

struct TransactionListView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var searchText = ""
    @State private var filterType: TransactionDisplay.TransactionType? = nil
    @State private var selectedTransaction: Transaction?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filters
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("搜索交易描述...", text: $searchText)
                            .textFieldStyle(.plain)
                    }
                    .padding(10)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal)

                    Picker("类型", selection: $filterType) {
                        Text("全部").tag(nil as TransactionDisplay.TransactionType?)
                        Text("支出").tag(TransactionDisplay.TransactionType.expense as TransactionDisplay.TransactionType?)
                        Text("收入").tag(TransactionDisplay.TransactionType.income as TransactionDisplay.TransactionType?)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                }
                .padding(.vertical, 8)

                // Transaction list
                TransactionListContent(
                    searchText: searchText,
                    filterType: filterType,
                    selectedTransaction: $selectedTransaction
                )
            }
            .navigationTitle("交易历史")
            .navigationBarTitleDisplayMode(.large)
            .sheet(item: $selectedTransaction) { tx in
                TransactionDetailView(transaction: tx)
            }
        }
    }
}

// Separate view to handle @Query properly
struct TransactionListContent: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Transaction.date, order: .reverse) private var allTransactions: [Transaction]

    let searchText: String
    let filterType: TransactionDisplay.TransactionType?
    @Binding var selectedTransaction: Transaction?

    var filtered: [Transaction] {
        allTransactions.filter { tx in
            if !searchText.isEmpty {
                guard tx.desc.localizedStandardContains(searchText) else { return false }
            }
            if let type = filterType {
                let typeRaw = type == .expense ? AccountType.expense.rawValue : AccountType.revenue.rawValue
                let matches = tx.entries.contains { $0.account.type.rawValue == typeRaw }
                guard matches else { return false }
            }
            return true
        }
    }

    var body: some View {
        if filtered.isEmpty {
            ContentUnavailableView(
                "暂无交易记录",
                systemImage: "tray",
                description: Text("开始记账吧")
            )
        } else {
            List {
                ForEach(filtered) { tx in
                    let display = LedgerService.analyze(transaction: tx)
                    Button {
                        selectedTransaction = tx
                    } label: {
                        TransactionRowView(display: display)
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        let tx = filtered[index]
                        try? LedgerService.deleteTransaction(tx, in: modelContext)
                        try? modelContext.save()
                    }
                }
            }
            .listStyle(.plain)
        }
    }
}

struct TransactionRowView: View {
    let display: TransactionDisplay

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(display.description)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(display.date.formatted(.dateTime.year().month().day()))
                        .font(.caption2)
                    if !display.categoryName.isEmpty {
                        Text("·")
                            .font(.caption2)
                        Text(display.categoryName)
                            .font(.caption2)
                    }
                }
                .foregroundColor(.secondary)
                if !display.tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(display.tags) { tag in
                            Circle()
                                .fill(Color(hex: tag.color))
                                .frame(width: 6, height: 6)
                        }
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(display.type == .expense ? "-" : "+")¥\(NSDecimalNumber(decimal: display.amount).doubleValue, specifier: "%.2f")")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(display.type == .expense ? .red : .green)
                Text(display.type == .expense ? "支出" : "收入")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct TransactionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let transaction: Transaction
    let display: TransactionDisplay

    init(transaction: Transaction) {
        self.transaction = transaction
        self.display = LedgerService.analyze(transaction: transaction)
    }

    var body: some View {
        NavigationStack {
            List {
                Section("描述") {
                    Text(transaction.desc)
                }

                Section("日期") {
                    Text(transaction.date.formatted(.dateTime.year().month().day().hour().minute()))
                }

                Section("分录") {
                    ForEach(transaction.entries) { entry in
                        HStack {
                            Text(entry.account.name)
                            Spacer()
                            Text("\(entry.amount < 0 ? "-" : "+")¥\(abs((entry.amount as NSDecimalNumber).doubleValue), specifier: "%.2f")")
                                .foregroundColor(entry.amount < 0 ? .red : .green)
                                .fontWeight(.semibold)
                        }
                    }
                }

                if !display.tags.isEmpty {
                    Section("标签") {
                        HStack(spacing: 8) {
                            ForEach(display.tags) { tag in
                                Text(tag.name)
                                    .font(.caption)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color(hex: tag.color).opacity(0.2))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
            }
            .navigationTitle("交易详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Color hex extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: UInt64
        switch hex.count {
        case 6: (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default: (r, g, b) = (0x6B, 0x72, 0x80)
        }
        self.init(.sRGB, red: Double(r)/255, green: Double(g)/255, blue: Double(b)/255, opacity: 1)
    }
}
