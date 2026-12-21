import Foundation
import SwiftData
import Testing
@testable import FinanceManager

@MainActor
struct OperationsViewModelTests {
    let container: ModelContainer
    let card: Account
    let cash: Account
    let food: Category
    let salary: Category

    init() throws {
        container = try DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        try DefaultDataSeeder.seedIfNeeded(context)
        card = Account(name: "Карта", kind: .card)
        cash = Account(name: "Наличные", kind: .cash)
        context.insert(card)
        context.insert(cash)
        let categories = try context.fetch(FetchDescriptor<Category>())
        food = try #require(categories.first(where: { $0.name == "Продукты" }))
        salary = try #require(categories.first(where: { $0.name == "Заработная плата" }))
    }

    private func make() -> [FinanceTransaction] {
        let day1 = Date(timeIntervalSince1970: 1_793_000_000)
        let day2 = day1.addingTimeInterval(-86_400)
        let ops = [
            FinanceTransaction(amount: 185_000, kind: .expense, date: day1, note: "Корзинка", account: card, category: food),
            FinanceTransaction(amount: 1_500_000, kind: .income, date: day1, account: card, category: salary),
            FinanceTransaction(amount: 95_000, kind: .expense, date: day2, note: "рынок", account: cash, category: food),
            FinanceTransaction(amount: 300_000, kind: .transfer, date: day2, account: card, targetAccount: cash),
        ]
        for op in ops { container.mainContext.insert(op) }
        return ops
    }

    @Test func filterByKindAccountAndSearch() {
        let ops = make()
        #expect(OperationsViewModel.apply(ops, kind: .expense, accountID: nil, search: "").count == 2)
        #expect(OperationsViewModel.apply(ops, kind: nil, accountID: cash.id, search: "").count == 2)
        #expect(OperationsViewModel.apply(ops, kind: nil, accountID: nil, search: "РЫНОК").count == 1)
        #expect(OperationsViewModel.apply(ops, kind: nil, accountID: nil, search: "продукт").count == 2)
    }

    @Test func dayTotalsIgnoreTransfers() {
        let groups = OperationsViewModel.group(make())
        #expect(groups.count == 2)
        #expect(groups[0].total == 1_315_000)
        #expect(groups[1].total == -95_000)
    }
}
