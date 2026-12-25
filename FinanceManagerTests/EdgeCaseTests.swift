import Foundation
import SwiftData
import Testing
@testable import FinanceManager

/// Граничные случаи расчетов, которых нет в контрольном примере: пустые данные, нули, дефицит,
/// первый день месяца, отрицательная сумма, переводы в обе стороны.
@MainActor
struct EdgeCaseTests {

    @Test func emptyMonthGivesZerosAndNoPercents() {
        let report = MonthReportBuilder.build(current: [], previous: [], limits: [:])
        #expect(report.income == 0)
        #expect(report.expense == 0)
        #expect(report.saldo == 0)
        #expect(report.savingsRate == nil)
        #expect(report.dynamics == nil)
        #expect(report.lines.isEmpty)
    }

    @Test func zeroTotalsLeavePercentsUndefined() {
        #expect(FinanceMath.share(categoryExpense: 0, totalExpense: 0) == nil)
        #expect(FinanceMath.savingsRate(income: 0, expense: 150_000) == nil)
        #expect(FinanceMath.limitExecution(spent: 100, limit: 0) == nil)
        #expect(FinanceMath.dynamics(current: 0, previous: 0) == nil)
    }

    @Test func deficitGivesNegativeSaldoAndRate() {
        #expect(FinanceMath.saldo(income: 1_000_000, expense: 1_250_000) == -250_000)
        #expect(FinanceMath.savingsRate(income: 1_000_000, expense: 1_250_000) == -25)
    }

    @Test func firstDayOfMonth() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Tashkent"))
        let first = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 0, minute: 0)))
        let month = MonthInterval(containing: first, calendar: calendar)
        #expect(month.start == first)
        #expect(month.daysPassed(until: first, calendar: calendar) == 1)
        let forecast = try #require(FinanceMath.forecast(spentSoFar: 100_000, daysPassed: 1, daysInMonth: 31))
        #expect(forecast.total == 3_100_000)
        // Последняя секунда ноября – уже не декабрь.
        #expect(!month.contains(first.addingTimeInterval(-1)))
    }

    @Test func negativeAmountIsRejected() {
        let draft = TransactionDraft(amount: -5_000, kind: .expense, date: .now, note: "", accountID: UUID(),
                                     categoryID: nil, targetAccountID: nil)
        #expect(throws: TransactionValidationError.nonPositiveAmount) { try draft.validate(category: nil) }
    }

    /// Числовой пример к формуле остатка: доход, расход, исходящий и входящий переводы.
    @Test func balanceFormulaExample() {
        let balance = FinanceMath.balance(initial: 1_000_000, inflows: [500_000, 50_000], outflows: [120_000, 200_000])
        #expect(balance == 1_230_000)
    }

    @Test func transfersInBothDirections() throws {
        let container = try DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let card = Account(name: "Карта", kind: .card, initialBalance: 1_000_000)
        let cash = Account(name: "Наличные", kind: .cash, initialBalance: 100_000)
        context.insert(card)
        context.insert(cash)
        try context.save()
        let service = TransactionService(context: context)
        func transfer(_ amount: Decimal, from: Account, to: Account) throws {
            try service.add(TransactionDraft(amount: amount, kind: .transfer, date: .now, note: "",
                                             accountID: from.id, categoryID: nil, targetAccountID: to.id))
        }
        try transfer(300_000, from: card, to: cash)
        try transfer(50_000, from: cash, to: card)
        #expect(service.balance(of: card) == 750_000)
        #expect(service.balance(of: cash) == 350_000)
        // Переводы не меняют общую сумму на счетах и не попадают в доходы и расходы.
        #expect(service.balance(of: card) + service.balance(of: cash) == 1_100_000)
        let report = try AnalyticsService(context: context).report(for: MonthInterval(containing: .now))
        #expect(report.income == 0 && report.expense == 0)
    }
}

/// Периоды аналитики (ФТ-07) и месяцы на диаграмме (ФТ-08).
struct AnalyticsPeriodTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tashkent") ?? .current
        return calendar
    }
    func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    @Test func yearBoundsAndPrevious() {
        let year = AnalyticsPeriod.year(containing: date(2026, 7, 15), calendar: calendar)
        #expect(year.start == calendar.startOfDay(for: date(2026, 1, 1)))
        #expect(year.end == calendar.startOfDay(for: date(2027, 1, 1)))
        #expect(year.previous(calendar: calendar).start == calendar.startOfDay(for: date(2025, 1, 1)))
        #expect(year.chartMonths(calendar: calendar).count == 12)
    }

    @Test func customPeriodIncludesLastDayAndComparesSameLength() {
        let period = AnalyticsPeriod.custom(from: date(2026, 12, 10), to: date(2026, 12, 1), calendar: calendar)
        #expect(period.start == calendar.startOfDay(for: date(2026, 12, 1)))
        #expect(period.end == calendar.startOfDay(for: date(2026, 12, 11)))
        #expect(period.dayCount(calendar: calendar) == 10)
        let previous = period.previous(calendar: calendar)
        #expect(previous.end == period.start)
        #expect(previous.dayCount(calendar: calendar) == 10)
    }

    @Test func monthChartShowsSixMonths() {
        let months = AnalyticsPeriod.month(containing: date(2026, 12, 20), calendar: calendar).chartMonths(calendar: calendar)
        #expect(months.count == 6)
        #expect(months.first?.start == calendar.startOfDay(for: date(2026, 7, 1)))
    }
}

/// Показатели прикладного эффекта, которые проверяются автоматически:
/// полнота объединения операций разных счетов и момент предупреждения о лимите.
@MainActor
struct EffectTests {
    @Test func reportJoinsAllAccounts() async throws {
        let container = try DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try DefaultDataSeeder.seedIfNeeded(context)
        let app = AppContainer(modelContainer: container, notifier: SpyNotifier(), lock: LockService(store: InMemorySecretStore()))
        let accounts = [Account(name: "Карта", kind: .card), Account(name: "Наличные", kind: .cash),
                        Account(name: "Накопления", kind: .savings)]
        accounts.forEach { context.insert($0) }
        let categories = try context.fetch(FetchDescriptor<FinanceManager.Category>())
        let food = try #require(categories.first { $0.name == "Продукты" })
        let salary = try #require(categories.first { $0.name == "Заработная плата" })
        try context.save()
        var expected: Decimal = 0
        for (index, account) in accounts.enumerated() {
            let amount = Decimal(10_000 * (index + 1))
            expected += amount
            try app.transactions.add(TransactionDraft(amount: amount, kind: .expense, date: .now, note: "",
                                                      accountID: account.id, categoryID: food.id, targetAccountID: nil))
            try app.transactions.add(TransactionDraft(amount: 100_000, kind: .income, date: .now, note: "",
                                                      accountID: account.id, categoryID: salary.id, targetAccountID: nil))
            await app.pendingLimitCheck?.value
        }
        let report = try app.analytics.report(for: MonthInterval(containing: .now))
        #expect(report.expense == expected)
        #expect(report.income == 300_000)
    }

    /// Предупреждение приходит сразу после записи операции, которая перевела лимит в статус «внимание».
    @Test func warningComesWithTheOperation() async throws {
        let container = try DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try DefaultDataSeeder.seedIfNeeded(context)
        let spy = SpyNotifier()
        let app = AppContainer(modelContainer: container, notifier: spy, lock: LockService(store: InMemorySecretStore()))
        let card = Account(name: "Карта", kind: .card)
        context.insert(card)
        let food = try #require(try context.fetch(FetchDescriptor<FinanceManager.Category>()).first { $0.name == "Продукты" })
        try context.save()
        try app.budget.setLimit(1_000_000, for: food, month: MonthInterval(containing: .now))
        func spend(_ amount: Decimal) async throws {
            try app.transactions.add(TransactionDraft(amount: amount, kind: .expense, date: .now, note: "",
                                                      accountID: card.id, categoryID: food.id, targetAccountID: nil))
            await app.pendingLimitCheck?.value
        }
        try await spend(700_000)
        #expect(await spy.sent.isEmpty)
        try await spend(150_000)          // 85 % – «внимание»
        #expect(await spy.sent.map(\.1) == [.warning])
        try await spend(10_000)           // 86 % – статус тот же, повторного уведомления нет
        #expect(await spy.sent.count == 1)
    }
}

/// Сбережения в правиле 50/30/20: сальдо плюс выплаты основного долга и взносы на вклады.
struct SavingsGroupTests {
    @Test func savingsGroupAddsDebtPrincipalToSaldo() {
        // Доход 10 млн, потребности 5 млн, желания 3 млн, основной долг 1 млн → сальдо 1 млн.
        let split = RuleFiftyThirtyTwenty.split(income: 10_000_000, needsExpense: 5_000_000, wantsExpense: 3_000_000,
                                                saldo: 1_000_000, savingsExpense: 1_000_000)
        #expect(split.needs == 50)
        #expect(split.wants == 30)
        #expect(split.savings == 20)
    }
}
