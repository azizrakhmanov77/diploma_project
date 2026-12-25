import Foundation
import Testing
@testable import FinanceManager

@MainActor
struct AnalyticsViewModelTests {

    @Test func sumsByCategoryOnlyForSelectedKind() {
        let food = UUID(), salary = UUID()
        let now = Date.now
        let ops = [
            OperationValue(amount: 100, kind: .expense, date: now, categoryID: food),
            OperationValue(amount: 50, kind: .expense, date: now, categoryID: food),
            OperationValue(amount: 1_000, kind: .income, date: now, categoryID: salary),
            OperationValue(amount: 30, kind: .transfer, date: now, categoryID: nil),
        ]
        #expect(AnalyticsViewModel.byCategory(ops, kind: .expense) == [food: 150])
        #expect(AnalyticsViewModel.byCategory(ops, kind: .income) == [salary: 1_000])
    }

    @Test func compareTextDirection() {
        #expect(AnalyticsViewModel.compare(8_200_000, 8_100_000, previousMonth: "октябрь").contains("больше, чем в октябре"))
        #expect(AnalyticsViewModel.compare(7_000_000, 8_100_000, previousMonth: "май").contains("меньше, чем в мае"))
        #expect(AnalyticsViewModel.compare(100, 0, previousMonth: "март") == "В предыдущем периоде расходов не было")
    }
}
