import Foundation
import Testing
@testable import FinanceManager

struct FakeBiometry: BiometryProviding {
    var available = true
    var state = Data([1, 2, 3])
    var succeeds = true
    func availability() -> (available: Bool, domainState: Data?) { (available, state) }
    func authenticate(reason: String) async -> Bool { succeeds }
}

@MainActor
struct LockServiceTests {
    let defaults = UserDefaults(suiteName: "LockServiceTests-\(UUID().uuidString)")!
    /// Быстрый хешер, чтобы тесты не ждали 200 000 итераций.
    let hasher = PasscodeHasher(iterations: 1_000)

    @Test func hashDependsOnSalt() {
        let first = hasher.hash("1234", salt: Data([1]))
        let second = hasher.hash("1234", salt: Data([2]))
        #expect(first != second)
        #expect(first.count == 32)
        #expect(PasscodeHasher.constantTimeEquals(first, hasher.hash("1234", salt: Data([1]))))
    }

    @Test func correctCodeUnlocks() throws {
        let lock = LockService(store: InMemorySecretStore(), biometry: FakeBiometry(), hasher: hasher, defaults: defaults)
        try lock.setPasscode("2580")
        lock.lock()
        #expect(lock.isLocked)
        #expect(lock.check("2580") == .success)
        #expect(!lock.isLocked)
    }

    @Test func lockoutAfterFiveFailures() throws {
        var clock = Date(timeIntervalSince1970: 1_000_000)
        let lock = LockService(store: InMemorySecretStore(), biometry: FakeBiometry(), hasher: hasher,
                               defaults: defaults, now: { clock })
        try lock.setPasscode("2580")
        for left in (1...4).reversed() {
            #expect(lock.check("0000") == .wrong(attemptsLeft: left))
        }
        #expect(lock.check("0000") == .lockedOut(until: clock.addingTimeInterval(30)))
        // Во время задержки даже верный код не принимается
        #expect(lock.check("2580") == .lockedOut(until: clock.addingTimeInterval(30)))
        clock = clock.addingTimeInterval(31)
        #expect(lock.check("2580") == .success)
    }

    @Test func delayGrowsAndIsCapped() {
        #expect(LockoutPolicy.delay(afterFailures: 4) == 0)
        #expect(LockoutPolicy.delay(afterFailures: 5) == 30)
        #expect(LockoutPolicy.delay(afterFailures: 6) == 60)
        #expect(LockoutPolicy.delay(afterFailures: 20) == 3_600)
    }

    @Test func faceIDDisabledWhenBiometrySetChanges() throws {
        let store = InMemorySecretStore()
        let before = LockService(store: store, biometry: FakeBiometry(state: Data([1])), hasher: hasher, defaults: defaults)
        try before.setPasscode("1111")
        before.isFaceIDEnabled = true
        #expect(before.canUseFaceID)

        let after = LockService(store: store, biometry: FakeBiometry(state: Data([9])), hasher: hasher, defaults: defaults)
        #expect(!after.canUseFaceID)
        #expect(after.check("1111") == .success)
        #expect(after.canUseFaceID)
    }

    @Test func removingPasscodeUnlocks() throws {
        let lock = LockService(store: InMemorySecretStore(), biometry: FakeBiometry(), hasher: hasher, defaults: defaults)
        try lock.setPasscode("1234")
        lock.lock()
        lock.removePasscode()
        #expect(!lock.isLocked)
        #expect(!lock.isPasscodeSet)
    }
}
