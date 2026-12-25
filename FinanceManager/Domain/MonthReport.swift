import Foundation

/// Операция в виде значения: то, что нужно расчетам, без зависимости от SwiftData.
struct OperationValue: Sendable, Hashable {
    var amount: Decimal
    var kind: OperationKind
    var date: Date
    var categoryID: UUID?
}

/// Строка отчета по категории расходов.
struct CategoryLine: Sendable, Hashable, Identifiable {
    var id: UUID { categoryID }
    var categoryID: UUID
    var spent: Decimal
    var previousSpent: Decimal
    var limit: Decimal?
    /// (2.3) доля в расходах месяца, %
    var share: Decimal?
    /// (2.4) динамика к прошлому месяцу, %
    var dynamics: Decimal?
    /// (2.6) исполнение лимита, %
    var execution: Decimal?
    var status: LimitStatus?
}

/// Показатели месяца для экранов «Главная», «Аналитика» и «Бюджет».
struct MonthReport: Sendable {
    var income: Decimal
    var expense: Decimal
    var previousExpense: Decimal
    var saldo: Decimal
    var savingsRate: Decimal?
    var dynamics: Decimal?
    var totalLimit: Decimal
    var totalExecution: Decimal?
    var lines: [CategoryLine]
}

/// Собирает отчет за месяц из операций текущего и прошлого месяца и лимитов.
enum MonthReportBuilder {

    static func build(current: [OperationValue], previous: [OperationValue], limits: [UUID: Decimal]) -> MonthReport {
        let income = sum(current, .income)
        let expense = sum(current, .expense)
        let previousExpense = sum(previous, .expense)

        let spentByCategory = expensesByCategory(current)
        let previousByCategory = expensesByCategory(previous)
        let categoryIDs = Set(spentByCategory.keys).union(limits.keys)

        let lines = categoryIDs.map { id -> CategoryLine in
            let spent = spentByCategory[id] ?? 0
            let limit = limits[id]
            return CategoryLine(
                categoryID: id,
                spent: spent,
                previousSpent: previousByCategory[id] ?? 0,
                limit: limit,
                share: FinanceMath.share(categoryExpense: spent, totalExpense: expense),
                dynamics: FinanceMath.dynamics(current: spent, previous: previousByCategory[id] ?? 0),
                execution: limit.flatMap { FinanceMath.limitExecution(spent: spent, limit: $0) },
                status: limit.map { LimitStatus(spent: spent, limit: $0) }
            )
        }
        .sorted { $0.spent > $1.spent }

        let totalLimit = limits.values.reduce(0, +)
        return MonthReport(
            income: income,
            expense: expense,
            previousExpense: previousExpense,
            saldo: FinanceMath.saldo(income: income, expense: expense),
            savingsRate: FinanceMath.savingsRate(income: income, expense: expense),
            dynamics: FinanceMath.dynamics(current: expense, previous: previousExpense),
            totalLimit: totalLimit,
            totalExecution: FinanceMath.limitExecution(spent: expense, limit: totalLimit),
            lines: lines
        )
    }

    /// Переводы между своими счетами в доходы и расходы не входят (ФТ-04).
    static func sum(_ ops: [OperationValue], _ kind: OperationKind) -> Decimal {
        ops.filter { $0.kind == kind }.map(\.amount).reduce(0, +)
    }

    static func expensesByCategory(_ ops: [OperationValue]) -> [UUID: Decimal] {
        ops.reduce(into: [:]) { acc, op in
            guard op.kind == .expense, let id = op.categoryID else { return }
            acc[id, default: 0] += op.amount
        }
    }
}

/// Распределение расходов и сбережений по правилу 50/30/20 (ФТ-15).
enum RuleFiftyThirtyTwenty {
    struct Split: Sendable, Equatable {
        var needs: Decimal?
        var wants: Decimal?
        var savings: Decimal?
    }

    /// Доли считаются от дохода месяца.
    /// Группа «сбережения и погашение долгов» = сальдо месяца (что осталось на счетах, включая переводы
    /// на свой накопительный счет) + выплаты по категории «Сбережения и погашение долгов»
    /// (основной долг по кредитам, взносы на вклады вне приложения). Проценты по кредитам сюда не входят.
    static func split(income: Decimal, needsExpense: Decimal, wantsExpense: Decimal, saldo: Decimal,
                      savingsExpense: Decimal = 0) -> Split {
        Split(
            needs: FinanceMath.percent(needsExpense, of: income),
            wants: FinanceMath.percent(wantsExpense, of: income),
            savings: FinanceMath.percent(saldo + savingsExpense, of: income)
        )
    }
}
