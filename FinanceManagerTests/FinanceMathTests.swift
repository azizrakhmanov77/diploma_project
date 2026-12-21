import Foundation
import Testing
@testable import FinanceManager

/// Проверка формул (2.1)–(2.7) на контрольном примере из табл. 2.7 ВКР (ноябрь 2026, условные данные).
struct FinanceMathTests {

    @Test func saldoAndSavingsRate() {
        #expect(FinanceMath.saldo(income: 10_500_000, expense: 8_200_000) == 2_300_000)
        #expect(FinanceMath.savingsRate(income: 10_500_000, expense: 8_200_000) == Decimal(string: "21.9"))
    }

    @Test func dynamicsToPreviousMonth() {
        #expect(FinanceMath.dynamics(current: 8_200_000, previous: 8_100_000) == Decimal(string: "1.2"))
        #expect(FinanceMath.dynamics(current: 100, previous: 0) == nil)
    }

    @Test func totalLimitExecution() {
        #expect(FinanceMath.limitExecution(spent: 8_200_000, limit: 8_850_000) == Decimal(string: "92.7"))
    }

    @Test func forecastOnDay20() throws {
        let result = try #require(FinanceMath.forecast(spentSoFar: 6_120_000, daysPassed: 20, daysInMonth: 30))
        #expect(result.daily == 306_000)
        #expect(result.total == 9_180_000)
        #expect(FinanceMath.percent(result.total, of: 8_850_000) == Decimal(string: "103.7"))
    }

    @Test func forecastRejectsBadInput() {
        #expect(FinanceMath.forecast(spentSoFar: 100, daysPassed: 0, daysInMonth: 30) == nil)
        #expect(FinanceMath.forecast(spentSoFar: 100, daysPassed: 31, daysInMonth: 30) == nil)
    }

    @Test func balanceOfAccount() {
        let balance = FinanceMath.balance(initial: 1_000_000, inflows: [500_000, 250_000], outflows: [300_000])
        #expect(balance == 1_450_000)
    }

    @Test func percentWithZeroWholeIsUndefined() {
        #expect(FinanceMath.percent(10, of: 0) == nil)
    }

    @Test func decimalKeepsTiyins() {
        // 0,1 + 0,2 в Double дает 0,30000000000000004, в Decimal – ровно 0,3.
        let first = Decimal(1) / 10
        let second = Decimal(2) / 10
        #expect(first + second == Decimal(3) / 10)
    }

    @Test func fiftyThirtyTwentySplit() {
        let split = RuleFiftyThirtyTwenty.split(
            income: 10_500_000, needsExpense: 5_800_000, wantsExpense: 2_400_000, saldo: 2_300_000
        )
        #expect(split.needs == Decimal(string: "55.2"))
        #expect(split.wants == Decimal(string: "22.9"))
        #expect(split.savings == Decimal(string: "21.9"))
    }
}

struct FormattingTests {
    @Test func russianGroupingRegardlessOfRegion() {
        let text = Money.number(8_870_000)
        #expect(!text.contains(","))
        #expect(text.filter(\.isNumber) == "8870000")
        #expect(Percent.format(Decimal(string: "21.9")).hasPrefix("21,9"))
    }

    @Test func wholeRoundsForecast() {
        #expect(Money.whole(Decimal(string: "11300909.09")!) == 11_300_909)
        #expect(Money.whole(Decimal(string: "0.5")!) == 1)
    }

    @Test func capitalizeOnlyFirstLetter() {
        #expect("воскресенье, 20 декабря".capitalizedFirst == "Воскресенье, 20 декабря")
    }
}
