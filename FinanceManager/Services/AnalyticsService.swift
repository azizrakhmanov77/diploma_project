import Foundation
import SwiftData

@MainActor
protocol AnalyticsServicing {
    func report(for month: MonthInterval) throws -> MonthReport
    func forecast(for month: MonthInterval, today: Date) throws -> (daily: Decimal, total: Decimal)?
}

/// Готовит данные для экранов «Главная», «Аналитика» и «Бюджет».
/// Из базы выбираются только операции нужного периода и предыдущего, расчеты – в FinanceMath.
@MainActor
final class AnalyticsService: AnalyticsServicing {
    private let context: ModelContext
    private let calendar: Calendar

    init(context: ModelContext, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
    }

    func report(for month: MonthInterval) throws -> MonthReport {
        let current = try operations(in: month)
        let previous = try operations(in: month.previous(calendar: calendar))
        return MonthReportBuilder.build(current: current, previous: previous, limits: try limits(for: month))
    }

    /// (2.7) Прогноз расходов до конца месяца по среднему за прошедшие дни.
    func forecast(for month: MonthInterval, today: Date) throws -> (daily: Decimal, total: Decimal)? {
        let spent = MonthReportBuilder.sum(try operations(in: month), .expense)
        return FinanceMath.forecast(
            spentSoFar: spent,
            daysPassed: month.daysPassed(until: today, calendar: calendar),
            daysInMonth: month.daysCount(calendar: calendar)
        )
    }

    /// Сумма расходов по группам 50/30/20 за месяц.
    func needGroupTotals(for month: MonthInterval) throws -> [NeedGroup: Decimal] {
        let start = month.start, end = month.end
        let expenseRaw = OperationKind.expense.rawValue
        let descriptor = FetchDescriptor<FinanceTransaction>(
            predicate: #Predicate { $0.date >= start && $0.date < end && $0.kindRaw == expenseRaw }
        )
        return try context.fetch(descriptor).reduce(into: [:]) { acc, op in
            guard let group = op.category?.needGroup else { return }
            acc[group, default: 0] += op.amount
        }
    }

    func operations(in month: MonthInterval) throws -> [OperationValue] {
        try operations(from: month.start, to: month.end)
    }

    /// Операции за произвольный период [start, end) – для аналитики за год и за выбранные даты (ФТ-07).
    func operations(from start: Date, to end: Date) throws -> [OperationValue] {
        let descriptor = FetchDescriptor<FinanceTransaction>(
            predicate: #Predicate { $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\.date)]
        )
        return try context.fetch(descriptor).map {
            OperationValue(amount: $0.amount, kind: $0.kind, date: $0.date, categoryID: $0.category?.id)
        }
    }

    func limits(for month: MonthInterval) throws -> [UUID: Decimal] {
        let start = month.start
        let descriptor = FetchDescriptor<Budget>(predicate: #Predicate { $0.month == start })
        guard let budget = try context.fetch(descriptor).first else { return [:] }
        return budget.limits.reduce(into: [:]) { acc, limit in
            if let id = limit.category?.id { acc[id] = limit.amount }
        }
    }
}
