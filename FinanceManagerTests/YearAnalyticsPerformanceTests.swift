import SwiftData
import XCTest
@testable import FinanceManager

/// НФТ: пересчет годовой аналитики на 10 000 операций – не более 0,5 с.
/// Контрольный набор строится детерминированно: 10 000 операций за 2026 год по трем счетам,
/// 85 % расходов, 10 % доходов, 5 % переводов. Замер – 10 повторов полного пересчета экрана «Аналитика»
/// в режиме «Год»: выборка операций года и прошлого года из SwiftData, суммы по категориям, доли,
/// динамика и 12 столбцов диаграммы.
final class YearAnalyticsPerformanceTests: XCTestCase {

    static let operationCount = 10_000

    @MainActor
    func testYearAnalyticsTenThousandOperations() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 20)))
        let yearStart = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)))

        let container = try DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try DefaultDataSeeder.seedIfNeeded(context)
        let app = AppContainer(modelContainer: container, notifier: SilentNotifier(), lock: LockService(store: InMemorySecretStore()))

        let accounts = [Account(name: "Карта", kind: .card), Account(name: "Наличные", kind: .cash),
                        Account(name: "Накопления", kind: .savings)]
        accounts.forEach { context.insert($0) }
        let categories = try context.fetch(FetchDescriptor<FinanceManager.Category>())
        let expenseCategories = categories.filter { $0.kind == .expense }.sorted { $0.sortOrder < $1.sortOrder }
        let incomeCategories = categories.filter { $0.kind == .income }.sorted { $0.sortOrder < $1.sortOrder }

        var expectedExpense: Decimal = 0
        let secondsInYear = 365.0 * 24 * 3600
        for index in 0..<Self.operationCount {
            let date = yearStart.addingTimeInterval(secondsInYear * Double(index) / Double(Self.operationCount))
            let account = accounts[index % accounts.count]
            let op: FinanceTransaction
            switch index % 20 {
            case 0, 1:      // 10 % доходов
                op = FinanceTransaction(amount: Decimal(1_000_000 + (index % 7) * 50_000), kind: .income, date: date,
                                        account: account, category: incomeCategories[index % incomeCategories.count])
            case 2:         // 5 % переводов
                op = FinanceTransaction(amount: 100_000, kind: .transfer, date: date, account: account,
                                        targetAccount: accounts[(index + 1) % accounts.count])
            default:        // 85 % расходов
                let amount = Decimal(5_000 + (index % 97) * 1_000)
                expectedExpense += amount
                op = FinanceTransaction(amount: amount, kind: .expense, date: date, account: account,
                                        category: expenseCategories[index % expenseCategories.count])
            }
            context.insert(op)
        }
        try context.save()
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<FinanceTransaction>()), Self.operationCount)

        let viewModel = AnalyticsViewModel(container: app, now: { now })
        viewModel.scope = .year

        // Проверка корректности до замера: сумма расходов года совпадает с контрольной.
        XCTAssertEqual(viewModel.total, expectedExpense)
        XCTAssertEqual(viewModel.history.count, 12)
        XCTAssertEqual(viewModel.history.reduce(0) { $0 + $1.expense }, expectedExpense)

        let options = XCTMeasureOptions()
        options.iterationCount = 10
        measure(metrics: [XCTClockMetric()], options: options) {
            MainActor.assumeIsolated { viewModel.load() }
        }
    }
}

/// Уведомитель, который ничего не отправляет: в замере не нужны системные уведомления.
struct SilentNotifier: LimitNotifying {
    func notify(categoryName: String, status: LimitStatus, execution: Decimal?) async {}
}
