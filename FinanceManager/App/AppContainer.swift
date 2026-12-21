import Foundation
import Observation
import SwiftData

/// Простое внедрение зависимостей: сервисы создаются один раз и передаются в ViewModel.
/// В тестах контейнер собирается на базе в памяти.
@MainActor
@Observable
final class AppContainer {
    let modelContext: ModelContext
    let analytics: AnalyticsService
    let budget: BudgetService
    let transactions: TransactionService
    let lock: LockService
    let templates: TemplateService
    let export: ExportService
    /// Меняется после каждой записи операции: экраны по нему понимают, что пора пересчитать данные.
    private(set) var revision = 0

    init(modelContext: ModelContext, notifier: LimitNotifying = LocalLimitNotifier(), lock: LockService? = nil) {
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
            Task { await self.budget.checkLimits(after: transaction) }
        }
    }

    /// Сообщает экранам, что данные изменились (операции, счета, категории, лимиты).
    func notifyChanged() {
        revision += 1
    }
}
