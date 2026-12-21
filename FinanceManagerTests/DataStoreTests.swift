import Foundation
import SwiftData
import Testing
@testable import FinanceManager

@MainActor
struct DataStoreTests {

    @Test func seedCreatesClassifierOnce() throws {
        let container = try DataStore.makeContainer(inMemory: true)
        let context = container.mainContext

        try DefaultDataSeeder.seedIfNeeded(context)
        try DefaultDataSeeder.seedIfNeeded(context)

        let all = try context.fetch(FetchDescriptor<FinanceManager.Category>())
        #expect(all.count == 14)
        #expect(all.filter { $0.kind == .income }.count == 3)
        #expect(all.filter { $0.isFallback }.count == 1)
    }

    @Test func transferIsStoredWithTargetAccount() throws {
        let container = try DataStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let card = Account(name: "Карта", kind: .card, initialBalance: 1_000_000)
        let cash = Account(name: "Наличные", kind: .cash)
        context.insert(card)
        context.insert(cash)
        context.insert(FinanceTransaction(amount: 200_000, kind: .transfer, account: card, targetAccount: cash))
        try context.save()

        #expect(card.transactions.count == 1)
        #expect(cash.incomingTransfers.count == 1)
    }
}
