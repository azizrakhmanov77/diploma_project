import Foundation
import SwiftData

/// Экспорт операций в CSV и резервная копия всех данных в JSON (ФТ-13).
@MainActor
final class ExportService {
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: CSV

    /// Разделитель «;» и десятичная запятая: файл сразу правильно открывается в Excel с русской локалью.
    func csv() throws -> String {
        let ops = try context.fetch(FetchDescriptor<FinanceTransaction>(sortBy: [SortDescriptor(\.date)]))
        var lines = ["Дата;Тип;Сумма;Валюта;Счет;Счет зачисления;Категория;Комментарий"]
        let dateFormat = Date.ISO8601FormatStyle(timeZone: .current).year().month().day().dateSeparator(.dash)
        for op in ops {
            let fields = [
                op.date.formatted(dateFormat),
                op.kind.title,
                "\(op.amount)".replacingOccurrences(of: ".", with: ","),
                op.account?.currencyCode ?? "",
                op.account?.name ?? "",
                op.targetAccount?.name ?? "",
                op.category?.name ?? "",
                op.note ?? "",
            ]
            lines.append(fields.map(Self.escape).joined(separator: ";"))
        }
        return lines.joined(separator: "\r\n")
    }

    /// Поле в кавычках, если в нем есть разделитель, кавычка или перевод строки (RFC 4180).
    static func escape(_ field: String) -> String {
        guard field.contains(where: { ";\"\n\r".contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    func writeCSV() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "operations-\(Self.stamp()).csv")
        // BOM нужен Excel, чтобы распознать UTF-8 и не исказить кириллицу.
        try Data(("\u{FEFF}" + csv()).utf8).write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    // MARK: Резервная копия

    struct Backup: Codable {
        var version = 1
        var createdAt = Date.now
        var accounts: [AccountDTO]
        var categories: [CategoryDTO]
        var transactions: [TransactionDTO]
        var limits: [LimitDTO]
        var templates: [TemplateDTO]
    }
    struct AccountDTO: Codable { var id: UUID; var name, kind, currency: String; var initial: Decimal; var archived: Bool; var created: Date }
    struct CategoryDTO: Codable {
        var id: UUID; var name, kind, icon, color: String; var group: String?; var hidden, fallback: Bool; var order: Int
    }
    struct TransactionDTO: Codable {
        var id: UUID; var amount: Decimal; var kind: String; var date, created: Date; var note: String?
        var account, category, target: UUID?
    }
    /// notified – последний статус, о котором уже было уведомление; без него после восстановления
    /// уведомление о том же статусе пришло бы повторно. В копиях без этого поля значение пустое.
    struct LimitDTO: Codable { var month: Date; var category: UUID?; var amount: Decimal; var notified: String? }
    struct TemplateDTO: Codable {
        var title: String; var amount: Decimal; var kind, recurrence: String; var next: Date?; var account, category: UUID?
    }

    func makeBackup() throws -> Backup {
        Backup(
            accounts: try context.fetch(FetchDescriptor<Account>()).map {
                AccountDTO(id: $0.id, name: $0.name, kind: $0.kindRaw, currency: $0.currencyCode,
                           initial: $0.initialBalance, archived: $0.isArchived, created: $0.createdAt)
            },
            categories: try context.fetch(FetchDescriptor<Category>()).map {
                CategoryDTO(id: $0.id, name: $0.name, kind: $0.kindRaw, icon: $0.icon, color: $0.colorHex,
                            group: $0.needGroupRaw, hidden: $0.isHidden, fallback: $0.isFallback, order: $0.sortOrder)
            },
            transactions: try context.fetch(FetchDescriptor<FinanceTransaction>()).map {
                TransactionDTO(id: $0.id, amount: $0.amount, kind: $0.kindRaw, date: $0.date, created: $0.createdAt,
                               note: $0.note, account: $0.account?.id, category: $0.category?.id, target: $0.targetAccount?.id)
            },
            limits: try context.fetch(FetchDescriptor<CategoryLimit>()).compactMap { limit in
                guard let month = limit.budget?.month else { return nil }
                return LimitDTO(month: month, category: limit.category?.id, amount: limit.amount,
                                notified: limit.lastNotifiedStatusRaw)
            },
            templates: try context.fetch(FetchDescriptor<Template>()).map {
                TemplateDTO(title: $0.title, amount: $0.amount, kind: $0.kindRaw, recurrence: $0.recurrenceRaw,
                            next: $0.nextDate, account: $0.account?.id, category: $0.category?.id)
            }
        )
    }

    static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    func writeBackup() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "finance-backup-\(Self.stamp()).json")
        try Self.encoder().encode(makeBackup()).write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// Восстановление заменяет все текущие данные содержимым копии.
    func restore(from data: Data) throws {
        let backup = try Self.decoder().decode(Backup.self, from: data)
        guard backup.version == 1 else { throw CocoaError(.fileReadCorruptFile) }

        // Пакетное удаление (context.delete(model:)) не справляется со связью операции со счетом:
        // SwiftData отказывает с «Batch delete failed due to mandatory OTO nullify inverse».
        // Поэтому объекты удаляются по одному; для личных данных это сотни, а не миллионы записей.
        try deleteAll(FinanceTransaction.self)
        // Сохраняем сразу: у счета правило удаления .deny, и счет можно удалить, только когда операций уже нет.
        try context.save()
        try deleteAll(CategoryLimit.self)
        try deleteAll(Budget.self)
        try deleteAll(Template.self)
        try deleteAll(Account.self)
        try deleteAll(Category.self)
        try context.save()

        var accounts: [UUID: Account] = [:]
        for dto in backup.accounts {
            let account = Account(name: dto.name, kind: AccountKind(rawValue: dto.kind) ?? .card,
                                  currencyCode: dto.currency, initialBalance: dto.initial)
            account.id = dto.id
            account.isArchived = dto.archived
            account.createdAt = dto.created
            context.insert(account)
            accounts[dto.id] = account
        }
        var categories: [UUID: Category] = [:]
        for dto in backup.categories {
            let category = Category(name: dto.name, kind: CategoryKind(rawValue: dto.kind) ?? .expense,
                                    needGroup: dto.group.flatMap(NeedGroup.init(rawValue:)), icon: dto.icon,
                                    colorHex: dto.color, isFallback: dto.fallback, sortOrder: dto.order)
            category.id = dto.id
            category.isHidden = dto.hidden
            context.insert(category)
            categories[dto.id] = category
        }
        for dto in backup.transactions {
            guard let accountID = dto.account, let account = accounts[accountID] else { continue }
            let op = FinanceTransaction(amount: dto.amount, kind: OperationKind(rawValue: dto.kind) ?? .expense,
                                        date: dto.date, note: dto.note, account: account,
                                        category: dto.category.flatMap { categories[$0] },
                                        targetAccount: dto.target.flatMap { accounts[$0] })
            op.id = dto.id
            op.createdAt = dto.created
            context.insert(op)
        }
        var budgets: [Date: Budget] = [:]
        for dto in backup.limits {
            guard let categoryID = dto.category, let category = categories[categoryID] else { continue }
            let budget: Budget
            if let existing = budgets[dto.month] {
                budget = existing
            } else {
                budget = Budget(month: dto.month)
                context.insert(budget)
                budgets[dto.month] = budget
            }
            let limit = CategoryLimit(amount: dto.amount, category: category)
            limit.budget = budget
            limit.lastNotifiedStatusRaw = dto.notified
            context.insert(limit)
        }
        for dto in backup.templates {
            context.insert(Template(title: dto.title, amount: dto.amount, kind: OperationKind(rawValue: dto.kind) ?? .expense,
                                    recurrence: RecurrenceRule(rawValue: dto.recurrence) ?? .none, nextDate: dto.next,
                                    account: dto.account.flatMap { accounts[$0] },
                                    category: dto.category.flatMap { categories[$0] }))
        }
        try context.save()
    }

    private func deleteAll<T: PersistentModel>(_ type: T.Type) throws {
        for object in try context.fetch(FetchDescriptor<T>()) {
            context.delete(object)
        }
    }

    private static func stamp() -> String {
        Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day().dateSeparator(.dash))
    }
}
