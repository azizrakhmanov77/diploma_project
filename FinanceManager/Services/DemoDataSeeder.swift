import Foundation
import SwiftData

/// Демо-данные для показа и скриншотов: три счета, операции за прошлый и текущий месяц, лимиты.
/// Суммы взяты из контрольного примера ВКР (табл. 2.7) и разнесены по дням.
@MainActor
enum DemoDataSeeder {

    /// Строка демо-данных: категория, сумма, день месяца, комментарий, счет (0 – карта, 1 – наличные).
    private struct Row {
        let category: String
        let amount: Decimal
        let day: Int
        let note: String
        let account: Int

        init(_ category: String, _ amount: Decimal, _ day: Int, _ note: String, _ account: Int) {
            self.category = category
            self.amount = amount
            self.day = day
            self.note = note
            self.account = account
        }
    }

    private static let expenses: [Row] = [
        Row("Жилье и коммунальные услуги", 1_500_000, 1, "Аренда квартиры", 0),
        Row("Связь и интернет", 150_000, 2, "Мобильная связь и интернет", 0),
        Row("Продукты", 420_000, 3, "Корзинка", 0),
        Row("Транспорт", 120_000, 4, "Такси", 0),
        Row("Кафе и рестораны", 185_000, 5, "Обед с коллегами", 1),
        Row("Образование", 500_000, 6, "Курс английского", 0),
        Row("Продукты", 380_000, 8, "Рынок", 1),
        Row("Развлечения и подписки", 120_000, 9, "Подписка на музыку и кино", 0),
        Row("Жилье и коммунальные услуги", 300_000, 10, "Коммунальные платежи", 0),
        Row("Одежда и покупки", 700_000, 11, "Куртка", 0),
        Row("Транспорт", 230_000, 12, "Топливо", 0),
        Row("Кафе и рестораны", 320_000, 13, "Доставка еды", 0),
        Row("Продукты", 510_000, 15, "Супермаркет", 0),
        Row("Здоровье", 300_000, 16, "Аптека", 1),
        Row("Развлечения и подписки", 300_000, 17, "Кино", 0),
        Row("Транспорт", 300_000, 19, "Такси", 0),
        Row("Кафе и рестораны", 595_000, 20, "День рождения друга", 1),
        Row("Продукты", 1_090_000, 22, "Закупка на неделю", 0),
        Row("Прочее", 180_000, 24, "Подарок", 1),
    ]

    private static let incomes: [Row] = [
        Row("Заработная плата", 4_500_000, 5, "Аванс", 0),
        Row("Заработная плата", 4_500_000, 20, "Зарплата", 0),
        Row("Дополнительный доход", 1_500_000, 14, "Фриланс", 0),
    ]

    /// Лимиты по табл. 2.7.
    private static let limits: [String: Decimal] = [
        "Продукты": 2_500_000, "Жилье и коммунальные услуги": 1_800_000, "Транспорт": 800_000,
        "Связь и интернет": 150_000, "Здоровье": 400_000, "Образование": 500_000,
        "Кафе и рестораны": 900_000, "Одежда и покупки": 1_000_000, "Развлечения и подписки": 500_000, "Прочее": 300_000,
    ]

    /// Добавляет демо-данные. Существующие данные не удаляются.
    static func seed(container: AppContainer, now: Date = .now, calendar: Calendar = .current) throws {
        let context = container.modelContext
        try DefaultDataSeeder.seedIfNeeded(context)
        let categories = try context.fetch(FetchDescriptor<Category>())
        let byName = Dictionary(categories.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })

        let card = Account(name: "Зарплатная карта", kind: .card, initialBalance: 2_000_000)
        // Остаток наличных с запасом: за два месяца с них уходит около 3,2 млн, иначе баланс уходил в минус.
        let cash = Account(name: "Наличные", kind: .cash, initialBalance: 4_000_000)
        let savings = Account(name: "Накопления", kind: .savings, initialBalance: 3_000_000)
        [card, cash, savings].forEach { context.insert($0) }
        let accounts = [card, cash]

        let current = MonthInterval(containing: now, calendar: calendar)
        let previous = current.previous(calendar: calendar)
        let today = calendar.component(.day, from: now)

        func add(_ row: Row, kind: OperationKind, month: MonthInterval, scale: Decimal = 1) {
            guard let category = byName[row.category],
                  let date = calendar.date(byAdding: DateComponents(day: row.day - 1, hour: 12), to: month.start) else { return }
            context.insert(FinanceTransaction(amount: row.amount * scale, kind: kind, date: date, note: row.note,
                                              account: accounts[row.account], category: category))
        }

        // Прошлый месяц целиком, чуть меньше расходов – чтобы была видна динамика.
        for row in expenses { add(row, kind: .expense, month: previous, scale: Decimal(string: "0.95") ?? 1) }
        for row in incomes { add(row, kind: .income, month: previous) }
        // Текущий месяц – только прошедшие дни.
        for row in expenses where row.day <= today { add(row, kind: .expense, month: current) }
        for row in incomes where row.day <= today { add(row, kind: .income, month: current) }

        // Перевод в накопления в прошлом месяце.
        if let date = calendar.date(byAdding: .day, value: 20, to: previous.start) {
            context.insert(FinanceTransaction(amount: 1_800_000, kind: .transfer, date: date, note: "В копилку",
                                              account: card, targetAccount: savings))
        }
        try context.save()

        for month in [previous, current] {
            for (name, amount) in limits {
                if let category = byName[name] { try container.budget.setLimit(amount, for: category, month: month) }
            }
        }
        container.notifyChanged()
    }
}
