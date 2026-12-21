import Foundation
import Testing
@testable import FinanceManager

/// Категории из табл. 2.7: (расход за ноябрь, лимит, ожидаемый процент, ожидаемый статус).
let novemberCases: [(name: String, spent: Decimal, limit: Decimal, execution: String, status: LimitStatus)] = [
    ("Продукты", 2_400_000, 2_500_000, "96", .warning),
    ("Жилье", 1_800_000, 1_800_000, "100", .exhausted),
    ("Транспорт", 650_000, 800_000, "81.3", .warning),
    ("Связь", 150_000, 150_000, "100", .exhausted),
    ("Здоровье", 300_000, 400_000, "75", .normal),
    ("Образование", 500_000, 500_000, "100", .exhausted),
    ("Кафе", 1_100_000, 900_000, "122.2", .exceeded),
    ("Одежда", 700_000, 1_000_000, "70", .normal),
    ("Развлечения", 420_000, 500_000, "84", .warning),
    ("Прочее", 180_000, 300_000, "60", .normal),
]

struct LimitStatusTests {

    @Test(arguments: novemberCases)
    func statusAndExecution(_ c: (name: String, spent: Decimal, limit: Decimal, execution: String, status: LimitStatus)) {
        #expect(LimitStatus(spent: c.spent, limit: c.limit) == c.status, "\(c.name)")
        #expect(FinanceMath.limitExecution(spent: c.spent, limit: c.limit) == Decimal(string: c.execution), "\(c.name)")
    }

    @Test func boundaries() {
        #expect(LimitStatus(spent: 79_999, limit: 100_000) == .normal)
        #expect(LimitStatus(spent: 80_000, limit: 100_000) == .warning)
        // 99,96 % округлилось бы до 100,0, но лимит еще не исчерпан
        #expect(LimitStatus(spent: 99_960, limit: 100_000) == .warning)
        #expect(LimitStatus(spent: 100_000, limit: 100_000) == .exhausted)
        #expect(LimitStatus(spent: 100_001, limit: 100_000) == .exceeded)
    }

    @Test func zeroLimit() {
        #expect(LimitStatus(spent: 0, limit: 0) == .normal)
        #expect(LimitStatus(spent: 1, limit: 0) == .exceeded)
    }

    @Test func notifyOnlyWhenStatusGetsWorse() {
        #expect(LimitStatus.warning.shouldNotify(previous: nil))
        #expect(LimitStatus.warning.shouldNotify(previous: .normal))
        #expect(!LimitStatus.warning.shouldNotify(previous: .warning))
        #expect(LimitStatus.exceeded.shouldNotify(previous: .warning))
        #expect(!LimitStatus.warning.shouldNotify(previous: .exceeded))
        #expect(!LimitStatus.normal.shouldNotify(previous: nil))
    }
}

struct MonthReportTests {

    @Test func novemberReportMatchesTable27() throws {
        let ids = Dictionary(uniqueKeysWithValues: novemberCases.map { ($0.name, UUID()) })
        let date = Date(timeIntervalSince1970: 1_793_000_000)
        let current = novemberCases.map {
            OperationValue(amount: $0.spent, kind: .expense, date: date, categoryID: ids[$0.name])
        } + [OperationValue(amount: 10_500_000, kind: .income, date: date, categoryID: nil),
             // перевод между своими счетами не должен попасть в расходы
             OperationValue(amount: 1_000_000, kind: .transfer, date: date, categoryID: nil)]
        let previous = [OperationValue(amount: 8_100_000, kind: .expense, date: date, categoryID: nil)]
        let limits = Dictionary(uniqueKeysWithValues: novemberCases.compactMap { c in ids[c.name].map { ($0, c.limit) } })

        let report = MonthReportBuilder.build(current: current, previous: previous, limits: limits)

        #expect(report.income == 10_500_000)
        #expect(report.expense == 8_200_000)
        #expect(report.saldo == 2_300_000)
        #expect(report.savingsRate == Decimal(string: "21.9"))
        #expect(report.dynamics == Decimal(string: "1.2"))
        #expect(report.totalLimit == 8_850_000)
        #expect(report.totalExecution == Decimal(string: "92.7"))
        #expect(report.lines.count == 10)
        #expect(report.lines.first?.categoryID == ids["Продукты"])

        let cafe = try #require(report.lines.first(where: { $0.categoryID == ids["Кафе"] }))
        #expect(cafe.status == .exceeded)
        #expect(cafe.share == Decimal(string: "13.4"))
    }
}
