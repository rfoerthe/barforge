// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation
import Security

/// The optional encryption: the tests of Tagwerk's `crypt.rs`, the one of
/// `store.rs` for an encrypted database, and taking over an encrypted Tagwerk
/// database. None of them touches the keychain.
enum TimeTrackingEncryptionTests {
    private typealias Store = TimeTrackingStoreTests
    private typealias Crypt = TimeTrackingEncryption

    static func run(_ suite: TestSuite) {
        recoveryTextRoundTrip(suite)
        detectsEncryptionByHeader(suite)
        convertFileBothWaysKeepsDataAndIDs(suite)
        convertFileWithWrongKeyLeavesFileAlone(suite)
        convertRefusesWhileAnotherConnectionIsOpen(suite)
        convertDirectoryIncludesBackups(suite)
        encryptAndDecryptKeepTheKeyInStep(suite)
        encryptedDatabaseAndItsBackups(suite)
        keyThatCannotBeStoredEncryptsNothing(suite)
        takeOverAllCombinations(suite)
        takeOverNeedsTheKey(suite)
        readsTagwerksFormat(suite)
        texts(suite)
    }

    /// A key store in memory, in place of the keychain.
    final class MemoryKeys: TimeTrackingKeyStore {
        var keys: [String: DatabaseKey] = [:]
        var refuses = false

        func key(for directory: URL) throws -> DatabaseKey {
            guard let key = keys[directory.path] else { throw DatabaseKeyError.missing }
            return key
        }

        func store(_ key: DatabaseKey, for directory: URL) throws {
            if refuses { throw DatabaseKeyError.keychain("refused") }
            keys[directory.path] = key
        }

        func remember(_ key: DatabaseKey, for directory: URL) { keys[directory.path] = key }
        func delete(for directory: URL) throws { keys[directory.path] = nil }
    }

    private static func newKey() -> DatabaseKey { DatabaseKey.generate()! }

    private static func sample(_ url: URL, _ key: DatabaseKey?, wal: Bool) throws {
        let db = try SQLiteDatabase(url: url, key: key)
        if wal { _ = try db.text("PRAGMA journal_mode = WAL") }
        try db.execute("""
            CREATE TABLE periods (date TEXT, idx INTEGER, PRIMARY KEY (date, idx)) WITHOUT ROWID;
            INSERT INTO periods VALUES ('2026-11-17', 0), ('2026-11-17', 1), ('2026-11-18', 0);
            PRAGMA user_version = 3; PRAGMA application_id = 42;
            """)
    }

    /// Rows, `user_version` and `application_id`.
    private static func content(_ url: URL, _ key: DatabaseKey?) throws -> [Int?] {
        let db = try SQLiteDatabase(url: url, create: false, key: key)
        return [try db.integer("SELECT count(*) FROM periods"), try db.integer("PRAGMA user_version"),
                try db.integer("PRAGMA application_id")]
    }

    private static func exists(_ url: URL, _ suffix: String) -> Bool {
        FileManager.default.fileExists(atPath: url.path + suffix)
    }

    private static func mode(_ url: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.posixPermissions] as? Int
    }

    /// Runs `body`, which must throw, and returns its error.
    private static func failure(_ body: () throws -> Void) -> Error? {
        do { try body() } catch { return error }
        return nil
    }

    // MARK: crypt.rs

    private static func recoveryTextRoundTrip(_ suite: TestSuite) {
        let key = newKey()
        let text = key.recoveryText
        suite.expect(text.count == 8 * 8 + 7 && text.split(separator: "-").count == 8, "eight groups of eight")
        suite.expect(DatabaseKey(recoveryText: text) == key, "the recovery key reads back")
        let sloppy = " " + text.lowercased().replacingOccurrences(of: "-", with: " ") + "\r\n"
        suite.expect(DatabaseKey(recoveryText: sloppy) == key, "case, spaces and line breaks do not matter")
        suite.expect(DatabaseKey(recoveryText: "1234") == nil, "too short")
        suite.expect(DatabaseKey(recoveryText: String(repeating: "Z", count: 64)) == nil, "no hex digits")
        suite.expect(DatabaseKey(recoveryText: String(repeating: "é", count: 32)) == nil, "no ASCII")
        suite.expect(DatabaseKey(data: key.data) == key && DatabaseKey(data: key.data.dropLast()) == nil,
                     "the keychain's bytes make the same key, only all 32")
        suite.expect(newKey() != newKey(), "every key is random")
        suite.expect("\(key)" == "DatabaseKey(…)" && String(reflecting: key) == "DatabaseKey(…)"
                     && !"\(Optional(key) as Any)".contains(text.prefix(8)), "a key never prints itself")
    }

    private static func detectsEncryptionByHeader(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-header") { dir in
            let plain = dir.appendingPathComponent("plain.db")
            let encrypted = dir.appendingPathComponent("enc.db")
            suite.expect(try !Crypt.isEncrypted(plain), "a missing file")
            try Data().write(to: plain)
            suite.expect(try !Crypt.isEncrypted(plain), "an empty file")
            try FileManager.default.removeItem(at: plain)
            try sample(plain, nil, wal: false)
            let key = newKey()
            try sample(encrypted, key, wal: false)
            suite.expect(try !Crypt.isEncrypted(plain) && Crypt.isEncrypted(encrypted), "the header tells")
            suite.expect(Crypt.fits(key, encrypted) && !Crypt.fits(newKey(), encrypted), "only its key fits")
            let wrong = failure { _ = try SQLiteDatabase(url: encrypted, create: false, key: newKey()) }
            suite.expect(wrong as? DatabaseKeyError == .wrong, "a wrong key is named: \(String(describing: wrong))")
            let none = failure {
                _ = try SQLiteDatabase(url: encrypted, create: false).integer("SELECT count(*) FROM periods")
            }
            suite.expect(none is SQLiteError, "without a key nothing can be read")
        }
    }

    private static func convertFileBothWaysKeepsDataAndIDs(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-both-ways") { dir in
            let url = dir.appendingPathComponent(TimeTrackingDatabase.fileName)
            try sample(url, nil, wal: true)
            let key = newKey()
            try Crypt.convertFile(url, from: nil, to: key)
            suite.expect(try Crypt.isEncrypted(url), "encrypted")
            suite.expect(!exists(url, "-wal") && !exists(url, "-shm") && !exists(url, Crypt.conversionSuffix),
                         "nothing is left next to it")
            suite.expect(mode(url) == 0o600, "the new file is owner-only")
            suite.expect(try content(url, key) == [3, 3, 42], "data and ids stay")
            suite.expect(try Data(contentsOf: url).range(of: Data("2026-11-17".utf8)) == nil, "no plain text in the file")
            try Crypt.convertFile(url, from: key, to: nil)
            suite.expect(try !Crypt.isEncrypted(url) && content(url, nil) == [3, 3, 42], "and back again")
            suite.expect(mode(url) == 0o600, "the plain file is owner-only too")
        }
    }

    private static func convertFileWithWrongKeyLeavesFileAlone(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-wrong-key") { dir in
            let url = dir.appendingPathComponent(TimeTrackingDatabase.fileName)
            try sample(url, newKey(), wal: false)
            let before = try Data(contentsOf: url)
            let error = failure { try Crypt.convertFile(url, from: newKey(), to: nil) }
            suite.expect(error as? DatabaseKeyError == .wrong, "\(String(describing: error))")
            suite.expect(try Data(contentsOf: url) == before && !exists(url, Crypt.conversionSuffix),
                         "the file is unchanged")
        }
    }

    private static func convertRefusesWhileAnotherConnectionIsOpen(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-busy") { dir in
            let url = dir.appendingPathComponent(TimeTrackingDatabase.fileName)
            try sample(url, nil, wal: true)
            let other = try SQLiteDatabase(url: url)
            suite.expect(try other.integer("SELECT count(*) FROM periods") == 3, "another program reads")
            let error = failure { try Crypt.convertFile(url, from: nil, to: newKey()) }
            suite.expect(error as? Crypt.Failure == .inUse, "\(String(describing: error))")
            suite.expect(try !Crypt.isEncrypted(url) && !exists(url, Crypt.conversionSuffix), "nothing changed")
            suite.expect(try other.integer("SELECT count(*) FROM periods") == 3, "and the other program reads on")
        }
    }

    /// `convert_dir_includes_backups_and_names_leftovers`, without the Markdown
    /// files of old Tagwerk versions, which Barforge never had.
    private static func convertDirectoryIncludesBackups(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-dir") { dir in
            let backups = dir.appendingPathComponent(TimeTrackingDatabase.backupFolder, isDirectory: true)
            try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
            let files = [dir.appendingPathComponent(TimeTrackingDatabase.fileName),
                         backups.appendingPathComponent("timetracking-2026-11-17.db"),
                         backups.appendingPathComponent("timetracking-2026-11-18.db")]
            for (i, file) in files.enumerated() { try sample(file, nil, wal: i == 0) }
            let broken = backups.appendingPathComponent("broken.db")
            let brokenBytes = Data("SQLite format 3\0broken".utf8)
            try brokenBytes.write(to: broken)

            let key = newKey()
            let report = try Crypt.convertDirectory(dir, from: nil, to: key)
            suite.expect(report.encrypted && report.backups == 2 && report.failed.map(\.file.lastPathComponent) == ["broken.db"],
                         "both backups, the broken one is named: \(report)")
            let text = report.text(.enUS)
            suite.expect(text.contains("Backups converted: 2.") && text.contains("broken.db"), text)
            suite.expect(try Data(contentsOf: broken) == brokenBytes, "the broken file stays as it is")
            for file in files {
                suite.expect(try Crypt.isEncrypted(file) && content(file, key) == [3, 3, 42], file.lastPathComponent)
            }

            let back = try Crypt.convertDirectory(dir, from: key, to: nil)
            suite.expect(!back.encrypted && back.backups == 2 && back.failed.isEmpty, "back again: \(back)")
            for file in files {
                suite.expect(try !Crypt.isEncrypted(file) && content(file, nil) == [3, 3, 42], file.lastPathComponent)
            }
        }
    }

    /// In place of `pending_switch_uses_known_key_and_runs_once`: Barforge
    /// converts at once. The key comes first and goes last, and stays while a
    /// backup needs it.
    private static func encryptAndDecryptKeepTheKeyInStep(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-switch") { dir in
            let keys = MemoryKeys()
            let file = dir.appendingPathComponent(TimeTrackingDatabase.fileName)
            let backups = dir.appendingPathComponent(TimeTrackingDatabase.backupFolder, isDirectory: true)
            try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
            try sample(file, nil, wal: true)

            let key = try Crypt.keyForEncrypting(dir, keys: keys)
            suite.expect(keys.keys.isEmpty, "showing the key saves nothing")
            suite.expect(try Crypt.encrypt(dir, key: key, keys: keys).encrypted && Crypt.isEncrypted(file), "encrypted")
            suite.expect(keys.keys[dir.path] == key, "the key is in the keychain")
            suite.expect(try Crypt.encrypt(dir, key: key, keys: keys).failed.isEmpty && content(file, key) == [3, 3, 42],
                         "encrypting twice changes nothing")

            // A backup with another key cannot be decrypted: the key stays.
            let foreign = backups.appendingPathComponent("timetracking-2026-01-01.db")
            try sample(foreign, newKey(), wal: false)
            let partly = try Crypt.decrypt(dir, keys: keys)
            suite.expect(try partly.failed.count == 1 && !Crypt.isEncrypted(file), "the database is decrypted")
            suite.expect(keys.keys[dir.path] == key, "a backup still needs the key")
            suite.expect(partly.text(.enUS).hasPrefix(TimeTrackingEncryptionStrings.enUS.decryptedPartlyInfo),
                         partly.text(.enUS))
            suite.expect(try Crypt.keyForEncrypting(dir, keys: keys) == key, "the next round uses the same key")

            try FileManager.default.removeItem(at: foreign)
            suite.expect(try Crypt.decrypt(dir, keys: keys).failed.isEmpty && keys.keys.isEmpty, "now the key goes")
            suite.expect(try !Crypt.decrypt(dir, keys: keys).encrypted && content(file, nil) == [3, 3, 42],
                         "decrypting twice changes nothing")

            // Encrypted without a key: nothing can be decrypted, and it says so.
            try Crypt.convertFile(file, from: nil, to: newKey())
            let error = failure { _ = try Crypt.decrypt(dir, keys: keys) }
            suite.expect(error as? DatabaseKeyError == .missing, "\(String(describing: error))")
        }
    }

    private static func keyThatCannotBeStoredEncryptsNothing(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-keychain-refuses") { dir in
            let keys = MemoryKeys()
            keys.refuses = true
            let file = dir.appendingPathComponent(TimeTrackingDatabase.fileName)
            try sample(file, nil, wal: true)
            let error = failure { _ = try Crypt.encrypt(dir, key: newKey(), keys: keys) }
            guard case .keyNotStored = error as? Crypt.Failure else {
                return suite.expect(false, "\(String(describing: error))")
            }
            suite.expect(try !Crypt.isEncrypted(file) && content(file, nil) == [3, 3, 42], "nothing is encrypted")
        }
    }

    // MARK: store.rs

    private static func encryptedDatabaseAndItsBackups(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-store") { dir in
            let keys = MemoryKeys()
            let days = Store.sampleDays()
            func open() throws -> TimeTrackingDatabase {
                try TimeTrackingDatabase(directory: dir, container: dir, keys: keys)
            }
            try open().saveDays([days[0]], removed: [], now: Store.now())
            let key = newKey()
            _ = try Crypt.convertDirectory(dir, from: nil, to: key)
            // Without its key it does not open and says why …
            let missing = failure { _ = try open() }
            suite.expect(missing as? DatabaseKeyError == .missing, "\(String(describing: missing))")
            keys.remember(newKey(), for: dir)
            let wrong = failure { _ = try open() }
            suite.expect(wrong as? DatabaseKeyError == .wrong, "\(String(describing: wrong))")
            // … with it everything works as usual.
            keys.remember(key, for: dir)
            let db = try open()
            suite.expect(try db.key == key && db.load() == [days[0]], "the day is there")
            try db.saveDays([days[1]], removed: [], now: Store.now())
            suite.expect(try open().load() == days, "and the next one")
            // The daily backup is encrypted with the same key.
            let backup = db.backupDirectory.appendingPathComponent("timetracking-\(Store.now().date.iso).db")
            suite.expect(try Crypt.isEncrypted(backup) && Crypt.fits(key, backup) && mode(backup) == 0o600,
                         "the daily backup is encrypted with the same key")
        }
    }

    // MARK: Taking over

    /// Tagwerk's database plain or encrypted, into Barforge's plain or encrypted.
    private static func takeOverAllCombinations(_ suite: TestSuite) {
        for (sourceEncrypted, targetEncrypted) in [(false, false), (false, true), (true, false), (true, true)] {
            let name = "takeover-\(sourceEncrypted ? "encrypted" : "plain")-into-\(targetEncrypted ? "encrypted" : "plain")"
            Store.withDirectory(suite, name) { dir in
                try Store.withDefaults { defaults in
                    let source = dir.appendingPathComponent("tagwerk", isDirectory: true)
                    let target = dir.appendingPathComponent("barforge", isDirectory: true)
                    let keys = MemoryKeys()
                    let days = Store.sampleDays()
                    try TimeTrackingDatabase(directory: source, container: dir, keys: keys)
                        .saveDays(days, removed: [], now: Store.now())
                    try TimeTrackingDatabase(directory: target, container: dir, keys: keys)
                        .saveDays([days[1]], removed: [], now: Store.now())
                    let sourceKey = sourceEncrypted ? newKey() : nil
                    if let sourceKey { _ = try Crypt.convertDirectory(source, from: nil, to: sourceKey) }
                    if targetEncrypted { _ = try Crypt.encrypt(target, key: newKey(), keys: keys) }

                    let file = source.appendingPathComponent(TimeTrackingDatabase.fileName)
                    let before = try Data(contentsOf: file)
                    do {
                        let db = try TimeTrackingDatabase(directory: target, container: dir, keys: keys)
                        let result = try TimeTrackingTagwerkImport.takeOver(from: file, key: sourceKey, into: db,
                                                                            defaults: defaults, now: Store.now())
                        suite.expect(result.days == days.count && result.lostEncryption == (sourceEncrypted && !targetEncrypted),
                                     "\(name): \(result)")
                        suite.expect(try result.backup.map(Crypt.isEncrypted) == targetEncrypted,
                                     "\(name): the backup is like the database")
                        suite.expect(try db.load() == days, "\(name): the days are there")
                        try db.editDay(days[1].date, now: Store.now()) { $0.end = 10 * 3600 }
                    }
                    let again = try TimeTrackingDatabase(directory: target, container: dir, keys: keys)
                    suite.expect(try Crypt.isEncrypted(again.fileURL) == targetEncrypted && again.load().count == days.count
                                 && again.load()[1].end == 10 * 3600, "\(name): and after opening it again")
                    suite.expect(try again.connection.text("PRAGMA integrity_check") == "ok", "\(name): intact")
                    suite.expect(try Data(contentsOf: file) == before, "\(name): Tagwerk's file is unchanged")
                    let left = try FileManager.default.contentsOfDirectory(atPath: target.path)
                        .filter { $0.contains(Crypt.conversionSuffix) }
                    suite.expect(left.isEmpty, "\(name): no copy is left behind: \(left)")
                }
            }
        }
    }

    private static func takeOverNeedsTheKey(_ suite: TestSuite) {
        Store.withDirectory(suite, "takeover-key") { dir in
            try Store.withDefaults { defaults in
                let source = dir.appendingPathComponent("tagwerk.db")
                try sample(source, newKey(), wal: false)
                let db = try Store.open(dir.appendingPathComponent("barforge", isDirectory: true))
                for (key, expected) in [(nil, DatabaseKeyError.missing), (newKey(), .wrong)] {
                    let error = failure {
                        _ = try TimeTrackingTagwerkImport.takeOver(from: source, key: key, into: db,
                                                                   defaults: defaults, now: Store.now())
                    }
                    suite.expect(error as? TimeTrackingTagwerkImport.Failure == .needsKey(expected),
                                 "\(String(describing: error))")
                }
                suite.expect(try db.load().isEmpty, "nothing changed")
            }
        }
    }

    /// SQLCipher 4's format with a raw key, as Tagwerk writes it: 4096-byte
    /// pages, AES-256 and HMAC-SHA512. Other settings could not read its files.
    private static func readsTagwerksFormat(_ suite: TestSuite) {
        Store.withDirectory(suite, "crypt-format") { dir in
            let url = dir.appendingPathComponent("format.db")
            try sample(url, newKey(), wal: false)
            let key = newKey()
            let other = dir.appendingPathComponent("other.db")
            try sample(other, key, wal: false)
            let db = try SQLiteDatabase(url: other, create: false, key: key)
            suite.expect(try db.text("PRAGMA cipher_version")?.hasPrefix("4.") == true, "SQLCipher 4")
            suite.expect(try db.text("PRAGMA cipher_provider") == "commoncrypto", "with Apple's CommonCrypto")
            suite.expect(try db.text("PRAGMA cipher_page_size") == "4096"
                         && db.text("PRAGMA cipher_hmac_algorithm") == "HMAC_SHA512", "with the default settings")
            // A changed page is noticed.
            var bytes = try Data(contentsOf: url)
            bytes[bytes.count - 2000] ^= 0xFF
            try bytes.write(to: url)
            suite.expect(failure { _ = try content(url, nil) } != nil, "a changed file does not read")
        }
    }

    // MARK: Texts

    private static func texts(_ suite: TestSuite) {
        let english = TimeTrackingEncryptionStrings.enUS
        for language in AppLanguage.allCases {
            let text = FeatureStrings.timeTrackingEncryption(language)
            for child in Mirror(reflecting: text).children {
                let value = child.value as? String ?? ""
                suite.expect(!value.isEmpty && !value.contains("\u{2014}") && !value.contains("..."),
                             "\(language.rawValue) \(child.label ?? "")")
            }
            if language != .enUS {
                suite.expect(text.toggle != english.toggle && text.encryptInfo != english.encryptInfo
                             && text.keyMissing != english.keyMissing && text.takeOverKeyInfo != english.takeOverKeyInfo,
                             "\(language.rawValue) translates the encryption")
            }
        }
        var partly = TimeTrackingEncryption.Report(encrypted: false)
        suite.expect(partly.title(.de) == "Verschlüsselung aufgehoben"
                     && partly.text(.de) == TimeTrackingEncryptionStrings.de.decryptedInfo, partly.text(.de))
        partly.backups = 1
        suite.expect(partly.text(.de).hasSuffix("\n\nUmgestellte Backups: 1."), partly.text(.de))
    }
}
