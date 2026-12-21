import Foundation

/// Расчет показателей по формулам (2.1)–(2.7) из п. 2.3 ВКР.
/// Все суммы в Decimal, проценты округляются до одного знака.
/// Функции чистые: не знают о SwiftData и интерфейсе, поэтому легко тестируются.
enum FinanceMath {

    /// Округление процента до одного знака после запятой (21,904… → 21,9).
    static func round1(_ value: Decimal) -> Decimal {
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, 1, .plain)
        return result
    }

    /// Доля части в целом в процентах. Если целое равно нулю, процент не определен.
    static func percent(_ part: Decimal, of whole: Decimal) -> Decimal? {
        guard whole != 0 else { return nil }
        return round1(part / whole * 100)
    }

    /// (2.1) Остаток счета: начальный остаток + поступления − списания.
    static func balance(initial: Decimal, inflows: [Decimal], outflows: [Decimal]) -> Decimal {
        initial + inflows.reduce(0, +) - outflows.reduce(0, +)
    }

    /// (2.2) Сальдо периода: доходы − расходы.
    static func saldo(income: Decimal, expense: Decimal) -> Decimal {
        income - expense
    }

    /// (2.3) Доля категории в расходах, %.
    static func share(categoryExpense: Decimal, totalExpense: Decimal) -> Decimal? {
        percent(categoryExpense, of: totalExpense)
    }

    /// (2.4) Динамика расходов к прошлому периоду, %. Без прошлого периода не считается.
    static func dynamics(current: Decimal, previous: Decimal) -> Decimal? {
        guard previous != 0 else { return nil }
        return round1((current - previous) / previous * 100)
    }

    /// (2.5) Норма сбережений: сальдо / доходы, %.
    static func savingsRate(income: Decimal, expense: Decimal) -> Decimal? {
        percent(saldo(income: income, expense: expense), of: income)
    }

    /// (2.6) Исполнение лимита, %.
    static func limitExecution(spent: Decimal, limit: Decimal) -> Decimal? {
        percent(spent, of: limit)
    }

    /// (2.7) Среднедневной расход за прошедшие дни и прогноз на весь месяц.
    static func forecast(spentSoFar: Decimal, daysPassed: Int, daysInMonth: Int) -> (daily: Decimal, total: Decimal)? {
        guard daysPassed > 0, daysInMonth >= daysPassed else { return nil }
        let daily = spentSoFar / Decimal(daysPassed)
        return (daily, daily * Decimal(daysInMonth))
    }
}
