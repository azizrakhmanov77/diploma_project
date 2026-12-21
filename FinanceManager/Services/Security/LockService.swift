import Foundation
import LocalAuthentication
import Observation

/// Биометрия за протоколом: в тестах подменяется.
protocol BiometryProviding: Sendable {
    /// Доступна ли биометрия и ее текущее состояние (меняется при добавлении нового лица или отпечатка).
    func availability() -> (available: Bool, domainState: Data?)
    func authenticate(reason: String) async -> Bool
}

struct DeviceBiometry: BiometryProviding {
    func availability() -> (available: Bool, domainState: Data?) {
        let context = LAContext()
        var error: NSError?
        let ok = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        return (ok, context.evaluatedPolicyDomainState)
    }

    func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = "Ввести код-пароль"
        return (try? await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason)) ?? false
    }
}

/// Блокировка приложения: собственный код-пароль и Face ID (ФТ-12, НФТ-06).
@MainActor
@Observable
final class LockService {
    enum CheckResult: Equatable {
        case success
        case wrong(attemptsLeft: Int)
        case lockedOut(until: Date)
    }

    private enum Key {
        static let hash = "passcode.hash"
        static let salt = "passcode.salt"
        static let failures = "passcode.failures"
        static let lockedUntil = "passcode.lockedUntil"
        static let domainState = "biometry.domainState"
    }

    static let faceIDKey = "faceIDEnabled"

    private(set) var isLocked: Bool
    private let store: SecretStoring
    private let biometry: BiometryProviding
    private let hasher: PasscodeHasher
    private let now: () -> Date
    private let defaults: UserDefaults

    init(store: SecretStoring = KeychainStore(), biometry: BiometryProviding = DeviceBiometry(),
         hasher: PasscodeHasher = PasscodeHasher(), defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }) {
        self.store = store
        self.biometry = biometry
        self.hasher = hasher
        self.defaults = defaults
        self.now = now
        isLocked = store.read(Key.hash) != nil
    }

    var isPasscodeSet: Bool { store.read(Key.hash) != nil }
    var isBiometryAvailable: Bool { biometry.availability().available }

    var isFaceIDEnabled: Bool {
        get { defaults.bool(forKey: Self.faceIDKey) && isPasscodeSet }
        set {
            defaults.set(newValue, forKey: Self.faceIDKey)
            if newValue, let state = biometry.availability().domainState {
                try? store.write(state, for: Key.domainState)
            }
        }
    }

    /// Если на устройстве изменили набор лиц или отпечатков, вход по Face ID отключается до ввода кода.
    var canUseFaceID: Bool {
        guard isFaceIDEnabled else { return false }
        let current = biometry.availability()
        guard current.available, let saved = store.read(Key.domainState) else { return false }
        return current.domainState == saved
    }

    var lockedUntil: Date? {
        guard let data = store.read(Key.lockedUntil), let interval = Double(String(decoding: data, as: UTF8.self)) else { return nil }
        let date = Date(timeIntervalSince1970: interval)
        return date > now() ? date : nil
    }

    func setPasscode(_ passcode: String) throws {
        precondition(passcode.count == 4 && passcode.allSatisfy(\.isNumber), "Код должен состоять из 4 цифр")
        let salt = PasscodeHasher.randomSalt()
        try store.write(salt, for: Key.salt)
        try store.write(hasher.hash(passcode, salt: salt), for: Key.hash)
        resetFailures()
    }

    func removePasscode() {
        [Key.hash, Key.salt, Key.failures, Key.lockedUntil, Key.domainState].forEach(store.delete)
        defaults.set(false, forKey: Self.faceIDKey)
        isLocked = false
    }

    func check(_ passcode: String) -> CheckResult {
        if let until = lockedUntil { return .lockedOut(until: until) }
        guard let salt = store.read(Key.salt), let expected = store.read(Key.hash) else { return .success }
        if PasscodeHasher.constantTimeEquals(hasher.hash(passcode, salt: salt), expected) {
            resetFailures()
            // После ввода кода снова доверяем текущему набору биометрии.
            if isFaceIDEnabled, let state = biometry.availability().domainState { try? store.write(state, for: Key.domainState) }
            isLocked = false
            return .success
        }
        let failures = failureCount + 1
        try? store.write(Data(String(failures).utf8), for: Key.failures)
        let delay = LockoutPolicy.delay(afterFailures: failures)
        if delay > 0 {
            let until = now().addingTimeInterval(delay)
            try? store.write(Data(String(until.timeIntervalSince1970).utf8), for: Key.lockedUntil)
            return .lockedOut(until: until)
        }
        return .wrong(attemptsLeft: LockoutPolicy.freeAttempts - failures)
    }

    func unlockWithFaceID() async {
        guard canUseFaceID, lockedUntil == nil else { return }
        if await biometry.authenticate(reason: "Вход в приложение «Финансы»") {
            resetFailures()
            isLocked = false
        }
    }

    /// Вызывается при уходе приложения в фон.
    func lock() {
        if isPasscodeSet { isLocked = true }
    }

    private var failureCount: Int {
        store.read(Key.failures).flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0
    }

    private func resetFailures() {
        store.delete(Key.failures)
        store.delete(Key.lockedUntil)
    }
}
