import Foundation
import Observation
import SwiftData

/// Простое внедрение зависимостей: сервисы создаются один раз и передаются в ViewModel.
/// В тестах контейнер собирается на базе в памяти.
@MainActor
@Observable
final class AppContainer {
    /// Контейнер хранится здесь, чтобы база жила не меньше сервисов и фоновых проверок лимитов.
    let modelContainer: ModelContainer
    let modelContext: ModelContext
    let analytics: AnalyticsService
    let budget: BudgetService
    let transactions: TransactionService
    let lock: LockService
    let templates: TemplateService
    let export: ExportService
    /// Меняется после каждой записи операции: экраны по нему понимают, что пора пересчитать данные.
    private(set) var revision = 0
    /// Последняя запущенная проверка лимитов: тесты дожидаются ее, прежде чем проверять результат.
    private(set) var pendingLimitCheck: Task<Void, Never>?

    init(modelContainer: ModelContainer, notifier: LimitNotifying = LocalLimitNotifier(), lock: LockService? = nil) {
        self.modelContainer = modelContainer
        let modelContext = modelContainer.mainContext
        self.modelContext = modelContext
        self.lock = lock ?? LockService()
        let analytics = AnalyticsService(context: modelContext)
        let budget = BudgetService(context: modelContext, notifier: notifier)
        self.analytics = analytics
        self.budget = budget
        // Обработчик ссылается на self, поэтому назначается после инициализации всех полей.
        let transactions = TransactionService(context: modelContext)
        self.transactions = transactions
        self.templates = TemplateService(context: modelContext, transactions: transactions)
        self.export = ExportService(context: modelContext)
        self.transactions.onChangeHandler = { [weak self] transaction in
            guard let self else { return }
            self.notifyChanged()
            self.pendingLimitCheck = Task { await self.budget.checkLimits(after: transaction) }
        }
    }

    /// Сообщает экранам, что данные изменились (операции, счета, категории, лимиты).
    func notifyChanged() {
        revision += 1
    }
}
