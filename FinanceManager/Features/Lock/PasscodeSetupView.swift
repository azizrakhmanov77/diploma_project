import SwiftUI

/// Установка или смена кода-пароля: ввести дважды.
struct PasscodeSetupView: View {
    @Environment(\.dismiss) private var dismiss
    let lock: LockService
    var onDone: () -> Void = {}

    @State private var first: String?
    @State private var digits = ""
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text(first == nil ? "Придумайте код-пароль из 4 цифр" : "Повторите код-пароль")
                    .font(.system(size: 17, weight: .semibold))
                if let errorText {
                    Text(errorText).font(.system(size: 14)).foregroundStyle(LimitStatus.exceeded.color)
                }
                PasscodePad(digits: $digits)
                Spacer()
            }
            .padding(.top, 40)
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity)
            .background(Theme.background)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
            .onChange(of: digits) { _, value in
                guard value.count == 4 else { return }
                handle(value)
            }
        }
    }

    private func handle(_ value: String) {
        defer { digits = "" }
        guard let first else {
            self.first = value
            errorText = nil
            return
        }
        guard first == value else {
            self.first = nil
            errorText = "Коды не совпали, попробуйте еще раз"
            return
        }
        do {
            try lock.setPasscode(value)
            onDone()
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
