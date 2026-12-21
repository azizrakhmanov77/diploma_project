import Foundation
import Testing
@testable import FinanceManager

@MainActor
struct BudgetViewModelTests {

    @Test func adviceForNovemberExample() {
        // табл. 2.7: 55,2 / 22,9 / 21,9
        let split = RuleFiftyThirtyTwenty.Split(needs: Decimal(string: "55.2"), wants: Decimal(string: "22.9"),
                                                savings: Decimal(string: "21.9"))
        let text = BudgetViewModel.advice(split)
        #expect(text.contains("выше рекомендованных 50 %"))
        #expect(text.contains("умеренные"))
        #expect(text.contains("не ниже целевых 20 %"))
    }

    @Test func adviceWithoutIncome() {
        let text = BudgetViewModel.advice(.init(needs: nil, wants: nil, savings: nil))
        #expect(text.hasPrefix("Добавьте доходы"))
    }

    @Test func savingsBelowTarget() {
        let text = BudgetViewModel.advice(.init(needs: 45, wants: 40, savings: 15))
        #expect(text.contains("траты на желания выше 30 %"))
        #expect(text.contains("не хватает"))
    }
}
