import SwiftData
import SwiftUI

@main
struct FinanceManagerApp: App {
    private let container: ModelContainer
    private let appContainer: AppContainer

    init() {
        do {
            let inMemory = ProcessInfo.processInfo.arguments.contains("-uiTesting")
            container = try DataStore.makeContainer(inMemory: inMemory)
            try DefaultDataSeeder.seedIfNeeded(container.mainContext)
        } catch {
            fatalError("Не удалось открыть хранилище: \(error)")
        }
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        appContainer = AppContainer(
            modelContext: container.mainContext,
            lock: isUITesting ? LockService(store: InMemorySecretStore()) : nil
        )
    }

    var body: some Scene {
        WindowGroup {
            RootView(container: appContainer)
        }
        .modelContainer(container)
    }
}
