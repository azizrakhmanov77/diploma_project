import Foundation

/// Форматирование сумм и процентов. Суммы всегда в Decimal, без перевода в Double.
enum Money {
    /// Обозначение валюты в интерфейсе: «сум», «$», «€», «₽».
    static func symbol(for code: String) -> String {
        switch code {
        case "UZS": "сум"
        case "USD": "$"
        case "EUR": "€"
        case "RUB": "₽"
        default: code
        }
    }

    /// 8870000 → «8 870 000», 1000.5 → «1 000,5». Разделители по локали пользователя.
    static func number(_ value: Decimal, locale: Locale = .current) -> String {
        value.formatted(.number.locale(locale).precision(.fractionLength(0...2)))
    }

    /// «8 870 000 сум»
    static func format(_ value: Decimal, currency: String = CurrencySetting.code) -> String {
        "\(number(value)) \(symbol(for: currency))"
    }

    /// Со знаком, как в списках операций: «+1 500 000», «−185 000» (минус – типографский).
    static func signed(_ value: Decimal) -> String {
        let text = number(abs(value))
        if value > 0 { return "+" + text }
        if value < 0 { return "\u{2212}" + text }
        return text
    }

    /// Короткая запись для подписей графиков: 1,2 млн, 350 тыс.
    static func short(_ value: Decimal) -> String {
        let absValue = abs(value)
        if absValue >= 1_000_000 {
            return (value / 1_000_000).formatted(.number.precision(.fractionLength(0...1))) + " млн"
        }
        if absValue >= 1_000 {
            return (value / 1_000).formatted(.number.precision(.fractionLength(0))) + " тыс."
        }
        return value.formatted(.number.precision(.fractionLength(0)))
    }

    /// Разбор суммы, введенной пользователем: «1 000,5» и «1000.5» дают 1000,5.
    static func parse(_ text: String) -> Decimal? {
        let cleaned = text
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        return value
    }
}

enum Percent {
    /// 22 → «22,0 %», 81.25 → «81,3 %». Один знак всегда, чтобы колонки не прыгали.
    static func format(_ value: Decimal?) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(1))) + "\u{00A0}%"
    }

    static func signed(_ value: Decimal?) -> String {
        guard let value else { return "—" }
        let sign = value > 0 ? "+" : ""
        return sign + format(value)
    }
}

/// Основная валюта (ФТ-14). Хранится в UserDefaults, меняется в «Настройках».
enum CurrencySetting {
    static let key = "currencyCode"
    static let all = ["UZS", "USD", "EUR", "RUB"]
    static var code: String { UserDefaults.standard.string(forKey: key) ?? "UZS" }
}

extension Date {
    /// «30 ноября», для текущего года без года.
    var dayMonth: String { formatted(.dateTime.day().month(.wide)) }
    /// «Ноябрь 2026»
    var monthYear: String { formatted(.dateTime.month(.wide).year()).capitalized }
}
