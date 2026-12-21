import Foundation

/// Тип операции (табл. 2.6, атрибут kind).
enum OperationKind: String, Codable, CaseIterable, Sendable {
    case income
    case expense
    case transfer

    var title: String {
        switch self {
        case .income: "Доход"
        case .expense: "Расход"
        case .transfer: "Перевод"
        }
    }
}

/// К какому типу операций относится категория.
enum CategoryKind: String, Codable, CaseIterable, Sendable {
    case income
    case expense
}

/// Группа расходов для правила 50/30/20 (табл. 1.2, ФТ-15).
enum NeedGroup: String, Codable, CaseIterable, Sendable {
    /// Обязательные расходы – 50 %.
    case needs
    /// Желания – 30 %.
    case wants
    /// Сбережения – 20 %.
    case savings

    var targetShare: Decimal {
        switch self {
        case .needs: 50
        case .wants: 30
        case .savings: 20
        }
    }
}

/// Тип счета (ФТ-03).
enum AccountKind: String, Codable, CaseIterable, Sendable {
    case card
    case cash
    case savings

    var title: String {
        switch self {
        case .card: "Карта"
        case .cash: "Наличные"
        case .savings: "Накопления"
        }
    }
}

/// Периодичность шаблона (ФТ-11).
enum RecurrenceRule: String, Codable, CaseIterable, Sendable {
    case none
    case weekly
    case monthly
}
