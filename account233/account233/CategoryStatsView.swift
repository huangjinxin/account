import SwiftUI
import SwiftData

struct CategoryStatsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var selectedMonth = Date()

    private var year: Int { Calendar.current.component(.year, from: selectedMonth) }
    private var month: Int { Calendar.current.component(.month, from: selectedMonth) }
    private var monthLabel: String { "\(year)年\(month)月" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Month picker
                    HStack {
                        Button {
                            withAnimation { selectedMonth = Calendar.current.date(byAdding: .month, value: -1, to: selectedMonth) ?? selectedMonth }
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.title3)
                        }

                        Text(monthLabel)
                            .font(.title3.weight(.semibold))
                            .frame(maxWidth: .infinity)

                        Button {
                            withAnimation { selectedMonth = Calendar.current.date(byAdding: .month, value: 1, to: selectedMonth) ?? selectedMonth }
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.title3)
                        }
                    }
                    .padding(.horizontal)

                    // Expense section
                    let expenses = LedgerService.expenseDistribution(year: year, month: month, in: modelContext)
                    let expenseTotal = expenses.reduce(Decimal(0)) { $0 + $1.total }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Circle().fill(.red).frame(width: 8, height: 8)
                            Text("支出")
                                .font(.headline)
                                .foregroundColor(.red)
                            Spacer()
                            Text("共 ¥\(NSDecimalNumber(decimal: expenseTotal).doubleValue, specifier: "%.2f")")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }

                        if expenses.isEmpty {
                            Text("本月暂无支出")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 20)
                        } else {
                            ForEach(expenses) { item in
                                let pct = expenseTotal > 0 ? Double(truncating: NSDecimalNumber(decimal: item.total / expenseTotal)) : 0
                                VStack(spacing: 6) {
                                    HStack {
                                        Text(item.name)
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                        Text("¥\(NSDecimalNumber(decimal: item.total).doubleValue, specifier: "%.2f")")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                    }
                                    ProgressView(value: pct)
                                        .tint(.red)
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)

                    // Income section
                    let incomes = LedgerService.incomeDistribution(year: year, month: month, in: modelContext)
                    let incomeTotal = incomes.reduce(Decimal(0)) { $0 + $1.total }

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Circle().fill(.green).frame(width: 8, height: 8)
                            Text("收入")
                                .font(.headline)
                                .foregroundColor(.green)
                            Spacer()
                            Text("共 ¥\(NSDecimalNumber(decimal: incomeTotal).doubleValue, specifier: "%.2f")")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }

                        if incomes.isEmpty {
                            Text("本月暂无收入")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 20)
                        } else {
                            ForEach(incomes) { item in
                                let pct = incomeTotal > 0 ? Double(truncating: NSDecimalNumber(decimal: item.total / incomeTotal)) : 0
                                VStack(spacing: 6) {
                                    HStack {
                                        Text(item.name)
                                            .font(.subheadline.weight(.medium))
                                        Spacer()
                                        Text("¥\(NSDecimalNumber(decimal: item.total).doubleValue, specifier: "%.2f")")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                    }
                                    ProgressView(value: pct)
                                        .tint(.green)
                                }
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("分类统计")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

#Preview {
    CategoryStatsView()
        .modelContainer(for: [Transaction.self, Account.self, Tag.self, Entry.self], inMemory: true)
}
