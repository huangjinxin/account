import SwiftUI
import SwiftData

@main
struct account233App: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: Account.self, Tag.self, Entry.self, Transaction.self,
                    InstallmentPlan.self, RecurringTemplate.self, DeletedTransaction.self
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    SeedData.insertIfNeeded(modelContext: container.mainContext)
                }
        }
        .modelContainer(container)
    }
}
