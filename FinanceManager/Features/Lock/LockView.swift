import SwiftUI

/// Экран блокировки (макет Lock): Face ID или код-пароль из 4 цифр.
struct LockView: View {
    let lock: LockService
    @State private var digits = ""
    @State private var hint = "Используйте Face ID или введите код-пароль"
    @State private var lockedUntil: Date?
    @State private var shake = 0

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "lock.shield.fill").font(.system(size: 44)).foregroundStyle(Theme.brand)
            Text("Персональный финансовый менеджер").font(.system(size: 20, weight: .semibold))
            Text(hint).font(.system(size: 14)).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
                .frame(minHeight: 40)
            PasscodePad(digits: $digits, showsFaceID: lock.canUseFaceID,
                        onFaceID: { Task { await lock.unlockWithFaceID() } },
                        isDisabled: lockedUntil != nil)
                .modifier(Shake(animatableData: CGFloat(shake)))
            Spacer()
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .onChange(of: digits) { _, value in
            if value.count == 4 { submit(value) }
        }
        .task {
            lockedUntil = lock.lockedUntil
            updateLockoutHint()
            if lock.canUseFaceID, lockedUntil == nil { await lock.unlockWithFaceID() }
        }
        .task(id: lockedUntil) {
            // Пока действует задержка, раз в секунду обновляем подсказку с оставшимся временем.
            while lockedUntil != nil {
                try? await Task.sleep(for: .seconds(1))
                lockedUntil = lock.lockedUntil
                updateLockoutHint()
            }
        }
    }

    private func submit(_ value: String) {
        switch lock.check(value) {
        case .success:
            hint = "Код-пароль принят"
        case .wrong(let left):
            hint = left > 0 ? "Неверный код. Осталось попыток без задержки: \(left)" : "Неверный код"
            withAnimation(.default) { shake += 1 }
        case .lockedOut(let until):
            lockedUntil = until
            updateLockoutHint()
            withAnimation(.default) { shake += 1 }
        }
        digits = ""
    }

    private func updateLockoutHint() {
        guard let until = lockedUntil else {
            if hint.hasPrefix("Слишком много") { hint = "Введите код-пароль" }
            return
        }
        let seconds = max(Int(until.timeIntervalSinceNow.rounded(.up)), 0)
        hint = "Слишком много попыток. Повторите через \(seconds) с"
    }
}

/// Покачивание точек при неверном коде.
struct Shake: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatableData * .pi * 3), y: 0))
    }
}
