import CommonCrypto
import Foundation
import Security

/// Хеш код-пароля: PBKDF2-HMAC-SHA256 с солью (НФТ-06).
/// Код из 4 цифр имеет всего 10 000 вариантов, поэтому одной медленной функции мало:
/// защиту дополняют хранение в Keychain и растущая задержка после неудачных попыток.
struct PasscodeHasher: Sendable {
    var iterations: UInt32 = 200_000
    var keyLength = 32

    static func randomSalt(length: Int = 16) -> Data {
        var bytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        precondition(status == errSecSuccess, "Не удалось получить случайные байты")
        return Data(bytes)
    }

    func hash(_ passcode: String, salt: Data) -> Data {
        let passwordLength = passcode.utf8.count
        var derived = [UInt8](repeating: 0, count: keyLength)
        let saltBytes = [UInt8](salt)
        let status = passcode.withCString { password in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2), password, passwordLength,
                saltBytes, saltBytes.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iterations,
                &derived, keyLength
            )
        }
        precondition(status == kCCSuccess, "Ошибка PBKDF2")
        return Data(derived)
    }

    /// Сравнение за постоянное время, чтобы по скорости ответа нельзя было угадывать байты.
    static func constantTimeEquals(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        return zip(lhs, rhs).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }
}

/// Задержка после неудачных попыток: первые 5 без задержки, далее 30 с, 1 мин, 2 мин… но не больше часа.
enum LockoutPolicy {
    static let freeAttempts = 5

    static func delay(afterFailures failures: Int) -> TimeInterval {
        guard failures >= freeAttempts else { return 0 }
        let step = failures - freeAttempts
        return min(30 * pow(2, Double(step)), 3_600)
    }
}
