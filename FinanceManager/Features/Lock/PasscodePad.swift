import SwiftUI

/// Клавиатура и точки ввода из макета Lock. Используется и для входа, и для установки кода.
struct PasscodePad: View {
    @Binding var digits: String
    var showsFaceID = false
    var onFaceID: () -> Void = {}
    var isDisabled = false

    private let rows: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["face", "0", "del"]]

    var body: some View {
        VStack(spacing: 28) {
            HStack(spacing: 18) {
                ForEach(0..<4, id: \.self) { index in
                    Circle()
                        .fill(index < digits.count ? Theme.brand : .clear)
                        .overlay(Circle().stroke(Theme.brand, lineWidth: 1.5))
                        .frame(width: 14, height: 14)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Введено цифр: \(digits.count) из 4")

            VStack(spacing: 14) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 24) {
                        ForEach(row, id: \.self) { key in keyView(key) }
                    }
                }
            }
        }
        .tint(Theme.brand)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.4 : 1)
    }

    @ViewBuilder
    private func keyView(_ key: String) -> some View {
        switch key {
        case "face":
            Button(action: onFaceID) {
                Image(systemName: "faceid").font(.system(size: 28)).frame(width: 76, height: 76)
            }
            .opacity(showsFaceID ? 1 : 0)
            .disabled(!showsFaceID)
            .accessibilityLabel("Войти по Face ID")
        case "del":
            Button { if !digits.isEmpty { digits.removeLast() } } label: {
                Image(systemName: "delete.left").font(.system(size: 24)).frame(width: 76, height: 76)
            }
            .accessibilityLabel("Стереть")
        default:
            Button { if digits.count < 4 { digits.append(key) } } label: {
                Text(key)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .frame(width: 76, height: 76)
                    .background(Theme.card, in: Circle())
            }
        }
    }
}
