import SwiftData
import SwiftUI
import UIKit

/// Макет Settings: счета, категории, безопасность, данные, общие.
/// Разделы «Безопасность» и «Данные» наполняются в следующих коммитах.
struct SettingsView: View {
    let container: AppContainer
    @Query(filter: #Predicate<Account> { !$0.isArchived }, sort: \Account.createdAt) private var accounts: [Account]
    @Query private var categories: [Category]
    @AppStorage(CurrencySetting.key) private var currency = "UZS"
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @State private var editingAccount: Account?
    @State private var isAddingAccount = false
    @State private var isSettingPasscode = false
    @State private var faceID = false
    @State private var passcodeSet = false

    var body: some View {
        List {
            Section("Счета") {
                ForEach(accounts) { account in
                    Button { editingAccount = account } label: {
                        row(account.name, value: Money.format(container.transactions.balance(of: account), currency: account.currencyCode))
                    }
                }
                Button("Добавить счет") { isAddingAccount = true }.foregroundStyle(Theme.brand)
            }

            Section("Категории") {
                NavigationLink {
                    CategoriesView(container: container, kind: .expense)
                } label: {
                    row("Категории расходов", value: "\(categories.filter { $0.kind == .expense && !$0.isHidden }.count)")
                }
                NavigationLink {
                    CategoriesView(container: container, kind: .income)
                } label: {
                    row("Категории доходов", value: "\(categories.filter { $0.kind == .income && !$0.isHidden }.count)")
                }
            }

            Section {
                if passcodeSet {
                    if container.lock.isBiometryAvailable {
                        Toggle("Вход по Face ID", isOn: $faceID)
                            .tint(Theme.income)
                            .onChange(of: faceID) { _, value in container.lock.isFaceIDEnabled = value }
                    }
                    Button { isSettingPasscode = true } label: { row("Код-пароль", value: "Изменить") }
                    Button("Выключить код-пароль", role: .destructive) {
                        container.lock.removePasscode()
                        refreshSecurity()
                    }
                } else {
                    Button("Включить код-пароль") { isSettingPasscode = true }.foregroundStyle(Theme.brand)
                }
            } header: {
                Text("Безопасность")
            } footer: {
                Text("Приложение блокируется при уходе в фон. После 5 неверных попыток ввод кода приостанавливается, задержка растет.")
            }

            DataSection(container: container)

            Section("Общие") {
                Picker("Основная валюта", selection: $currency) {
                    ForEach(CurrencySetting.all, id: \.self) { code in
                        Text("\(Money.symbol(for: code)) (\(code))").tag(code)
                    }
                }
                .onChange(of: currency) { container.notifyChanged() }
                Picker("Оформление", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                }
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    row("Язык", value: Locale.current.localizedString(forLanguageCode: Locale.current.language.languageCode?.identifier ?? "ru")?.capitalized ?? "")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Настройки")
        .sheet(item: $editingAccount) { AccountEditView(container: container, account: $0) }
        .sheet(isPresented: $isAddingAccount) { AccountEditView(container: container) }
        .sheet(isPresented: $isSettingPasscode) {
            PasscodeSetupView(lock: container.lock) { refreshSecurity() }
        }
        .onAppear(perform: refreshSecurity)
    }

    private func refreshSecurity() {
        passcodeSet = container.lock.isPasscodeSet
        faceID = container.lock.isFaceIDEnabled
    }

    private func row(_ title: String, value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Theme.text)
            Spacer()
            Text(value).foregroundStyle(Theme.secondary).monospacedDigit()
        }
    }
}
