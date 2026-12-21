import Foundation
import Observation
import SwiftData

/// Экран «Аналитика» (макет Analytics, ФТ-07): структура расходов или доходов за месяц и динамика за полгода.
@MainActor
@Observable
final class AnalyticsViewModel {
    enum Mode: String, CaseIterable, Identifiable {
        case expense, income
        var id: String { rawValue }
        var title: String { self == .expense ? "Расходы" : "Доходы" }
    }

    struct Slice: Identifiable, Equatable {
        let id: UUID
        let name: String
        let colorHex: String
        let amount: Decimal
        let share: Decimal?
        let dynamics: Decimal?
    }

    struct MonthBar: Identifiable, Equatable {
        var id: Date { month }
        let month: Date
        let income: Decimal
        let expense: Decimal
    }

    var mode: Mode = .expense { didSet { load() } }
    private(set) var month: MonthInterval
    private(set) var slices: [Slice] = []
    private(set) var total: Decimal = 0
    private(set) var compareText = ""
    private(set) var history: [MonthBar] = []

    private let container: AppContainer
    private let now: () -> Date

    init(container: AppContainer, now: @escaping () -> Date = { .now }) {
        self.container = container
        self.now = now
        month = MonthInterval(containing: now())
    }

    var isCurrentMonth: Bool { month.contains(now()) }
    var previousMonthName: String { month.previous().start.formatted(.dateTime.month(.wide).locale(appLocale)) }

    func showPreviousMonth() { month = month.previous(); load() }
    func showNextMonth() {
        guard !isCurrentMonth else { return }
        month = MonthInterval(containing: month.end)
        load()
    }

    func load() {
        let analytics = container.analytics
        guard let current = try? analytics.operations(in: month),
              let previous = try? analytics.operations(in: month.previous()) else { return }
        let categories = (try? container.modelContext.fetch(FetchDescriptor<Category>())) ?? []
        let byID = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
        let kind: OperationKind = mode == .expense ? .expense : .income

        let sums = Self.byCategory(current, kind: kind)
        let previousSums = Self.byCategory(previous, kind: kind)
        total = sums.values.reduce(0, +)
        slices = sums
            .map { id, amount in
                Slice(id: id, name: byID[id]?.name ?? "Без категории", colorHex: byID[id]?.colorHex ?? "#8A8FA3",
                      amount: amount,
                      share: FinanceMath.share(categoryExpense: amount, totalExpense: total),
                      dynamics: FinanceMath.dynamics(current: amount, previous: previousSums[id] ?? 0))
            }
            .sorted { $0.amount > $1.amount }

        let income = MonthReportBuilder.sum(current, .income)
        let expense = MonthReportBuilder.sum(current, .expense)
        let previousExpense = MonthReportBuilder.sum(previous, .expense)
        compareText = mode == .expense
            ? Self.compare(expense, previousExpense, previousMonth: previousMonthName)
            : "Сальдо месяца: \(Money.signed(income - expense)) \(Money.symbol(for: CurrencySetting.code))"

        history = (0..<6).reversed().compactMap { offset -> MonthBar? in
            var interval = month
            for _ in 0..<offset { interval = interval.previous() }
            guard let ops = try? analytics.operations(in: interval) else { return nil }
            return MonthBar(month: interval.start,
                            income: MonthReportBuilder.sum(ops, .income),
                            expense: MonthReportBuilder.sum(ops, .expense))
        }
    }

    static func byCategory(_ ops: [OperationValue], kind: OperationKind) -> [UUID: Decimal] {
        ops.reduce(into: [:]) { acc, op in
            guard op.kind == kind, let id = op.categoryID else { return }
            acc[id, default: 0] += op.amount
        }
    }

    /// «На 1,2 % больше, чем в октябре (8 100 000 сум)»
    static func compare(_ current: Decimal, _ previous: Decimal, previousMonth: String) -> String {
        guard let change = FinanceMath.dynamics(current: current, previous: previous) else {
            return "В прошлом месяце расходов не было"
        }
        let monthIn = "в \(previousMonth.prepositional)"
        let amount = Money.format(previous)
        if change == 0 { return "Столько же, сколько \(monthIn) (\(amount))" }
        let word = change > 0 ? "больше" : "меньше"
        return "На \(Percent.format(abs(change))) \(word), чем \(monthIn) (\(amount))"
    }
}

private extension String {
    /// «октябрь» → «октябре», «май» → «мае», «март» → «марте».
    var prepositional: String {
        let lower = lowercased()
        if lower.hasSuffix("ь") || lower.hasSuffix("й") { return String(lower.dropLast()) + "е" }
        return lower + "е"
    }
}
