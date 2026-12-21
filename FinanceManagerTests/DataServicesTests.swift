import Foundation
import SwiftData
import Testing
@testable import FinanceManager

@MainActor
struct DataServicesTests {
    let container: ModelContainer
    let context: ModelContext
    let app: AppContainer
    let card: Account
    let food: FinanceManager.Category

    init() throws {
        container = try DataStore.makeContainer(inMemory: true)
        context = container.mainContext
        try DefaultDataSeeder.seedIfNeeded(context)
        app = AppContainer(modelContainer: container, notifier: SpyNotifier(), lock: LockService(store: InMemorySecretStore()))
        card = Account(name: "Карта; основная", kind: .card, initialBalance: 1_000)
        context.insert(card)
        food = try #require(try context.fetch(FetchDescriptor<FinanceManager.Category>()).first(where: { $0.name == "Продукты" }))
        try context.save()
    }

    @Test func csvEscapesSeparatorsAndUsesComma() async throws {
        try app.transactions.add(TransactionDraft(amount: Decimal(string: "1000.5")!, kind: .expense, date: .now,
                                                  note: "сказал \"привет\"", accountID: card.id, categoryID: food.id, targetAccountID: nil))
        await app.pendingLimitCheck?.value
        let csv = try app.export.csv()
        let row = try #require(csv.components(separatedBy: "\r\n").last)
        #expect(row.contains(";1000,5;"))
        #expect(row.contains("\"Карта; основная\""))
        #expect(row.contains("\"сказал \"\"привет\"\"\""))
    }

    @Test func backupRoundTrip() async throws {
        try app.transactions.add(TransactionDraft(amount: 250, kind: .expense, date: .now, note: "",
                                                  accountID: card.id, categoryID: food.id, targetAccountID: nil))
        try app.budget.setLimit(1_000, for: food, month: MonthInterval(containing: .now))
        await app.pendingLimitCheck?.value
        let data = try ExportService.encoder().encode(app.export.makeBackup())

        try app.export.restore(from: data)

        let accounts = try context.fetch(FetchDescriptor<Account>())
        #expect(accounts.count == 1)
        #expect(app.transactions.balance(of: try #require(accounts.first)) == 750)
        #expect(try context.fetchCount(FetchDescriptor<FinanceManager.Category>()) == 14)
        #expect(try app.analytics.limits(for: MonthInterval(containing: .now)).values.first == 1_000)
    }

    @Test func monthlyTemplateCatchesUpMissedMonths() async throws {
        let calendar = Calendar(identifier: .gregorian)
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 5)))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 20)))
        let draft = TransactionDraft(amount: 99_000, kind: .expense, date: start, note: "Подписка",
                                     accountID: card.id, categoryID: food.id, targetAccountID: nil)
        try app.templates.save(title: "Подписка", draft: draft, recurrence: .monthly)

        // следующие даты: 5 октября и 5 ноября; 5 декабря еще не наступило
        #expect(app.templates.processDue(now: now) == 2)
        #expect(app.templates.processDue(now: now) == 0)
        await app.pendingLimitCheck?.value
    }

    @Test func transferBetweenCurrenciesIsRejected() throws {
        let usd = Account(name: "USD", kind: .card, currencyCode: "USD")
        context.insert(usd)
        try context.save()
        #expect(throws: TransactionValidationError.currencyMismatch) {
            try app.transactions.add(TransactionDraft(amount: 10, kind: .transfer, date: .now, note: "",
                                                      accountID: card.id, categoryID: nil, targetAccountID: usd.id))
        }
    }
}

@MainActor
struct DemoDataTests {
    @Test func demoMonthMatchesTable27() throws {
        let container = try DataStore.makeContainer(inMemory: true)
        let app = AppContainer(modelContainer: container, notifier: SpyNotifier(),
                               lock: LockService(store: InMemorySecretStore()))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 18)))
        try DemoDataSeeder.seed(container: app, now: now, calendar: calendar)

        let report = try app.analytics.report(for: MonthInterval(containing: now, calendar: calendar))
        #expect(report.income == 10_500_000)
        #expect(report.expense == 8_200_000)
        #expect(report.totalLimit == 8_850_000)
        #expect(report.savingsRate == Decimal(string: "21.9"))
    }
}
