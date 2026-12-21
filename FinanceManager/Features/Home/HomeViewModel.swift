import Foundation
import Observation
import SwiftData

/// Главный экран (макет Main, рис. 2.3, а): остатки, итоги месяца, бюджет, последние операции.
@MainActor
@Observable
final class HomeViewModel {
    struct AccountRow: Identifiable, Equatable {
        let id: UUID
        let name: String
        let balance: Decimal
        let currency: String
    }

    private(set) var month: MonthInterval
    private(set) var report: MonthReport?
    private(set) var forecastTotal: Decimal?
    private(set) var accounts: [AccountRow] = []
    private(set) var recent: [OperationRowModel] = []
    /// Текст плашки под бюджетом: самая сильная проблема с лимитами.
    private(set) var budgetAlert: String?
    private(set) var errorText: String?

    private let container: AppContainer
    private let now: () -> Date

    init(container: AppContainer, now: @escaping () -> Date = { .now }) {
        self.container = container
        self.now = now
        self.month = MonthInterval(containing: now())
    }

    /// Итог считается только по счетам в основной валюте: суммировать разные валюты без курса нельзя.
    var totalBalance: Decimal { accounts.filter { $0.currency == CurrencySetting.code }.map(\.balance).reduce(0, +) }
    var hasAccounts: Bool { !accounts.isEmpty }
    var isCurrentMonth: Bool { month.contains(now()) }

    /// Доля потраченного от суммы лимитов для полосы «Бюджет месяца» (0…1).
    var budgetProgress: Double {
        guard let report, report.totalLimit > 0 else { return 0 }
        let ratio = NSDecimalNumber(decimal: report.expense / report.totalLimit).doubleValue
        return min(max(ratio, 0), 1)
    }

    func load() {
        do {
            let report = try container.analytics.report(for: month)
            self.report = report
            forecastTotal = isCurrentMonth ? try container.analytics.forecast(for: month, today: now())?.total : nil
            budgetAlert = makeAlert(report)

            let context = container.modelContext
            let all = try context.fetch(FetchDescriptor<Account>(
                predicate: #Predicate { !$0.isArchived }, sortBy: [SortDescriptor(\.createdAt)]
            ))
            accounts = all.map {
                AccountRow(id: $0.id, name: $0.name, balance: container.transactions.balance(of: $0), currency: $0.currencyCode)
            }

            let start = month.start, end = month.end
            var recentDescriptor = FetchDescriptor<FinanceTransaction>(
                predicate: #Predicate { $0.date >= start && $0.date < end },
                sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
            )
            recentDescriptor.fetchLimit = 4
            recent = try context.fetch(recentDescriptor).map(OperationRowModel.init)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    func showPreviousMonth() {
        month = month.previous()
        load()
    }

    func showNextMonth() {
        guard !isCurrentMonth else { return }
        month = MonthInterval(containing: month.end)
        load()
    }

    /// Сначала превышения (с суммой перерасхода), затем исчерпанные лимиты, затем прогноз выше лимитов.
    private func makeAlert(_ report: MonthReport) -> String? {
        let names = categoryNames()
        let exceeded = report.lines
            .filter { $0.status == .exceeded }
            .max { ($0.spent - ($0.limit ?? 0)) < ($1.spent - ($1.limit ?? 0)) }
        if let line = exceeded, let limit = line.limit {
            return "\(names[line.categoryID] ?? "Категория"): лимит превышен на \(Money.format(line.spent - limit))"
        }
        if let line = report.lines.first(where: { $0.status == .exhausted }) {
            return "\(names[line.categoryID] ?? "Категория"): лимит исчерпан"
        }
        if let forecastTotal, report.totalLimit > 0, forecastTotal > report.totalLimit {
            return "По прогнозу расходы месяца превысят лимиты: \(Money.format(Money.whole(forecastTotal)))"
        }
        return nil
    }

    private func categoryNames() -> [UUID: String] {
        let categories = (try? container.modelContext.fetch(FetchDescriptor<Category>())) ?? []
        return Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })
    }
}
