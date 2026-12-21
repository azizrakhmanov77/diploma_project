import Foundation
import Observation
import SwiftData

/// Форма добавления и редактирования операции (ФТ-01, ФТ-04).
@MainActor
@Observable
final class AddOperationViewModel {
    var kind: OperationKind = .expense { didSet { if kind != oldValue { categoryID = nil } } }
    var amountText = ""
    var date = Date.now
    var note = ""
    var accountID: UUID?
    var categoryID: UUID?
    var targetAccountID: UUID?

    private(set) var accounts: [Account] = []
    private(set) var categories: [Category] = []
    private(set) var errorText: String?

    private let container: AppContainer
    private let editing: FinanceTransaction?

    init(container: AppContainer, editing: FinanceTransaction? = nil) {
        self.container = container
        self.editing = editing
        if let editing {
            kind = editing.kind
            amountText = editing.amount.formatted(.number.grouping(.never))
            date = editing.date
            note = editing.note ?? ""
            accountID = editing.account?.id
            categoryID = editing.category?.id
            targetAccountID = editing.targetAccount?.id
        }
    }

    var isEditing: Bool { editing != nil }

    var visibleCategories: [Category] {
        let wanted: CategoryKind = kind == .income ? .income : .expense
        return categories.filter { $0.kind == wanted && !$0.isHidden }
    }

    var canSave: Bool {
        guard let amount = Money.parse(amountText), amount > 0, accountID != nil else { return false }
        return kind == .transfer ? targetAccountID != nil : categoryID != nil
    }

    func load() {
        let context = container.modelContext
        accounts = (try? context.fetch(FetchDescriptor<Account>(
            predicate: #Predicate { !$0.isArchived }, sortBy: [SortDescriptor(\.createdAt)]
        ))) ?? []
        categories = (try? context.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        if accountID == nil { accountID = accounts.first?.id }
    }

    /// Возвращает true, если операция сохранена и форму можно закрыть.
    func save() -> Bool {
        guard let amount = Money.parse(amountText), let accountID else {
            errorText = TransactionValidationError.nonPositiveAmount.errorDescription
            return false
        }
        let draft = TransactionDraft(
            amount: amount, kind: kind, date: date, note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            accountID: accountID, categoryID: categoryID, targetAccountID: targetAccountID
        )
        do {
            if let editing {
                try container.transactions.update(editing, with: draft)
            } else {
                try container.transactions.add(draft)
            }
            errorText = nil
            return true
        } catch {
            errorText = error.localizedDescription
            return false
        }
    }
}
