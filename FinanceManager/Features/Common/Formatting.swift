import Foundation

/// Форматирование сумм и процентов. Суммы всегда в Decimal, без перевода в Double.
enum Money {
    static func format(_ value: Decimal, currency: String = "UZS", locale: Locale = .current) -> String {
        value.formatted(.currency(code: currency).locale(locale).precision(.fractionLength(0...2)))
    }

    /// Короткая запись для графиков: 1,2 млн, 350 тыс.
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
    static func parse(_ text: String, locale: Locale = .current) -> Decimal? {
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
        return value.formatted(.number.precision(.fractionLength(1))) + " %"
    }

    static func signed(_ value: Decimal?) -> String {
        guard let value else { return "—" }
        let sign = value > 0 ? "+" : ""
        return sign + format(value)
    }
}
