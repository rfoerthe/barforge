// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

// The power history in a local SQLite database, owner-only, never part of
// a settings backup (docs/POWER-MANAGEMENT-PLAN.md §4.1, §7).
//
// Tables (times in milliseconds since 1970, UTC):
// - `events`: what the recorder saw and, from M3, what `pmset -g log` adds,
// - `assertion_spans`: who held which assertion when, from the log (M3),
// - `meta`: key → text (e.g. the time of the last log import).

enum PowerHistoryStoreError: Error, Equatable, CustomStringConvertible {
    /// The database comes from a newer version (its schema).
    case newerSchema(Int)
    /// The data folder cannot be created.
    case directory(String)

    var description: String {
        switch self {
        case let .newerSchema(version): return "The power history is from a newer version (schema \(version))."
        case let .directory(path): return "The folder \(path) cannot be created."
        }
    }
}

/// Not thread-safe: the owner uses it from one queue.
final class PowerHistoryStore {
    static let fileName = "powerhistory.db"
    static let schemaVersion = 1
    /// `PRAGMA application_id` ("BFPM").
    static let applicationID = 0x4246_504D

    /// `PrivateFileStore.containerURL/PowerManagement` (nil outside a real bundle).
    static var defaultDirectory: URL? {
        PrivateFileStore.containerURL?.appendingPathComponent("PowerManagement", isDirectory: true)
    }

    let directory: URL
    private let connection: SQLiteDatabase

    var fileURL: URL { directory.appendingPathComponent(Self.fileName) }

    /// Opens (or creates) the database in `directory`, owner-only. Only tests
    /// pass a directory of their own; the app uses `defaultDirectory`.
    init(directory: URL, container: URL? = PrivateFileStore.containerURL) throws {
        self.directory = directory
        guard PrivateFileStore.createDirectory(at: directory, container: container) else {
            throw PowerHistoryStoreError.directory(directory.path)
        }
        let url = directory.appendingPathComponent(Self.fileName)
        // SQLite gives the -wal and -shm files the mode of the database file.
        let manager = FileManager.default
        if manager.fileExists(atPath: url.path) {
            try? manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } else {
            manager.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        connection = try SQLiteDatabase(url: url)
        try connection.setBusyTimeout(seconds: 5)
        _ = try connection.text("PRAGMA journal_mode = WAL")
        try connection.execute("PRAGMA synchronous = NORMAL")
        try Self.initSchema(connection)
    }

    private static let schema = """
        CREATE TABLE IF NOT EXISTS events (
            id INTEGER PRIMARY KEY,
            at_ms INTEGER NOT NULL,
            kind TEXT NOT NULL,
            detail TEXT,
            source TEXT NOT NULL
        );
        CREATE INDEX IF NOT EXISTS events_at ON events(at_ms);
        CREATE TABLE IF NOT EXISTS assertion_spans (
            id INTEGER PRIMARY KEY,
            start_ms INTEGER NOT NULL,
            end_ms INTEGER,
            pid INTEGER,
            process TEXT NOT NULL,
            type TEXT NOT NULL,
            name TEXT,
            on_behalf_pid INTEGER,
            log_id TEXT UNIQUE
        );
        CREATE INDEX IF NOT EXISTS assertion_spans_start ON assertion_spans(start_ms);
        CREATE TABLE IF NOT EXISTS meta (
            key TEXT PRIMARY KEY,
            value TEXT
        ) WITHOUT ROWID;
        """

    static func initSchema(_ db: SQLiteDatabase) throws {
        try db.transaction {
            let version = try db.integer("PRAGMA user_version") ?? 0
            if version > schemaVersion { throw PowerHistoryStoreError.newerSchema(version) }
            try db.execute(schema)
            if version < schemaVersion { try db.execute("PRAGMA user_version = \(schemaVersion)") }
            if try db.integer("PRAGMA application_id") != applicationID {
                try db.execute("PRAGMA application_id = \(applicationID)")
            }
        }
    }

    // MARK: Events

    static func milliseconds(_ date: Date) -> Int { Int((date.timeIntervalSince1970 * 1000).rounded()) }
    static func date(_ milliseconds: Int) -> Date { Date(timeIntervalSince1970: Double(milliseconds) / 1000) }

    func append(_ events: [PMEvent]) throws {
        guard !events.isEmpty else { return }
        try connection.transaction {
            let statement = try connection.prepare(
                "INSERT INTO events (at_ms, kind, detail, source) VALUES (?1, ?2, ?3, ?4)")
            for event in events {
                try statement.bind([.int(Self.milliseconds(event.at)), .text(event.kind.rawValue),
                                    event.detail.map { .text($0) } ?? .null, .text(event.source.rawValue)])
                while try statement.step() {}
            }
        }
    }

    func append(_ event: PMEvent) throws { try append([event]) }

    /// Notes that the recorder is still running. Only the last sign of life
    /// matters, so a heartbeat right after another one moves it instead of
    /// adding a row.
    func heartbeat(at time: Date) throws {
        try connection.transaction {
            let last = try connection.query("SELECT id, kind FROM events ORDER BY id DESC LIMIT 1") {
                ($0.int(0), $0.text(1))
            }.first
            if let last, last.1 == PMEventKind.heartbeat.rawValue {
                try connection.run("UPDATE events SET at_ms = ?1 WHERE id = ?2",
                                   [.int(Self.milliseconds(time)), .int(last.0)])
            } else {
                try connection.run("INSERT INTO events (at_ms, kind, detail, source) VALUES (?1, ?2, NULL, ?3)",
                                   [.int(Self.milliseconds(time)), .text(PMEventKind.heartbeat.rawValue),
                                    .text(PMEventSource.recorder.rawValue)])
            }
        }
    }

    /// The most recent event (by the order it was written).
    func lastEvent() throws -> PMEvent? {
        try events("SELECT at_ms, kind, detail, source FROM events ORDER BY id DESC LIMIT 1").first
    }

    /// What `PMTimeline.lanes` needs for `[from, to)`: the events from the
    /// latest anchor at or before `from` (or from the beginning) up to `to`.
    func events(from: Date, to: Date) throws -> [PMEvent] {
        let anchors = PMEvent.anchorKinds.map { "'\($0.rawValue)'" }.sorted().joined(separator: ", ")
        return try events("""
            SELECT at_ms, kind, detail, source FROM events
            WHERE at_ms >= COALESCE((SELECT MAX(at_ms) FROM events WHERE at_ms <= ?1 AND kind IN (\(anchors))), 0)
              AND at_ms < ?2
            ORDER BY at_ms, id
            """, [.int(Self.milliseconds(from)), .int(Self.milliseconds(to))])
    }

    /// Removes `kind` events after `time`; returns how many.
    @discardableResult
    func deleteEvents(kind: PMEventKind, after time: Date) throws -> Int {
        try connection.run("DELETE FROM events WHERE kind = ?1 AND at_ms > ?2",
                           [.text(kind.rawValue), .int(Self.milliseconds(time))])
        return try connection.integer("SELECT changes()") ?? 0
    }

    /// Deletes everything before `cutoff`.
    func prune(before cutoff: Date) throws {
        let ms = Self.milliseconds(cutoff)
        try connection.transaction {
            try connection.run("DELETE FROM events WHERE at_ms < ?1", [.int(ms)])
            try connection.run("DELETE FROM assertion_spans WHERE COALESCE(end_ms, start_ms) < ?1", [.int(ms)])
        }
    }

    /// Deletes the whole history.
    func clear() throws {
        try connection.transaction {
            try connection.execute("DELETE FROM events; DELETE FROM assertion_spans; DELETE FROM meta;")
        }
    }

    func count() throws -> Int {
        try connection.integer("SELECT count(*) FROM events") ?? 0
    }

    // MARK: Meta

    func meta(_ key: String) throws -> String? {
        try connection.text("SELECT value FROM meta WHERE key = ?1", [.text(key)])
    }

    func setMeta(_ key: String, _ value: String?) throws {
        if let value {
            try connection.run("INSERT INTO meta (key, value) VALUES (?1, ?2) ON CONFLICT(key) DO UPDATE SET value = ?2",
                               [.text(key), .text(value)])
        } else {
            try connection.run("DELETE FROM meta WHERE key = ?1", [.text(key)])
        }
    }

    private func events(_ sql: String, _ values: [SQLiteValue] = []) throws -> [PMEvent] {
        try connection.query(sql, values) { row in
            (row.int(0), row.text(1), row.optionalText(2), row.text(3))
        }.compactMap { at, kind, detail, source in
            // A kind or source a newer version wrote is skipped, not fatal.
            guard let kind = PMEventKind(rawValue: kind), let source = PMEventSource(rawValue: source) else { return nil }
            return PMEvent(at: Self.date(at), kind: kind, detail: detail, source: source)
        }
    }
}
