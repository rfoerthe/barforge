// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation
import Security

/// Why an encrypted database cannot be opened (`crypt.rs` `KeyError`). The
/// description is for the user, in the app's language.
enum DatabaseKeyError: Error, Equatable, CustomStringConvertible {
    /// There is no entry in the keychain.
    case missing
    /// The key does not fit the database.
    case wrong
    /// The keychain refused access or reported an error.
    case keychain(String)

    var description: String {
        let strings = FeatureStrings.timeTrackingEncryption(L10n.shared.language)
        switch self {
        case .missing:
            var text = strings.keyMissing
            TTSentence.append(strings.keyMissingHint, to: &text)
            return text
        case .wrong: return strings.keyWrong
        case let .keychain(message): return String(format: strings.keychainFormat, message)
        }
    }
}

/// Where the keys of the databases are kept, one per data folder. The app
/// uses the keychain, tests a store in memory.
protocol TimeTrackingKeyStore: AnyObject {
    /// Throws `DatabaseKeyError`.
    func key(for directory: URL) throws -> DatabaseKey
    /// Saves the key and replaces one that is there.
    func store(_ key: DatabaseKey, for directory: URL) throws
    /// Uses the key until the app quits, when it cannot be saved.
    func remember(_ key: DatabaseKey, for directory: URL)
    /// Removes the key; no error when there is none.
    func delete(for directory: URL) throws
}

/// The keys in the login keychain, so recording starts at login without a
/// password. Other apps only get a key after macOS asked.
final class TimeTrackingKeychain: TimeTrackingKeyStore {
    static let shared = TimeTrackingKeychain()
    static let account = "Time Tracking"

    private let service: String
    /// What this process knows already, so not every connection asks the keychain.
    private var known: [String: DatabaseKey] = [:]

    init(service: String = Bundle.main.bundleIdentifier ?? "de.foerther.barforge") {
        self.service = service
    }

    /// The plain account for the app's own data, with the path for any other
    /// folder: a test folder never replaces the key of the real data.
    private func account(for directory: URL) -> String {
        let path = directory.standardizedFileURL.path
        if path == TimeTrackingDatabase.defaultDirectory?.standardizedFileURL.path { return Self.account }
        return "\(Self.account) \(path)"
    }

    func key(for directory: URL) throws -> DatabaseKey {
        let account = account(for: directory)
        if let key = known[account] { return key }
        let key = try Self.read(service: service, account: account)
        known[account] = key
        return key
    }

    func store(_ key: DatabaseKey, for directory: URL) throws {
        let account = account(for: directory)
        let strings = FeatureStrings.timeTrackingEncryption(L10n.shared.language)
        var status = SecItemUpdate(Self.query(service, account) as CFDictionary,
                                   [kSecValueData: key.data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = Self.query(service, account)
            item[kSecValueData] = key.data
            item[kSecAttrLabel] = "\(AppInfo.name) – \(strings.keychainLabel)"
            item[kSecAttrComment] = strings.keychainComment
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw DatabaseKeyError.keychain(Self.message(status)) }
        known[account] = key
    }

    func remember(_ key: DatabaseKey, for directory: URL) {
        known[account(for: directory)] = key
    }

    func delete(for directory: URL) throws {
        let account = account(for: directory)
        known[account] = nil
        let status = SecItemDelete(Self.query(service, account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw DatabaseKeyError.keychain(Self.message(status))
        }
    }

    /// The key Tagwerk keeps for its own data. macOS asks the user first,
    /// since the entry belongs to another app.
    static func tagwerkKey() throws -> DatabaseKey {
        try read(service: "de.foerther.tagwerk", account: "Datenbank")
    }

    private static func query(_ service: String, _ account: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
    }

    private static func read(service: String, account: String) throws -> DatabaseKey {
        var request = query(service, account)
        request[kSecReturnData] = true
        request[kSecMatchLimit] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { throw DatabaseKeyError.missing }
        guard status == errSecSuccess else { throw DatabaseKeyError.keychain(message(status)) }
        guard let data = result as? Data, let key = DatabaseKey(data: data) else { throw DatabaseKeyError.wrong }
        return key
    }

    private static func message(_ status: OSStatus) -> String {
        SecCopyErrorMessageString(status, nil) as String? ?? "OSStatus \(status)"
    }
}
