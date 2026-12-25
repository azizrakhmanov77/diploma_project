import SwiftUI

/// Пять вкладок по карте экранов (рис. 2.2).
enum AppTab: Hashable {
    case home, operations, analytics, budget, settings
}

struct RootView: View {
    let container: AppContainer
    @State private var selectedTab: AppTab = .home
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Appearance.key) private var appearance = Appearance.system

    var body: some View {
        tabs
            .overlay {
                if container.lock.isLocked {
                    LockView(lock: container.lock).transition(.opacity)
                } else if scenePhase != .active && container.lock.isPasscodeSet {
                    // В переключателе приложений суммы не видны.
                    Theme.background.overlay(Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(Theme.brand))
                        .ignoresSafeArea()
                }
            }
            .animation(.easeInOut(duration: 0.2), value: container.lock.isLocked)
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { container.lock.lock() }
                if phase == .active { container.templates.processDue() }
            }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { HomeView(container: container, selectedTab: $selectedTab) }
                .tabItem { Label("Главная", systemImage: "house") }
                .tag(AppTab.home)

            NavigationStack { OperationsView(container: container) }
                .tabItem { Label("Операции", systemImage: "list.bullet") }
                .tag(AppTab.operations)

            NavigationStack { AnalyticsView(container: container) }
                .tabItem { Label("Аналитика", systemImage: "chart.pie") }
                .tag(AppTab.analytics)

            NavigationStack { BudgetView(container: container) }
                .tabItem { Label("Бюджет", systemImage: "target") }
                .tag(AppTab.budget)

            NavigationStack { SettingsView(container: container) }
                .tabItem { Label("Настройки", systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .tint(Theme.brand)
        // Цвета Theme переключаются вместе с темой (НФТ-02); пользователь может закрепить светлую или темную.
        .preferredColorScheme(appearance.colorScheme)
    }
}

/// Временная заглушка вкладки до появления экрана.
struct PlaceholderView: View {
    let title: String
    var body: some View {
        ContentUnavailableView(title, systemImage: "hammer", description: Text("Экран в разработке"))
            .navigationTitle(title)
    }
}
