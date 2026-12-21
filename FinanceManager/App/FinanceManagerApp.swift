import SwiftData
import SwiftUI

@main
struct FinanceManagerApp: App {
    private let container: ModelContainer

    init() {
        do {
            let inMemory = ProcessInfo.processInfo.arguments.contains("-uiTesting")
            container = try DataStore.makeContainer(inMemory: inMemory)
            try DefaultDataSeeder.seedIfNeeded(container.mainContext)
        } catch {
            fatalError("Не удалось открыть хранилище: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}

/// Временный корневой экран: экраны по рис. 2.2 появятся в следующих коммитах.
struct RootView: View {
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    var body: some View {
        NavigationStack {
            List(categories) { category in
                Label(category.name, systemImage: category.icon)
            }
            .navigationTitle("Категории")
        }
    }
}
