import Foundation
import SwiftData

/// Ошибки проверки операции (ФТ-01, ФТ-04).
enum TransactionValidationError: Error, Equatable, LocalizedError {
    case nonPositiveAmount
    case missingCategory
    case sameAccountTransfer
    case missingTargetAccount
    case categoryKindMismatch
    case currencyMismatch

    var errorDescription: String? {
        switch self {
        case .nonPositiveAmount: "Сумма должна быть больше нуля"
        case .missingCategory: "Выберите категорию"
        case .sameAccountTransfer: "Счета списания и зачисления должны различаться"
        case .missingTargetAccount: "Выберите счет зачисления"
        case .categoryKindMismatch: "Категория не подходит к типу операции"
        case .currencyMismatch: "Перевод возможен только между счетами в одной валюте"
        }
    }
}

/// Черновик операции из формы: проверяется до записи в базу.
struct TransactionDraft: Sendable {
    var amount: Decimal
    var kind: OperationKind
    var date: Date
    var note: String
    var accountID: UUID
    var categoryID: UUID?
    var targetAccountID: UUID?

    func validate(category: Category?) throws {
        guard amount > 0 else { throw TransactionValidationError.nonPositiveAmount }
        switch kind {
        case .transfer:
            guard let targetAccountID else { throw TransactionValidationError.missingTargetAccount }
            guard targetAccountID != accountID else { throw TransactionValidationError.sameAccountTransfer }
        case .income, .expense:
            guard let category else { throw TransactionValidationError.missingCategory }
            let expected: CategoryKind = kind == .income ? .income : .expense
            guard category.kind == expected else { throw TransactionValidationError.categoryKindMismatch }
        }
    }
}

@MainActor
protocol TransactionServicing {
    @discardableResult
    func add(_ draft: TransactionDraft) throws -> FinanceTransaction
    func update(_ transaction: FinanceTransaction, with draft: TransactionDraft) throws
    func delete(_ transaction: FinanceTransaction) throws
    func balance(of account: Account) -> Decimal
}

/// Запись операций. Все изменения идут через сервис, а не напрямую из экранов,
/// чтобы проверка и пересчет бюджета выполнялись в одном месте (п. 2.2).
@MainActor
final class TransactionService: TransactionServicing {
    private let context: ModelContext
    /// Вызывается после каждой записи: через него BudgetService проверяет лимиты, а экраны обновляются.
    var onChangeHandler: (@MainActor (FinanceTransaction?) -> Void)?

    init(context: ModelContext) {
        self.context = context
    }

    private func onChange(_ transaction: FinanceTransaction?) {
        onChangeHandler?(transaction)
    }

    @discardableResult
    func add(_ draft: TransactionDraft) throws -> FinanceTransaction {
        let (account, category, target) = try resolve(draft)
        try draft.validate(category: category)
        try checkCurrency(draft, account, target)
        let transaction = FinanceTransaction(
            amount: draft.amount, kind: draft.kind, date: draft.date,
            note: draft.note.isEmpty ? nil : draft.note,
            account: account, category: draft.kind == .transfer ? nil : category,
            targetAccount: draft.kind == .transfer ? target : nil
        )
        context.insert(transaction)
        try context.save()
        onChange(transaction)
        return transaction
    }

    func update(_ transaction: FinanceTransaction, with draft: TransactionDraft) throws {
        let (account, category, target) = try resolve(draft)
        try draft.validate(category: category)
        try checkCurrency(draft, account, target)
        transaction.amount = draft.amount
        transaction.kind = draft.kind
        transaction.date = draft.date
        transaction.note = draft.note.isEmpty ? nil : draft.note
        transaction.account = account
        transaction.category = draft.kind == .transfer ? nil : category
        transaction.targetAccount = draft.kind == .transfer ? target : nil
        try context.save()
        onChange(transaction)
    }

    func delete(_ transaction: FinanceTransaction) throws {
        context.delete(transaction)
        try context.save()
        onChange(nil)
    }

    /// (2.1) Остаток считается по операциям, отдельно он не хранится.
    func balance(of account: Account) -> Decimal {
        var inflows: [Decimal] = account.incomingTransfers.map(\.amount)
        var outflows: [Decimal] = []
        for op in account.transactions {
            switch op.kind {
            case .income: inflows.append(op.amount)
            case .expense, .transfer: outflows.append(op.amount)
            }
        }
        return FinanceMath.balance(initial: account.initialBalance, inflows: inflows, outflows: outflows)
    }

    /// Курсов валют в приложении нет, поэтому перевод между счетами в разных валютах запрещен.
    private func checkCurrency(_ draft: TransactionDraft, _ account: Account, _ target: Account?) throws {
        if draft.kind == .transfer, let target, target.currencyCode != account.currencyCode {
            throw TransactionValidationError.currencyMismatch
        }
    }

    private func resolve(_ draft: TransactionDraft) throws -> (Account, Category?, Account?) {
        let accountID = draft.accountID
        guard let account = try context.fetch(
            FetchDescriptor<Account>(predicate: #Predicate { $0.id == accountID })
        ).first else { throw TransactionValidationError.missingTargetAccount }

        var category: Category?
        if let categoryID = draft.categoryID {
            category = try context.fetch(FetchDescriptor<Category>(predicate: #Predicate { $0.id == categoryID })).first
        }
        var target: Account?
        if let targetID = draft.targetAccountID {
            target = try context.fetch(FetchDescriptor<Account>(predicate: #Predicate { $0.id == targetID })).first
        }
        return (account, category, target)
    }
}
