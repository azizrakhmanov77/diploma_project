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
        appContainer = AppContainer(modelContext: container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            RootView(container: appContainer)
        }
        .modelContainer(container)
    }
}

/// Нижняя панель вкладок по карте экранов (рис. 2.2). Остальные вкладки появятся в следующих коммитах.
struct RootView: View {
    let container: AppContainer

    var body: some View {
        TabView {
            HomeView(container: container)
                .tabItem { Label("Главная", systemImage: "house.fill") }
        }
        .tint(.brand)
    }
}
