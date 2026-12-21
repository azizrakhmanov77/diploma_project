import Foundation
import SwiftData

/// Шаблоны и повторяющиеся операции (ФТ-11): зарплата, подписки, коммунальные платежи.
@MainActor
final class TemplateService {
    private let context: ModelContext
    private let transactions: TransactionService
    private let calendar: Calendar

    init(context: ModelContext, transactions: TransactionService, calendar: Calendar = .current) {
        self.context = context
        self.transactions = transactions
        self.calendar = calendar
    }

    func all() -> [Template] {
        (try? context.fetch(FetchDescriptor<Template>(sortBy: [SortDescriptor(\.title)]))) ?? []
    }

    func save(title: String, draft: TransactionDraft, recurrence: RecurrenceRule) throws {
        let account = try context.fetch(FetchDescriptor<Account>()).first { $0.id == draft.accountID }
        let category = try draft.categoryID.flatMap { id in try context.fetch(FetchDescriptor<Category>()).first { $0.id == id } }
        let template = Template(
            title: title, amount: draft.amount, kind: draft.kind, recurrence: recurrence,
            nextDate: recurrence == .none ? nil : next(after: draft.date, rule: recurrence),
            account: account, category: category
        )
        context.insert(template)
        try context.save()
    }

    func delete(_ template: Template) throws {
        context.delete(template)
        try context.save()
    }

    /// Создает операции по наступившим повторяющимся шаблонам. Пропущенные периоды тоже создаются
    /// (например, если приложение не открывали два месяца). Возвращает число созданных операций.
    @discardableResult
    func processDue(now: Date = .now) -> Int {
        var created = 0
        for template in all() where template.recurrence != .none {
            guard let account = template.account else { continue }
            var due = template.nextDate
            while let date = due, date <= now, created < 500 {
                let draft = TransactionDraft(amount: template.amount, kind: template.kind, date: date,
                                             note: template.title, accountID: account.id,
                                             categoryID: template.category?.id, targetAccountID: nil)
                if (try? transactions.add(draft)) != nil { created += 1 }
                due = next(after: date, rule: template.recurrence)
            }
            template.nextDate = due
        }
        try? context.save()
        return created
    }

    func next(after date: Date, rule: RecurrenceRule) -> Date? {
        switch rule {
        case .none: nil
        case .weekly: calendar.date(byAdding: .weekOfYear, value: 1, to: date)
        case .monthly: calendar.date(byAdding: .month, value: 1, to: date)
        }
    }
}

extension RecurrenceRule {
    var title: String {
        switch self {
        case .none: "Не повторять"
        case .weekly: "Каждую неделю"
        case .monthly: "Каждый месяц"
        }
    }
}
