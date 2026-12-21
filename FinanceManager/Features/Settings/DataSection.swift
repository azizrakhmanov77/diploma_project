import SwiftUI
import UniformTypeIdentifiers

/// Раздел «Данные» из макета Settings: экспорт CSV, резервная копия, восстановление (ФТ-13).
struct DataSection: View {
    let container: AppContainer
    @State private var csvURL: URL?
    @State private var backupURL: URL?
    @State private var isImporting = false
    @State private var pendingRestore: Data?
    @State private var message: String?
    @State private var confirmDemo = false

    var body: some View {
        Section {
            exportRow("Экспорт операций в CSV", url: csvURL) { csvURL = try container.export.writeCSV() }
            exportRow("Создать резервную копию", url: backupURL) { backupURL = try container.export.writeBackup() }
            Button("Восстановить из копии") { isImporting = true }
                .foregroundStyle(Theme.text)
            NavigationLink("Шаблоны и повторяющиеся операции") { TemplatesView(container: container) }
            Button("Добавить демо-данные") { confirmDemo = true }
                .foregroundStyle(Theme.brand)
        } header: {
            Text("Данные")
        } footer: {
            if let message { Text(message) }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            pendingRestore = try? Data(contentsOf: url)
            if pendingRestore == nil { message = "Не удалось прочитать файл" }
        }
        .confirmationDialog("Добавить демо-данные?", isPresented: $confirmDemo, titleVisibility: .visible) {
            Button("Добавить") {
                do {
                    try DemoDataSeeder.seed(container: container)
                    message = "Добавлены 3 счета, операции за 2 месяца и лимиты"
                } catch {
                    message = error.localizedDescription
                }
            }
        } message: {
            Text("Появятся счета «Зарплатная карта», «Наличные», «Накопления», операции за прошлый и текущий месяц и лимиты. Ваши данные не удаляются.")
        }
        .confirmationDialog("Заменить все данные копией?", isPresented: Binding(
            get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }
        ), titleVisibility: .visible) {
            Button("Восстановить", role: .destructive) { restore() }
        } message: {
            Text("Текущие счета, операции, категории и лимиты будут удалены и заменены содержимым файла.")
        }
    }

    /// Сначала файл формируется по нажатию, затем появляется кнопка «Поделиться».
    @ViewBuilder
    private func exportRow(_ title: String, url: URL?, make: @escaping () throws -> Void) -> some View {
        if let url {
            ShareLink(item: url) { Label(title, systemImage: "square.and.arrow.up") }
        } else {
            Button(title) {
                do { try make() } catch { message = error.localizedDescription }
            }
            .foregroundStyle(Theme.text)
        }
    }

    private func restore() {
        guard let data = pendingRestore else { return }
        do {
            try container.export.restore(from: data)
            container.notifyChanged()
            message = "Данные восстановлены"
        } catch {
            message = "Файл не похож на резервную копию приложения"
        }
        pendingRestore = nil
    }
}

/// Список шаблонов: удаление свайпом.
struct TemplatesView: View {
    let container: AppContainer
    @State private var templates: [Template] = []

    var body: some View {
        List {
            if templates.isEmpty {
                Text("Шаблон можно сохранить в форме новой операции").foregroundStyle(Theme.secondary)
            }
            ForEach(templates) { template in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(template.title)
                        Spacer()
                        Text(Money.format(template.amount, currency: template.account?.currencyCode ?? CurrencySetting.code))
                            .monospacedDigit()
                    }
                    Text([template.recurrence.title, template.nextDate.map { "следующая \($0.dayMonth)" }]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
                .swipeActions {
                    Button("Удалить", role: .destructive) {
                        try? container.templates.delete(template)
                        templates = container.templates.all()
                    }
                }
            }
        }
        .navigationTitle("Шаблоны")
        .onAppear { templates = container.templates.all() }
    }
}
