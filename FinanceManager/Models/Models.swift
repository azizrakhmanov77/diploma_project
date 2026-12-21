import Foundation
import SwiftData

// Модель данных по рис. 2.6 ВКР: счет, категория, операция, бюджет, лимит категории, шаблон.
// Остаток счета не хранится, а считается по операциям (п. 2.3).

@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var name: String
    var kindRaw: String
    /// Код валюты ISO 4217 (ФТ-14), по умолчанию UZS.
    var currencyCode: String
    var initialBalance: Decimal
    /// Счет с операциями нельзя удалить, только архивировать.
    var isArchived: Bool
    var createdAt: Date

    @Relationship(deleteRule: .deny, inverse: \FinanceTransaction.account)
    var transactions: [FinanceTransaction] = []

    @Relationship(deleteRule: .nullify, inverse: \FinanceTransaction.targetAccount)
    var incomingTransfers: [FinanceTransaction] = []

    var kind: AccountKind {
        get { AccountKind(rawValue: kindRaw) ?? .card }
        set { kindRaw = newValue.rawValue }
    }

    init(name: String, kind: AccountKind, currencyCode: String = "UZS", initialBalance: Decimal = 0) {
        self.id = UUID()
        self.name = name
        self.kindRaw = kind.rawValue
        self.currencyCode = currencyCode
        self.initialBalance = initialBalance
        self.isArchived = false
        self.createdAt = .now
    }
}

@Model
final class Category {
    @Attribute(.unique) var id: UUID
    var name: String
    var kindRaw: String
    var needGroupRaw: String?
    /// Имя SF Symbol.
    var icon: String
    var colorHex: String
    var isHidden: Bool
    /// Системная категория «Прочее»: в нее переносятся операции удаленных категорий.
    var isFallback: Bool
    var sortOrder: Int

    @Relationship(deleteRule: .nullify, inverse: \FinanceTransaction.category)
    var transactions: [FinanceTransaction] = []

    var kind: CategoryKind {
        get { CategoryKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var needGroup: NeedGroup? {
        get { needGroupRaw.flatMap(NeedGroup.init(rawValue:)) }
        set { needGroupRaw = newValue?.rawValue }
    }

    init(name: String, kind: CategoryKind, needGroup: NeedGroup? = nil,
         icon: String, colorHex: String, isFallback: Bool = false, sortOrder: Int = 0) {
        self.id = UUID()
        self.name = name
        self.kindRaw = kind.rawValue
        self.needGroupRaw = needGroup?.rawValue
        self.icon = icon
        self.colorHex = colorHex
        self.isHidden = false
        self.isFallback = isFallback
        self.sortOrder = sortOrder
    }
}

/// Операция (в ВКР – сущность Transaction; имя изменено, чтобы не конфликтовать с SwiftUI.Transaction).
@Model
final class FinanceTransaction {
    @Attribute(.unique) var id: UUID
    /// Сумма строго больше нуля, знак задается типом операции.
    var amount: Decimal
    var kindRaw: String
    var date: Date
    var note: String?
    var account: Account?
    var category: Category?
    /// Счет-получатель, только для переводов (ФТ-04).
    var targetAccount: Account?
    var createdAt: Date

    var kind: OperationKind {
        get { OperationKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    init(amount: Decimal, kind: OperationKind, date: Date = .now, note: String? = nil,
         account: Account, category: Category? = nil, targetAccount: Account? = nil) {
        self.id = UUID()
        self.amount = amount
        self.kindRaw = kind.rawValue
        self.date = date
        self.note = note
        self.account = account
        self.category = category
        self.targetAccount = targetAccount
        self.createdAt = .now
    }
}

@Model
final class Budget {
    @Attribute(.unique) var id: UUID
    /// Первый день месяца бюджета по календарю пользователя.
    var month: Date
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \CategoryLimit.budget)
    var limits: [CategoryLimit] = []

    init(month: Date) {
        self.id = UUID()
        self.month = month
        self.createdAt = .now
    }
}

@Model
final class CategoryLimit {
    @Attribute(.unique) var id: UUID
    var amount: Decimal
    var budget: Budget?
    var category: Category?
    /// Последний статус, о котором уже сообщили (уведомление только при смене статуса).
    var lastNotifiedStatusRaw: String?

    init(amount: Decimal, category: Category) {
        self.id = UUID()
        self.amount = amount
        self.category = category
    }
}

@Model
final class Template {
    @Attribute(.unique) var id: UUID
    var title: String
    var amount: Decimal
    var kindRaw: String
    var recurrenceRaw: String
    var nextDate: Date?
    var account: Account?
    var category: Category?

    var kind: OperationKind {
        get { OperationKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    var recurrence: RecurrenceRule {
        get { RecurrenceRule(rawValue: recurrenceRaw) ?? .none }
        set { recurrenceRaw = newValue.rawValue }
    }

    init(title: String, amount: Decimal, kind: OperationKind, recurrence: RecurrenceRule = .none,
         nextDate: Date? = nil, account: Account? = nil, category: Category? = nil) {
        self.id = UUID()
        self.title = title
        self.amount = amount
        self.kindRaw = kind.rawValue
        self.recurrenceRaw = recurrence.rawValue
        self.nextDate = nextDate
        self.account = account
        self.category = category
    }
}

enum AppSchema {
    static var models: [any PersistentModel.Type] { [
        Account.self, Category.self, FinanceTransaction.self, Budget.self, CategoryLimit.self, Template.self,
    ] }
}
