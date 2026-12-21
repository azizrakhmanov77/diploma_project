import Foundation
import Security

/// Хранилище секретов. Протокол нужен, чтобы в тестах заменить Keychain словарем.
protocol SecretStoring: Sendable {
    func read(_ key: String) -> Data?
    func write(_ data: Data, for key: String) throws
    func delete(_ key: String)
}

struct KeychainError: Error, LocalizedError {
    let status: OSStatus
    var errorDescription: String? { "Ошибка Keychain: \(status)" }
}

/// Keychain с доступностью kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly:
/// запись не попадает в резервные копии, не переносится на другое устройство
/// и удаляется, если на устройстве отключить код-пароль (НФТ-06).
struct KeychainStore: SecretStoring {
    let service: String

    init(service: String = "uz.rakhmanov.FinanceManager.security") {
        self.service = service
    }

    private func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    func read(_ key: String) -> Data? {
        var query = base(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    func write(_ data: Data, for key: String) throws {
        delete(key)
        var query = base(key)
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly
        var status = SecItemAdd(query as CFDictionary, nil)
        #if targetEnvironment(simulator)
        // У симулятора обычно нет кода-пароля устройства, и такая запись невозможна.
        // Только для симулятора используем ближайший класс без этого условия.
        if status != errSecSuccess {
            query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(query as CFDictionary, nil)
        }
        #endif
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    func delete(_ key: String) {
        SecItemDelete(base(key) as CFDictionary)
    }
}

/// Хранилище в памяти для тестов.
final class InMemorySecretStore: SecretStoring, @unchecked Sendable {
    private var items: [String: Data] = [:]
    private let lock = NSLock()
    func read(_ key: String) -> Data? { lock.withLock { items[key] } }
    func write(_ data: Data, for key: String) throws { lock.withLock { items[key] = data } }
    func delete(_ key: String) { lock.withLock { items[key] = nil } }
}
