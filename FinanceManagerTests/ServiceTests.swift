import Foundation
import SwiftData
import Testing
@testable import FinanceManager

/// Уведомитель для тестов: запоминает, о чем просили сообщить.
actor SpyNotifier: LimitNotifying {
    private(set) var sent: [(String, LimitStatus)] = []
    func notify(categoryName: String, status: LimitStatus, execution: Decimal?) async {
        sent.append((categoryName, status))
    }
}

@MainActor
struct ServiceTests {
    /// Контейнер держим в поле: без него контекст станет недействительным.
    let container: ModelContainer
    let context: ModelContext
    let card: Account
    let cash: Account
    let food: FinanceManager.Category
    let salary: FinanceManager.Category

    init() throws {
        container = try DataStore.makeContainer(inMemory: true)
        context = container.mainContext
        try DefaultDataSeeder.seedIfNeeded(context)
        card = Account(name: "Карта", kind: .card, initialBalance: 1_000_000)
        cash = Account(name: "Наличные", kind: .cash)
        context.insert(card)
        context.insert(cash)
        let categories = try context.fetch(FetchDescriptor<FinanceManager.Category>())
        food = try #require(categories.first(where: { $0.name == "Продукты" }))
        salary = try #require(categories.first(where: { $0.name == "Заработная плата" }))
        try context.save()
    }

    private func draft(_ amount: Decimal, _ kind: OperationKind, category: FinanceManager.Category? = nil,
                       target: Account? = nil, date: Date = .now) -> TransactionDraft {
        TransactionDraft(amount: amount, kind: kind, date: date, note: "", accountID: card.id,
                         categoryID: category?.id, targetAccountID: target?.id)
    }

    @Test func balanceCountsIncomeExpenseAndTransfers() throws {
        let service = TransactionService(context: context)
        try service.add(draft(500_000, .income, category: salary))
        try service.add(draft(120_000, .expense, category: food))
        try service.add(draft(200_000, .transfer, target: cash))

        #expect(service.balance(of: card) == 1_180_000)
        #expect(service.balance(of: cash) == 200_000)
    }

    @Test func validationRejectsBadDrafts() {
        let service = TransactionService(context: context)
        #expect(throws: TransactionValidationError.nonPositiveAmount) { try service.add(draft(0, .expense, category: food)) }
        #expect(throws: TransactionValidationError.missingCategory) { try service.add(draft(10, .expense)) }
        #expect(throws: TransactionValidationError.categoryKindMismatch) { try service.add(draft(10, .expense, category: salary)) }
        #expect(throws: TransactionValidationError.sameAccountTransfer) { try service.add(draft(10, .transfer, target: card)) }
    }

    @Test func limitNotificationFiresOncePerStatus() async throws {
        let spy = SpyNotifier()
        let budget = BudgetService(context: context, notifier: spy)
        let service = TransactionService(context: context)
        let month = MonthInterval(containing: .now)
        try budget.setLimit(100_000, for: food, month: month)

        let first = try service.add(draft(85_000, .expense, category: food))   // 85 % – предупреждение
        await budget.checkLimits(after: first)
        let second = try service.add(draft(5_000, .expense, category: food))   // 90 % – тот же статус
        await budget.checkLimits(after: second)
        let third = try service.add(draft(20_000, .expense, category: food))   // 110 % – превышение
        await budget.checkLimits(after: third)

        let sent = await spy.sent.map { $0.1 }
        #expect(sent == [.warning, .exceeded])
    }

    @Test func copyLimitsToNextMonth() throws {
        let budget = BudgetService(context: context, notifier: SpyNotifier())
        let november = MonthInterval(containing: Date(timeIntervalSince1970: 1_793_000_000))
        let december = MonthInterval(containing: november.end)
        try budget.setLimit(2_500_000, for: food, month: november)
        try budget.copyLimits(from: november, to: december)

        let analytics = AnalyticsService(context: context)
        #expect(try analytics.limits(for: december)[food.id] == 2_500_000)
    }
}
