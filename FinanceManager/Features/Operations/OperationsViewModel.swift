import Foundation
import Observation
import SwiftData

/// Фильтр-«чипсы» из макета Operations.
enum OperationFilter: String, CaseIterable, Identifiable {
    case all, expense, income, transfer
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "Все"
        case .expense: "Расходы"
        case .income: "Доходы"
        case .transfer: "Переводы"
        }
    }
    var kind: OperationKind? {
        switch self {
        case .all: nil
        case .expense: .expense
        case .income: .income
        case .transfer: .transfer
        }
    }
}

/// Группа операций за один день с итогом дня.
struct DayGroup: Identifiable, Equatable {
    var id: Date { day }
    let day: Date
    let total: Decimal
    let rows: [OperationRowModel]
}

/// Экран «Операции» (ФТ-05, ФТ-06): список по дням, поиск по комментарию и категории, фильтры.
@MainActor
@Observable
final class OperationsViewModel {
    var filter: OperationFilter = .all { didSet { rebuild() } }
    var accountID: UUID? { didSet { rebuild() } }
    var searchText = "" { didSet { rebuild() } }

    private(set) var days: [DayGroup] = []
    private(set) var accounts: [Account] = []
    private var source: [FinanceTransaction] = []
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
    }

    var accountTitle: String {
        accounts.first { $0.id == accountID }?.name ?? "Все счета"
    }

    func load() {
        let context = container.modelContext
        accounts = (try? context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        source = (try? context.fetch(FetchDescriptor<FinanceTransaction>(
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        ))) ?? []
        rebuild()
    }

    func transaction(id: UUID) -> FinanceTransaction? {
        source.first { $0.id == id }
    }

    func delete(id: UUID) {
        guard let op = transaction(id: id) else { return }
        try? container.transactions.delete(op)
    }

    private func rebuild() {
        let filtered = Self.apply(source, kind: filter.kind, accountID: accountID, search: searchText)
        days = Self.group(filtered)
    }

    /// Фильтрация вынесена в статическую функцию, чтобы ее можно было проверить тестом.
    static func apply(_ ops: [FinanceTransaction], kind: OperationKind?, accountID: UUID?, search: String) -> [FinanceTransaction] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return ops.filter { op in
            if let kind, op.kind != kind { return false }
            if let accountID, op.account?.id != accountID, op.targetAccount?.id != accountID { return false }
            if !query.isEmpty {
                let haystack = [op.note, op.category?.name].compactMap { $0?.lowercased() }
                if !haystack.contains(where: { $0.contains(query) }) { return false }
            }
            return true
        }
    }

    /// Итог дня: доходы со знаком «+», расходы со знаком «−», переводы не учитываются.
    static func group(_ ops: [FinanceTransaction], calendar: Calendar = .current) -> [DayGroup] {
        let byDay = Dictionary(grouping: ops) { calendar.startOfDay(for: $0.date) }
        return byDay.keys.sorted(by: >).map { day in
            let items = byDay[day] ?? []
            let total = items.reduce(Decimal(0)) { acc, op in
                switch op.kind {
                case .income: acc + op.amount
                case .expense: acc - op.amount
                case .transfer: acc
                }
            }
            return DayGroup(day: day, total: total, rows: items.map(OperationRowModel.init))
        }
    }
}
