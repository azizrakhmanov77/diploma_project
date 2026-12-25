import Foundation
import Observation
import SwiftData

/// Экран «Бюджет» (макет Budget, ФТ-08–ФТ-10, ФТ-15).
@MainActor
@Observable
final class BudgetViewModel {
    struct Row: Identifiable, Equatable {
        let id: UUID
        let name: String
        let spent: Decimal
        let limit: Decimal
        let execution: Decimal?
        let status: LimitStatus
    }

    struct RuleItem: Identifiable, Equatable {
        var id: NeedGroup { group }
        let group: NeedGroup
        let value: Decimal?
        /// Укладывается ли доля в рекомендацию: для сбережений «от 20 %», для остальных «до».
        let isOK: Bool
    }

    private(set) var month: MonthInterval
    private(set) var report: MonthReport?
    private(set) var rows: [Row] = []
    private(set) var counts: [LimitStatus: Int] = [:]
    private(set) var forecast: Decimal?
    private(set) var rule: [RuleItem] = []
    private(set) var advice = ""

    private let container: AppContainer
    private let now: () -> Date

    init(container: AppContainer, now: @escaping () -> Date = { .now }) {
        self.container = container
        self.now = now
        month = MonthInterval(containing: now())
    }

    var hasLimits: Bool { (report?.totalLimit ?? 0) > 0 }
    var remaining: Decimal { (report?.totalLimit ?? 0) - (report?.expense ?? 0) }
    var isCurrentMonth: Bool { month.contains(now()) }

    func showPreviousMonth() { month = month.previous(); load() }
    func showNextMonth() {
        guard !isCurrentMonth else { return }
        month = MonthInterval(containing: month.end)
        load()
    }

    func load() {
        guard let report = try? container.analytics.report(for: month) else { return }
        self.report = report
        let categories = (try? container.modelContext.fetch(FetchDescriptor<Category>())) ?? []
        let names = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })

        rows = report.lines.compactMap { line in
            guard let limit = line.limit, let status = line.status else { return nil }
            return Row(id: line.categoryID, name: names[line.categoryID] ?? "Категория",
                       spent: line.spent, limit: limit, execution: line.execution, status: status)
        }
        // Сначала самые тяжелые статусы, внутри – по проценту исполнения.
        .sorted { ($0.status, $0.execution ?? 0) > ($1.status, $1.execution ?? 0) }
        counts = Dictionary(grouping: rows, by: \.status).mapValues(\.count)

        forecast = isCurrentMonth ? (try? container.analytics.forecast(for: month, today: now()))?.total : nil

        let groups = (try? container.analytics.needGroupTotals(for: month)) ?? [:]
        let split = RuleFiftyThirtyTwenty.split(
            income: report.income, needsExpense: groups[.needs] ?? 0,
            wantsExpense: groups[.wants] ?? 0, saldo: report.saldo, savingsExpense: groups[.savings] ?? 0
        )
        rule = [
            RuleItem(group: .needs, value: split.needs, isOK: (split.needs ?? 0) <= 50),
            RuleItem(group: .wants, value: split.wants, isOK: (split.wants ?? 0) <= 30),
            RuleItem(group: .savings, value: split.savings, isOK: (split.savings ?? 0) >= 20),
        ]
        advice = Self.advice(split)
    }

    /// Пояснение к правилу 50/30/20 простыми словами (как подсказка в макете).
    static func advice(_ split: RuleFiftyThirtyTwenty.Split) -> String {
        guard let needs = split.needs, let wants = split.wants, let savings = split.savings else {
            return "Добавьте доходы за месяц, чтобы сравнить расходы с правилом 50/30/20."
        }
        var parts: [String] = []
        parts.append(needs > 50 ? "Обязательные расходы выше рекомендованных 50 %" : "Обязательные расходы в пределах 50 %")
        parts.append(wants > 30 ? "траты на желания выше 30 %" : "траты на желания умеренные")
        let first = parts.joined(separator: ", ")
        let second = savings >= 20
            ? "Сбережения не ниже целевых 20 %."
            : "До целевых 20 % сбережений не хватает \(Percent.format(20 - savings))."
        return "\(first). \(second)"
    }
}

extension LimitStatus {
    /// Порядок в карточке-сводке макета: от худшего к лучшему.
    static let summaryOrder: [LimitStatus] = [.exceeded, .exhausted, .warning, .normal]
}
