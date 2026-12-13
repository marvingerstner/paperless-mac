import CommonCrypto
import Foundation
import Observation

/// Optional PIN or password that has to be entered before the app shows anything.
///
/// Only a salted PBKDF2 hash is stored, in the macOS keychain. After repeated wrong
/// entries the lock screen makes the user wait, with the delay growing each time.
@Observable @MainActor
final class AppLock {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case pin
        case password

        var id: String { rawValue }
        var label: String {
            switch self {
            case .pin: "PIN"
            case .password: L("Passwort", "Password")
            }
        }
    }

    private struct Stored: Codable {
        var kind: Kind
        var salt: Data
        var hash: Data
        var rounds: UInt32
    }

    static let minPINLength = 4
    static let maxPINLength = 12
    static let minPasswordLength = 6
    private static let account = "passcode"
    private static let rounds: UInt32 = 210_000
    private static let freeAttempts = 5
    private static let failuresKey = "appLockFailedAttempts"
    private static let lockoutKey = "appLockLockedOutUntil"

    /// The kind of lock that is set up, or nil if the app is not protected.
    private(set) var kind: Kind?
    /// True while the lock screen is shown.
    private(set) var isLocked: Bool
    /// After too many wrong entries, no attempt is accepted before this time.
    private(set) var lockedOutUntil: Date?

    var isEnabled: Bool { kind != nil }

    init() {
        let stored = Self.loadStored()
        kind = stored?.kind
        isLocked = stored != nil
        let until = UserDefaults.standard.double(forKey: Self.lockoutKey)
        lockedOutUntil = until > Date().timeIntervalSince1970 ? Date(timeIntervalSince1970: until) : nil
    }

    // MARK: Setting up

    /// Returns an error text if `code` is not acceptable for `kind`, nil if it is.
    static func validationMessage(_ code: String, kind: Kind) -> String? {
        switch kind {
        case .pin:
            if code.isEmpty || !code.allSatisfy(\.isASCIIDigit) {
                return L("Die PIN darf nur aus Ziffern bestehen.", "The PIN may only contain digits.")
            }
            if code.count < minPINLength || code.count > maxPINLength {
                return L("Die PIN muss \(minPINLength) bis \(maxPINLength) Ziffern lang sein.",
                         "The PIN must have \(minPINLength) to \(maxPINLength) digits.")
            }
        case .password:
            if code.count < minPasswordLength {
                return L("Das Passwort muss mindestens \(minPasswordLength) Zeichen lang sein.",
                         "The password must be at least \(minPasswordLength) characters long.")
            }
        }
        return nil
    }

    /// Sets up the lock or replaces the current one. The app stays unlocked.
    func enable(kind: Kind, code: String) {
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        let stored = Stored(kind: kind, salt: salt, hash: Self.derive(code, salt: salt, rounds: Self.rounds),
                            rounds: Self.rounds)
        guard let data = try? JSONEncoder().encode(stored) else { return }
        Keychain.save(data.base64EncodedString(), account: Self.account, service: Keychain.lockService,
                      label: "Paperless App-Sperre")
        self.kind = kind
        isLocked = false
        resetFailures()
    }

    func disable() {
        Keychain.delete(account: Self.account, service: Keychain.lockService)
        kind = nil
        isLocked = false
        resetFailures()
    }

    // MARK: Unlocking

    /// Checks `code` without changing the lock state.
    func matches(_ code: String) -> Bool {
        guard let stored = Self.loadStored() else { return true }
        let hash = Self.derive(code, salt: stored.salt, rounds: stored.rounds)
        return Self.constantTimeEqual(hash, stored.hash)
    }

    enum UnlockResult: Equatable {
        case unlocked
        case wrong
        case lockedOut(until: Date)
    }

    func unlock(with code: String) -> UnlockResult {
        if let until = lockedOutUntil, until > Date() { return .lockedOut(until: until) }
        if matches(code) {
            isLocked = false
            resetFailures()
            return .unlocked
        }
        let failures = UserDefaults.standard.integer(forKey: Self.failuresKey) + 1
        UserDefaults.standard.set(failures, forKey: Self.failuresKey)
        if failures >= Self.freeAttempts {
            // 30 s after the 5th wrong entry, doubling with each further one, at most 15 minutes.
            let seconds = min(30 * pow(2, Double(failures - Self.freeAttempts)), 15 * 60)
            let until = Date().addingTimeInterval(seconds)
            lockedOutUntil = until
            UserDefaults.standard.set(until.timeIntervalSince1970, forKey: Self.lockoutKey)
            return .lockedOut(until: until)
        }
        return .wrong
    }

    func lock() {
        if isEnabled { isLocked = true }
    }

    private func resetFailures() {
        lockedOutUntil = nil
        UserDefaults.standard.removeObject(forKey: Self.failuresKey)
        UserDefaults.standard.removeObject(forKey: Self.lockoutKey)
    }

    // MARK: Storage and hashing

    private static func loadStored() -> Stored? {
        guard let text = Keychain.load(account: account, service: Keychain.lockService),
              let data = Data(base64Encoded: text) else { return nil }
        return try? JSONDecoder().decode(Stored.self, from: data)
    }

    private static func derive(_ code: String, salt: Data, rounds: UInt32) -> Data {
        let password = Array(code.utf8)
        var out = Data(count: Int(CC_SHA256_DIGEST_LENGTH))
        let length = out.count
        _ = out.withUnsafeMutableBytes { outBytes in
            salt.withUnsafeBytes { saltBytes in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    password.map { Int8(bitPattern: $0) }, password.count,
                    saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds,
                    outBytes.bindMemory(to: UInt8.self).baseAddress, length
                )
            }
        }
        return out
    }

    private static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        return zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}
