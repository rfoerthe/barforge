// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Optional encryption of the Time Tracking database and its backups with
/// SQLCipher (port of Tagwerk's `crypt.rs`).
///
/// - Key: 32 random bytes in the keychain (`TimeTrackingKeychain`), shown to
///   the user as the recovery key.
/// - State: a plain SQLite file starts with a fixed header, an encrypted one
///   with random bytes. There is no preference for it.
/// - Switching: SQLCipher cannot convert a file in place. `convertFile` writes
///   a new file next to it, checks it and then replaces the old one. Nobody
///   else may have the database open meanwhile. Tagwerk restarts for this;
///   here the service closes its only connection and opens it again.
///
/// The daily backups (`VACUUM INTO`) of an encrypted database are encrypted
/// with the same key without further ado.
enum TimeTrackingEncryption {
    enum Failure: Error, Equatable, CustomStringConvertible {
        /// Another program has the database open.
        case inUse
        /// The new file did not pass its check.
        case damaged(String)
        /// macOS gave no random bytes for a key.
        case noRandomBytes
        /// The key could not be saved in the keychain.
        case keyNotStored(String)
        /// Everything is decrypted, but the key is still in the keychain.
        case keyNotDeleted(String)

        var description: String {
            let strings = FeatureStrings.timeTrackingEncryption(L10n.shared.language)
            switch self {
            case .inUse: return strings.databaseInUse
            case let .damaged(message): return String(format: strings.checkFailedFormat, message)
            case .noRandomBytes: return strings.keyNotCreated
            case let .keyNotStored(message): return String(format: strings.keyNotStoredFormat, message)
            case let .keyNotDeleted(message): return String(format: strings.keyNotDeletedFormat, message)
            }
        }
    }

    /// What a conversion did.
    struct Report {
        /// `true`: encrypted, `false`: decrypted.
        var encrypted: Bool
        /// Converted backups.
        var backups = 0
        /// Backups that could not be converted, with the reason.
        var failed: [(file: URL, reason: String)] = []

        func title(_ s: TimeTrackingEncryptionStrings) -> String { encrypted ? s.encryptedTitle : s.decryptedTitle }

        /// Text of the message afterwards.
        func text(_ s: TimeTrackingEncryptionStrings) -> String {
            var text = encrypted ? s.encryptedInfo : failed.isEmpty ? s.decryptedInfo : s.decryptedPartlyInfo
            if backups > 0 { text += "\n\n" + String(format: s.backupsConvertedFormat, backups) }
            if !failed.isEmpty {
                let list = failed.map { "\($0.file.lastPathComponent): \($0.reason)" }.joined(separator: "\n")
                text += "\n\n" + String(format: s.notConvertedFormat, list)
            }
            return text
        }
    }

    private static let header = Data("SQLite format 3\0".utf8)
    /// The new version of a file while it is being written.
    static let conversionSuffix = ".conversion"

    /// Is `url` an encrypted database? A missing or empty file (a new
    /// database) counts as not encrypted (`is_encrypted`).
    static func isEncrypted(_ url: URL) throws -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let head = try file.read(upToCount: header.count), !head.isEmpty else { return false }
        return head != header
    }

    /// Does `key` open the encrypted file `url`?
    static func fits(_ key: DatabaseKey, _ url: URL) -> Bool {
        (try? SQLiteDatabase(url: url, create: false, key: key)) != nil
    }

    // MARK: Switching

    /// The key to encrypt with: one from an earlier round stays, since backups
    /// that could not be decrypted then still need it.
    static func keyForEncrypting(_ directory: URL, keys: TimeTrackingKeyStore) throws -> DatabaseKey {
        do {
            return try keys.key(for: directory)
        } catch let error as DatabaseKeyError where error == .missing || error == .wrong {
            // None yet, or the entry holds something that is no key at all.
            guard let key = DatabaseKey.generate() else { throw Failure.noRandomBytes }
            return key
        }
    }

    /// Encrypts the database in `directory` and its backups. The key is safe
    /// in the keychain before anything changes.
    static func encrypt(_ directory: URL, key: DatabaseKey, keys: TimeTrackingKeyStore) throws -> Report {
        do {
            try keys.store(key, for: directory)
        } catch {
            throw Failure.keyNotStored(String(describing: error))
        }
        return try convertDirectory(directory, from: nil, to: key)
    }

    /// Writes the database in `directory` and its backups back without
    /// encryption and removes the key, unless a backup still needs it.
    static func decrypt(_ directory: URL, keys: TimeTrackingKeyStore) throws -> Report {
        let key: DatabaseKey
        do {
            key = try keys.key(for: directory)
        } catch DatabaseKeyError.missing {
            if try isEncrypted(databaseURL(directory)) { throw DatabaseKeyError.missing }
            // Not encrypted and no key any more: nothing to do.
            return Report(encrypted: false)
        }
        let report = try convertDirectory(directory, from: key, to: nil)
        if report.failed.isEmpty {
            do {
                try keys.delete(for: directory)
            } catch {
                throw Failure.keyNotDeleted(String(describing: error))
            }
        }
        return report
    }

    private static func databaseURL(_ directory: URL) -> URL {
        directory.appendingPathComponent(TimeTrackingDatabase.fileName)
    }

    /// Converts the database in `directory` and its backups. When the database
    /// itself cannot be converted everything stays as it was; backups that
    /// fail are in the report (`convert_dir`).
    static func convertDirectory(_ directory: URL, from: DatabaseKey?, to: DatabaseKey?) throws -> Report {
        let database = databaseURL(directory)
        if FileManager.default.fileExists(atPath: database.path), try isEncrypted(database) == (from != nil) {
            try convertFile(database, from: from, to: to)
        }
        var report = Report(encrypted: to != nil)
        let folder = directory.appendingPathComponent(TimeTrackingDatabase.backupFolder, isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names.filter({ $0.hasSuffix(".db") }).sorted() {
            let url = folder.appendingPathComponent(name)
            do {
                // Already as wanted.
                if try isEncrypted(url) != (from != nil) { continue }
                try convertFile(url, from: from, to: to)
                report.backups += 1
            } catch {
                report.failed.append((url, String(describing: error)))
            }
        }
        return report
    }

    /// Encrypts or decrypts one file: `from` is its key now (`nil`: none), `to`
    /// the one it gets. The new version is written next to it and checked
    /// (integrity, the same rows in every table) and only then replaces the old
    /// one; after an error the old one is unchanged (`convert_file`).
    static func convertFile(_ url: URL, from: DatabaseKey?, to: DatabaseKey?) throws {
        let copy = URL(fileURLWithPath: url.path + conversionSuffix)
        do {
            let content = try write(url, to: copy, from: from, to: to)
            // Closing the last connection deletes the journal. If it is still
            // there another program has the database open and would go on
            // writing to the old file.
            if FileManager.default.fileExists(atPath: url.path + "-wal") { throw Failure.inUse }
            try check(copy, key: to, against: content)
            guard rename(copy.path, url.path) == 0 else { throw Failure.damaged(String(cString: strerror(errno))) }
        } catch {
            removeFile(copy)
            throw error
        }
        // Empty if they are still there at all, but they belong to the old version.
        for suffix in ["-wal", "-shm"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
    }

    /// Removes a conversion file with what SQLite may have left next to it.
    static func removeFile(_ url: URL) {
        for suffix in ["", "-wal", "-shm", "-journal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
    }

    private struct Content: Equatable {
        var version: Int
        var applicationID: Int
        var rows: [String: Int]
    }

    private static func content(_ db: SQLiteDatabase, schema: String = "main") throws -> Content {
        let tables = try db.query("""
            SELECT name FROM \(schema).sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite\\_%' ESCAPE '\\'
            """) { $0.text(0) }
        var rows: [String: Int] = [:]
        for table in tables {
            let quoted = table.replacingOccurrences(of: "\"", with: "\"\"")
            rows[table] = try db.integer("SELECT count(*) FROM \(schema).\"\(quoted)\"") ?? 0
        }
        return Content(version: try db.integer("PRAGMA \(schema).user_version") ?? 0,
                       applicationID: try db.integer("PRAGMA \(schema).application_id") ?? 0, rows: rows)
    }

    /// Writes `url` as a new file `copy` and closes both again.
    private static func write(_ url: URL, to copy: URL, from: DatabaseKey?, to: DatabaseKey?) throws -> Content {
        let db = try SQLiteDatabase(url: url, create: false, key: from)
        // Everything from the journal into the file: a journal left over must
        // never be read along with the new file.
        if try db.text("PRAGMA journal_mode") == "wal" { _ = try db.text("PRAGMA wal_checkpoint(TRUNCATE)") }
        return try export(db, to: copy, key: to)
    }

    /// Writes everything in `db` to the new file `copy`, with `key` or plain.
    @discardableResult
    private static func export(_ db: SQLiteDatabase, to copy: URL, key: DatabaseKey?) throws -> Content {
        removeFile(copy)
        // Owner-only from the start.
        FileManager.default.createFile(atPath: copy.path, contents: nil, attributes: [.posixPermissions: 0o600])
        let original = try content(db)
        try db.run("ATTACH DATABASE ?1 AS conversion KEY ?2", [.text(copy.path), .text(key?.cipherText ?? "")])
        _ = try db.text("SELECT sqlcipher_export('conversion')")
        // `sqlcipher_export` takes neither of them along.
        try db.execute("PRAGMA conversion.user_version = \(original.version)")
        try db.execute("PRAGMA conversion.application_id = \(original.applicationID)")
        try db.execute("DETACH DATABASE conversion")
        return original
    }

    /// Reads the new file with its key and compares it with the original.
    private static func check(_ copy: URL, key: DatabaseKey?, against original: Content) throws {
        let db = try SQLiteDatabase(url: copy, create: false, key: key)
        let integrity = try db.text("PRAGMA integrity_check") ?? ""
        guard integrity == "ok" else { throw Failure.damaged(integrity) }
        let copied = try content(db)
        guard copied == original else { throw Failure.damaged("\(copied) ≠ \(original)") }
    }

    // MARK: Copying between databases

    /// Replaces the content of `target` (with `targetKey`) with `source` (with
    /// `sourceKey`). SQLite's online backup only works when both are plain or
    /// both encrypted; otherwise the data go through a copy in `folder`.
    static func restore(_ target: SQLiteDatabase, key targetKey: DatabaseKey?, from source: SQLiteDatabase,
                        key sourceKey: DatabaseKey?, through folder: URL) throws {
        if targetKey == nil && sourceKey == nil { return try target.restore(from: source) }
        let copy = folder.appendingPathComponent("takeover\(conversionSuffix)")
        defer { removeFile(copy) }
        try export(source, to: copy, key: targetKey)
        try target.restore(from: SQLiteDatabase(url: copy, create: false, key: targetKey))
    }
}
