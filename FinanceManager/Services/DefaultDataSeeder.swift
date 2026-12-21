import Foundation
import SwiftData

/// Классификатор категорий по умолчанию (табл. 1.2 ВКР): 3 категории доходов и 11 категорий расходов.
enum DefaultDataSeeder {

    struct Item: Sendable {
        let name: String
        let kind: CategoryKind
        let group: NeedGroup?
        let icon: String
        let color: String
        var isFallback = false
    }

    static let categories: [Item] = [
        Item(name: "Заработная плата", kind: .income, group: nil, icon: "briefcase.fill", color: "#2E9E6A"),
        Item(name: "Дополнительный доход", kind: .income, group: nil, icon: "plus.circle.fill", color: "#3DB57F"),
        Item(name: "Переводы и подарки", kind: .income, group: nil, icon: "gift.fill", color: "#5CC995"),

        Item(name: "Продукты", kind: .expense, group: .needs, icon: "cart.fill", color: "#3D4FC4"),
        Item(name: "Жилье и коммунальные услуги", kind: .expense, group: .needs, icon: "house.fill", color: "#5B6BD6"),
        Item(name: "Транспорт", kind: .expense, group: .needs, icon: "car.fill", color: "#2F8FD8"),
        Item(name: "Связь и интернет", kind: .expense, group: .needs, icon: "wifi", color: "#19A7B8"),
        Item(name: "Здоровье", kind: .expense, group: .needs, icon: "cross.case.fill", color: "#E0565B"),
        Item(name: "Образование", kind: .expense, group: .needs, icon: "book.fill", color: "#8E5BD6"),
        Item(name: "Кафе и рестораны", kind: .expense, group: .wants, icon: "fork.knife", color: "#F08A24"),
        Item(name: "Одежда и покупки", kind: .expense, group: .wants, icon: "bag.fill", color: "#D65BA6"),
        Item(name: "Развлечения и подписки", kind: .expense, group: .wants, icon: "gamecontroller.fill", color: "#F2B705"),
        Item(name: "Сбережения и погашение долгов", kind: .expense, group: .savings, icon: "banknote.fill", color: "#2E9E6A"),
        Item(name: "Прочее", kind: .expense, group: .wants, icon: "ellipsis.circle.fill", color: "#8A8FA3", isFallback: true),
    ]

    /// Заполняет справочник при первом запуске. Повторный вызов ничего не делает.
    @MainActor
    static func seedIfNeeded(_ context: ModelContext) throws {
        let existing = try context.fetchCount(FetchDescriptor<Category>())
        guard existing == 0 else { return }
        for (index, item) in categories.enumerated() {
            context.insert(Category(
                name: item.name, kind: item.kind, needGroup: item.group,
                icon: item.icon, colorHex: item.color, isFallback: item.isFallback, sortOrder: index
            ))
        }
        try context.save()
    }
}
