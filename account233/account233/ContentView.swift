import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        TabView {
            QuickEntryView()
                .tabItem { Label("记账", systemImage: "plus.circle.fill") }

            TransactionListView()
                .tabItem { Label("交易", systemImage: "list.bullet.rectangle") }

            CategoryStatsView()
                .tabItem { Label("统计", systemImage: "chart.pie.fill") }

            AccountManagementView()
                .tabItem { Label("账户", systemImage: "wallet.pass.fill") }

            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
        .tint(.primary)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Transaction.self, Account.self, Tag.self, Entry.self, InstallmentPlan.self, RecurringTemplate.self, DeletedTransaction.self], inMemory: true)
}
