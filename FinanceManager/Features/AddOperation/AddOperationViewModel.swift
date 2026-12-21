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

    var saveAsTemplate = false
    var templateTitle = ""
    var recurrence: RecurrenceRule = .none

    private(set) var templates: [Template] = []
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

    /// Подсказка из макета: каким станет исполнение лимита после сохранения расхода.
    var limitPreview: (text: String, status: LimitStatus)? {
        guard kind == .expense, let categoryID, let amount = Money.parse(amountText), amount > 0,
              let category = categories.first(where: { $0.id == categoryID }) else { return nil }
        let month = MonthInterval(containing: date)
        guard let limit = (try? container.analytics.limits(for: month))?[categoryID],
              var spent = try? container.budget.spent(in: category, month: month) else { return nil }
        if let editing, editing.category?.id == categoryID, month.contains(editing.date), editing.kind == .expense {
            spent -= editing.amount
        }
        let after = spent + amount
        let status = LimitStatus(spent: after, limit: limit)
        guard status != .normal, let pct = FinanceMath.limitExecution(spent: after, limit: limit) else { return nil }
        return ("После сохранения расходы по категории «\(category.name)» составят \(Percent.format(pct)) лимита", status)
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
        templates = isEditing ? [] : container.templates.all()
    }

    /// Заполняет форму из шаблона (дата остается текущей).
    func apply(_ template: Template) {
        kind = template.kind
        amountText = Money.number(template.amount)
        accountID = template.account?.id ?? accountID
        categoryID = template.category?.id
        note = template.title
    }

    func deleteEditing() -> Bool {
        guard let editing else { return false }
        do {
            try container.transactions.delete(editing)
            return true
        } catch {
            errorText = error.localizedDescription
            return false
        }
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
                if saveAsTemplate, kind != .transfer {
                    let title = templateTitle.trimmingCharacters(in: .whitespaces)
                    try container.templates.save(title: title.isEmpty ? (draft.note.isEmpty ? "Шаблон" : draft.note) : title,
                                                 draft: draft, recurrence: recurrence)
                }
            }
            errorText = nil
            return true
        } catch {
            errorText = error.localizedDescription
            return false
        }
    }
}
