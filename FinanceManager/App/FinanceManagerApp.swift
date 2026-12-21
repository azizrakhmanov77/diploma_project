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
        Self.seedDemoDataIfNeeded(container: container, app: appContainer)
    }

    /// В отладочной сборке (запуск из Xcode) демо-данные добавляются автоматически при первом запуске этой версии,
    /// чтобы сразу были видны лента, аналитика и бюджет. В релизной сборке – только по аргументу -demoData
    /// или кнопкой «Добавить демо-данные» в настройках. Флаг не дает добавить их повторно после очистки.
    private static func seedDemoDataIfNeeded(container: ModelContainer, app: AppContainer) {
        let arguments = ProcessInfo.processInfo.arguments
        // UI-тесты получают демо-данные только по явному -demoData (тест скриншотов).
        guard !arguments.contains("-uiTesting") || arguments.contains("-demoData") else { return }
        #if DEBUG
        let automatic = !UserDefaults.standard.bool(forKey: "demoDataSeeded") && !arguments.contains("-uiTesting")
        #else
        let automatic = false
        #endif
        let hasOperations = ((try? container.mainContext.fetchCount(FetchDescriptor<FinanceTransaction>())) ?? 0) > 0
        // Автоматически – один раз, даже если вы уже добавили пару своих операций (демо-счета добавятся рядом).
        // По аргументу -demoData – только в пустую базу.
        guard automatic || (arguments.contains("-demoData") && !hasOperations) else { return }
        try? DemoDataSeeder.seed(container: app)
        UserDefaults.standard.set(true, forKey: "demoDataSeeded")
    }

    var body: some Scene {
        WindowGroup {
            RootView(container: appContainer)
        }
        .modelContainer(container)
    }
}
