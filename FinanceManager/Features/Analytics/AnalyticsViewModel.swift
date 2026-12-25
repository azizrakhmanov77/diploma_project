import Foundation
import Observation
import SwiftData

/// Экран «Аналитика» (макет Analytics, ФТ-07, ФТ-08): структура расходов или доходов за месяц, год
/// или выбранные даты и столбчатая диаграмма доходов и расходов по месяцам.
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
    /// Месяц, год или свой период (ФТ-07). При смене периода данные пересчитываются.
    var scope: AnalyticsPeriod.Scope = .month { didSet { if scope != oldValue { resetPeriod() } } }
    var customFrom: Date { didSet { if scope == .custom { resetPeriod() } } }
    var customTo: Date { didSet { if scope == .custom { resetPeriod() } } }
    private(set) var period: AnalyticsPeriod
    private(set) var slices: [Slice] = []
    private(set) var total: Decimal = 0
    private(set) var compareText = ""
    private(set) var history: [MonthBar] = []

    private let container: AppContainer
    private let now: () -> Date

    init(container: AppContainer, now: @escaping () -> Date = { .now }) {
        self.container = container
        self.now = now
        let today = now()
        period = .month(containing: today)
        customTo = today
        customFrom = Calendar.current.date(byAdding: .day, value: -29, to: today) ?? today
    }

    /// Месяц из периода (для совместимости с экранами, где показан только месяц).
    var month: MonthInterval { MonthInterval(containing: period.start) }
    var isCurrentPeriod: Bool { period.contains(now()) || period.end > now() }
    var canNavigate: Bool { scope != .custom }

    /// «Декабрь 2026», «2026 год», «01.12 – 30.12.2026».
    var title: String {
        switch scope {
        case .month: return period.start.monthYear
        case .year: return "\(Calendar.current.component(.year, from: period.start)) год"
        case .custom:
            let last = Calendar.current.date(byAdding: .day, value: -1, to: period.end) ?? period.end
            let short = Date.FormatStyle().day(.twoDigits).month(.twoDigits).locale(appLocale)
            let full = Date.FormatStyle().day(.twoDigits).month(.twoDigits).year().locale(appLocale)
            return "\(period.start.formatted(short)) – \(last.formatted(full))"
        }
    }

    func showPrevious() { period = period.previous(); load() }
    func showNext() {
        guard canNavigate, !isCurrentPeriod else { return }
        period = period.next()
        load()
    }
    // Старые имена оставлены для экрана «Главная» и тестов.
    func showPreviousMonth() { showPrevious() }
    func showNextMonth() { showNext() }

    private func resetPeriod() {
        switch scope {
        case .month: period = .month(containing: now())
        case .year: period = .year(containing: now())
        case .custom: period = .custom(from: customFrom, to: customTo)
        }
        load()
    }

    func load() {
        let analytics = container.analytics
        let previousPeriod = period.previous()
        guard let current = try? analytics.operations(from: period.start, to: period.end),
              let previous = try? analytics.operations(from: previousPeriod.start, to: previousPeriod.end) else { return }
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
            ? Self.compare(expense, previousExpense, previousPhrase: previousPhrase(previousPeriod))
            : "Сальдо периода: \(Money.signed(income - expense)) \(Money.symbol(for: CurrencySetting.code))"

        // Диаграмма строится по уже выбранным операциям, без отдельного запроса на каждый месяц.
        let months = period.chartMonths()
        let chartOps: [OperationValue]
        if let first = months.first, let last = months.last {
            chartOps = first.start >= period.start && last.end <= period.end
                ? current
                : (try? analytics.operations(from: first.start, to: last.end)) ?? []
        } else {
            chartOps = []
        }
        history = months.map { interval in
            let ops = chartOps.filter { interval.contains($0.date) }
            return MonthBar(month: interval.start,
                            income: MonthReportBuilder.sum(ops, .income),
                            expense: MonthReportBuilder.sum(ops, .expense))
        }
    }

    private func previousPhrase(_ previous: AnalyticsPeriod) -> String {
        switch scope {
        case .month: "в \(previous.start.formatted(.dateTime.month(.wide).locale(appLocale)).prepositional)"
        case .year: "в \(Calendar.current.component(.year, from: previous.start)) году"
        case .custom: "за предыдущие \(period.dayCount()) дн."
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
        compare(current, previous, previousPhrase: "в \(previousMonth.prepositional)")
    }

    /// То же для любого периода: «чем в 2025 году», «чем за предыдущие 30 дн.».
    static func compare(_ current: Decimal, _ previous: Decimal, previousPhrase: String) -> String {
        guard let change = FinanceMath.dynamics(current: current, previous: previous) else {
            return "В предыдущем периоде расходов не было"
        }
        let amount = Money.format(previous)
        if change == 0 { return "Столько же, сколько \(previousPhrase) (\(amount))" }
        let word = change > 0 ? "больше" : "меньше"
        return "На \(Percent.format(abs(change))) \(word), чем \(previousPhrase) (\(amount))"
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
