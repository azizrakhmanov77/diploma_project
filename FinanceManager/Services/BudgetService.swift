import Foundation
import SwiftData
import UserNotifications

/// Отправка уведомлений вынесена за протокол, чтобы в тестах ее можно было подменить.
protocol LimitNotifying: Sendable {
    func notify(categoryName: String, status: LimitStatus, execution: Decimal?) async
}

struct LocalLimitNotifier: LimitNotifying {
    func notify(categoryName: String, status: LimitStatus, execution: Decimal?) async {
        let content = UNMutableNotificationContent()
        content.title = "\(categoryName): \(status.title.lowercased())"
        if let execution {
            content.body = "Израсходовано \(execution.formatted(.number.precision(.fractionLength(0...1)))) % лимита"
        }
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}

@MainActor
protocol BudgetServicing {
    func budget(for month: MonthInterval) throws -> Budget
    func setLimit(_ amount: Decimal?, for category: Category, month: MonthInterval) throws
    func copyLimits(from source: MonthInterval, to target: MonthInterval) throws
    func checkLimits(after transaction: FinanceTransaction?) async
}

/// Бюджет на месяц и контроль лимитов по алгоритму рис. 2.7.
@MainActor
final class BudgetService: BudgetServicing {
    private let context: ModelContext
    private let notifier: LimitNotifying
    private let calendar: Calendar

    init(context: ModelContext, notifier: LimitNotifying = LocalLimitNotifier(), calendar: Calendar = .current) {
        self.context = context
        self.notifier = notifier
        self.calendar = calendar
    }

    /// Возвращает бюджет месяца, создавая его при первом обращении.
    func budget(for month: MonthInterval) throws -> Budget {
        let start = month.start
        if let existing = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate { $0.month == start })).first {
            return existing
        }
        let budget = Budget(month: start)
        context.insert(budget)
        try context.save()
        return budget
    }

    /// Устанавливает лимит категории (ФТ-08). `nil` или ноль снимают лимит.
    func setLimit(_ amount: Decimal?, for category: Category, month: MonthInterval) throws {
        let budget = try budget(for: month)
        let existing = budget.limits.first { $0.category?.id == category.id }
        switch (existing, amount) {
        case let (limit?, value?) where value > 0:
            limit.amount = value
            limit.lastNotifiedStatusRaw = nil
        case let (limit?, _):
            context.delete(limit)
        case let (nil, value?) where value > 0:
            let limit = CategoryLimit(amount: value, category: category)
            limit.budget = budget
            context.insert(limit)
        default:
            break
        }
        try context.save()
    }

    /// Перенос лимитов прошлого месяца, чтобы не вводить их заново.
    func copyLimits(from source: MonthInterval, to target: MonthInterval) throws {
        let from = try budget(for: source)
        let to = try budget(for: target)
        guard to.limits.isEmpty else { return }
        for limit in from.limits {
            guard let category = limit.category else { continue }
            let copy = CategoryLimit(amount: limit.amount, category: category)
            copy.budget = to
            context.insert(copy)
        }
        try context.save()
    }

    /// Проверка после записи операции: уведомление только при переходе в более тяжелый статус.
    func checkLimits(after transaction: FinanceTransaction?) async {
        guard let transaction, transaction.kind == .expense, let category = transaction.category else { return }
        let month = MonthInterval(containing: transaction.date, calendar: calendar)
        guard let budget = try? budget(for: month),
              let limit = budget.limits.first(where: { $0.category?.id == category.id }) else { return }

        let spent = (try? spent(in: category, month: month)) ?? 0
        let status = LimitStatus(spent: spent, limit: limit.amount)
        let previous = limit.lastNotifiedStatusRaw.flatMap(LimitStatus.init(rawValue:))
        guard status.shouldNotify(previous: previous) else { return }

        limit.lastNotifiedStatusRaw = status.rawValue
        try? context.save()
        await notifier.notify(
            categoryName: category.name, status: status,
            execution: FinanceMath.limitExecution(spent: spent, limit: limit.amount)
        )
    }

    func spent(in category: Category, month: MonthInterval) throws -> Decimal {
        let start = month.start, end = month.end, id = category.id
        let expenseRaw = OperationKind.expense.rawValue
        let descriptor = FetchDescriptor<FinanceTransaction>(predicate: #Predicate {
            $0.date >= start && $0.date < end && $0.kindRaw == expenseRaw && $0.category?.id == id
        })
        return try context.fetch(descriptor).map(\.amount).reduce(0, +)
    }
}
