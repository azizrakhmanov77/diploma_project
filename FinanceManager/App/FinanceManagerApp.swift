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
        // Запуск с аргументом -demoData (Edit Scheme → Arguments) сразу заполняет пустую базу демо-данными.
        if ProcessInfo.processInfo.arguments.contains("-demoData"),
           (try? container.mainContext.fetchCount(FetchDescriptor<Account>())) == 0 {
            try? DemoDataSeeder.seed(container: appContainer)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(container: appContainer)
        }
        .modelContainer(container)
    }
}
