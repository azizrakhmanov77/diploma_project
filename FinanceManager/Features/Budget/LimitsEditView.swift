import SwiftData
import SwiftUI
import UserNotifications

/// Изменение лимитов на месяц (ФТ-08). Пустое поле – лимита нет.
struct LimitsEditView: View {
    @Environment(\.dismiss) private var dismiss
    let container: AppContainer
    let month: MonthInterval

    @State private var values: [UUID: String] = [:]
    @State private var categories: [Category] = []
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button("Перенести лимиты с прошлого месяца", systemImage: "arrow.uturn.down") { copyPrevious() }
                }
                Section {
                    ForEach(categories) { category in
                        HStack(spacing: 12) {
                            CategoryIcon(symbol: category.icon, colorHex: category.colorHex, size: 32)
                            Text(category.name).lineLimit(1)
                            Spacer()
                            TextField("нет", text: binding(for: category.id))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 130)
                        }
                    }
                } header: {
                    Text("Лимиты, \(Money.symbol(for: CurrencySetting.code))")
                } footer: {
                    Text("Уведомление приходит, когда расходы категории доходят до 80 %, 100 % лимита и когда лимит превышен.")
                }
                if let errorText { Section { Text(errorText).foregroundStyle(.red) } }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(month.start.monthYear)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Сохранить", action: save) }
            }
            .onAppear(perform: load)
        }
    }

    private func binding(for id: UUID) -> Binding<String> {
        Binding(get: { values[id] ?? "" }, set: { values[id] = $0 })
    }

    private func load() {
        let all = (try? container.modelContext.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
        categories = all.filter { $0.kind == .expense && !$0.isHidden }
        let limits = (try? container.analytics.limits(for: month)) ?? [:]
        values = limits.mapValues { Money.number($0) }
    }

    private func copyPrevious() {
        do {
            try container.budget.copyLimits(from: month.previous(), to: month)
            load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func save() {
        do {
            for category in categories {
                let text = (values[category.id] ?? "").trimmingCharacters(in: .whitespaces)
                if text.isEmpty {
                    try container.budget.setLimit(nil, for: category, month: month)
                } else if let amount = Money.parse(text), amount >= 0 {
                    try container.budget.setLimit(amount, for: category, month: month)
                } else {
                    errorText = "Не удалось разобрать сумму для «\(category.name)»"
                    return
                }
            }
            container.notifyChanged()
            // Разрешение спрашиваем в момент, когда пользователь понимает зачем: при первой установке лимитов.
            Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) }
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
