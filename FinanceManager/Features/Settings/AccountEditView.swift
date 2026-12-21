import SwiftData
import SwiftUI

/// Создание и изменение счета (ФТ-03). Счет с операциями не удаляется, а архивируется.
struct AccountEditView: View {
    @Environment(\.dismiss) private var dismiss
    let container: AppContainer
    var account: Account?

    @State private var name = ""
    @State private var kind: AccountKind = .card
    @State private var initialText = ""
    @State private var currency = CurrencySetting.code
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название, например «Зарплатная карта»", text: $name)
                    Picker("Тип", selection: $kind) {
                        ForEach(AccountKind.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Picker("Валюта счета", selection: $currency) {
                        ForEach(CurrencySetting.all, id: \.self) { Text("\(Money.symbol(for: $0)) (\($0))").tag($0) }
                    }
                    .disabled(!(account?.transactions.isEmpty ?? true))
                }
                Section {
                    TextField("0", text: $initialText).keyboardType(.decimalPad)
                } header: {
                    Text("Начальный остаток, \(Money.symbol(for: currency))")
                } footer: {
                    Text("Текущий остаток считается так: начальный остаток плюс доходы и поступления минус расходы и списания.")
                }
                if let account {
                    Section {
                        Button(account.transactions.isEmpty ? "Удалить счет" : "Архивировать счет", role: .destructive) {
                            removeOrArchive(account)
                        }
                    } footer: {
                        if !account.transactions.isEmpty {
                            Text("У счета есть операции, поэтому он будет скрыт, а история сохранится.")
                        }
                    }
                }
                if let errorText { Section { Text(errorText).foregroundStyle(.red) } }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(account == nil ? "Новый счет" : "Счет")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: fill)
        }
    }

    private func fill() {
        guard let account else { return }
        name = account.name
        kind = account.kind
        currency = account.currencyCode
        initialText = account.initialBalance == 0 ? "" : Money.number(account.initialBalance)
    }

    private func save() {
        let initial = initialText.isEmpty ? 0 : Money.parse(initialText)
        guard let initial else {
            errorText = "Не удалось разобрать сумму"
            return
        }
        let title = name.trimmingCharacters(in: .whitespaces)
        if let account {
            account.name = title
            account.kind = kind
            account.currencyCode = currency
            account.initialBalance = initial
        } else {
            container.modelContext.insert(Account(name: title, kind: kind, currencyCode: currency, initialBalance: initial))
        }
        commit()
    }

    private func removeOrArchive(_ account: Account) {
        if account.transactions.isEmpty && account.incomingTransfers.isEmpty {
            container.modelContext.delete(account)
        } else {
            account.isArchived = true
        }
        commit()
    }

    private func commit() {
        do {
            try container.modelContext.save()
            container.notifyChanged()
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
