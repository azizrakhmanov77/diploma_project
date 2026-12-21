import Foundation
import Testing
@testable import FinanceManager

/// Категория из табл. 2.7: расход за ноябрь, лимит, ожидаемый процент и статус.
struct LimitCase: Sendable, CustomStringConvertible {
    let name: String
    let spent: Decimal
    let limit: Decimal
    let execution: String
    let status: LimitStatus

    init(_ name: String, _ spent: Decimal, _ limit: Decimal, _ execution: String, _ status: LimitStatus) {
        self.name = name
        self.spent = spent
        self.limit = limit
        self.execution = execution
        self.status = status
    }

    var description: String { name }
}

let novemberCases: [LimitCase] = [
    LimitCase("Продукты", 2_400_000, 2_500_000, "96", .warning),
    LimitCase("Жилье", 1_800_000, 1_800_000, "100", .exhausted),
    LimitCase("Транспорт", 650_000, 800_000, "81.3", .warning),
    LimitCase("Связь", 150_000, 150_000, "100", .exhausted),
    LimitCase("Здоровье", 300_000, 400_000, "75", .normal),
    LimitCase("Образование", 500_000, 500_000, "100", .exhausted),
    LimitCase("Кафе", 1_100_000, 900_000, "122.2", .exceeded),
    LimitCase("Одежда", 700_000, 1_000_000, "70", .normal),
    LimitCase("Развлечения", 420_000, 500_000, "84", .warning),
    LimitCase("Прочее", 180_000, 300_000, "60", .normal),
]

struct LimitStatusTests {

    @Test(arguments: novemberCases)
    func statusAndExecution(_ item: LimitCase) {
        #expect(LimitStatus(spent: item.spent, limit: item.limit) == item.status, "\(item.name)")
        #expect(FinanceMath.limitExecution(spent: item.spent, limit: item.limit) == Decimal(string: item.execution), "\(item.name)")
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
        let limits = Dictionary(uniqueKeysWithValues: novemberCases.compactMap { item in ids[item.name].map { ($0, item.limit) } })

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
