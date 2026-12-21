import Foundation
import Observation
import SwiftData

/// Главный экран (рис. 2.3, а): итоги месяца, остатки счетов, прогноз, лимиты под угрозой.
@MainActor
@Observable
final class HomeViewModel {
    struct AccountRow: Identifiable, Equatable {
        let id: UUID
        let name: String
        let icon: String
        let balance: Decimal
    }

    private(set) var month: MonthInterval
    private(set) var report: MonthReport?
    private(set) var forecastTotal: Decimal?
    private(set) var accounts: [AccountRow] = []
    private(set) var riskyLines: [CategoryLine] = []
    private(set) var categoryNames: [UUID: String] = [:]
    private(set) var errorText: String?

    private let container: AppContainer
    private let now: () -> Date

    init(container: AppContainer, now: @escaping () -> Date = { .now }) {
        self.container = container
        self.now = now
        self.month = MonthInterval(containing: now())
    }

    var totalBalance: Decimal { accounts.map(\.balance).reduce(0, +) }

    /// Прогноз выше суммы лимитов – повод показать предупреждение.
    var forecastExceedsLimits: Bool {
        guard let forecastTotal, let limit = report?.totalLimit, limit > 0 else { return false }
        return forecastTotal > limit
    }

    func load() {
        do {
            let report = try container.analytics.report(for: month)
            self.report = report
            forecastTotal = try container.analytics.forecast(for: month, today: now())?.total
            riskyLines = report.lines.filter { ($0.status ?? .normal) >= .warning }
            let categories = try container.modelContext.fetch(FetchDescriptor<Category>())
            categoryNames = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })
            let all = try container.modelContext.fetch(FetchDescriptor<Account>(
                predicate: #Predicate { !$0.isArchived }, sortBy: [SortDescriptor(\.createdAt)]
            ))
            accounts = all.map {
                AccountRow(id: $0.id, name: $0.name, icon: icon(for: $0.kind), balance: container.transactions.balance(of: $0))
            }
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
        let next = MonthInterval(containing: month.end)
        guard next.start <= now() else { return }
        month = next
        load()
    }

    private func icon(for kind: AccountKind) -> String {
        switch kind {
        case .card: "creditcard.fill"
        case .cash: "banknote.fill"
        case .savings: "building.columns.fill"
        }
    }
}
