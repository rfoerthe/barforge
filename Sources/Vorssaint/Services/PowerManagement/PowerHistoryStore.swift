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
        try connection.transaction { try insert(events) }
    }

    /// Inside a transaction the caller holds.
    private func insert(_ events: [PMEvent]) throws {
        guard !events.isEmpty else { return }
        let statement = try connection.prepare(
            "INSERT INTO events (at_ms, kind, detail, source) VALUES (?1, ?2, ?3, ?4)")
        for event in events {
            try statement.bind([.int(Self.milliseconds(event.at)), .text(event.kind.rawValue),
                                event.detail.map { .text($0) } ?? .null, .text(event.source.rawValue)])
            while try statement.step() {}
        }
    }

    func append(_ event: PMEvent) throws { try append([event]) }

    /// Notes that the recorder is still running. Beats without a gap share
    /// one row: a heartbeat right after another one moves it and keeps when
    /// the run began, so the timeline still knows Barforge was alive all
    /// along. After a gap longer than `PMTimeline.maxSilence` (a hang, or a
    /// clock set back) a new run begins, and the gap stays visible.
    func heartbeat(at time: Date) throws {
        let now = Self.milliseconds(time)
        try connection.transaction {
            let last = try connection.query("SELECT id, kind, at_ms, detail FROM events ORDER BY id DESC LIMIT 1") {
                (id: $0.int(0), kind: $0.text(1), at: $0.int(2), since: $0.optionalText(3))
            }.first
            let maxSilence = Int(PMTimeline.maxSilence * 1000)
            if let last, last.kind == PMEventKind.heartbeat.rawValue, now >= last.at, now - last.at <= maxSilence {
                // A row from before runs were kept began its run at its own beat.
                let since = last.since.flatMap { Int($0) } ?? last.at
                try connection.run("UPDATE events SET at_ms = ?1, detail = ?2 WHERE id = ?3",
                                   [.int(now), .text(String(since)), .int(last.id)])
            } else {
                try connection.run("INSERT INTO events (at_ms, kind, detail, source) VALUES (?1, ?2, ?3, ?4)",
                                   [.int(now), .text(PMEventKind.heartbeat.rawValue), .text(String(now)),
                                    .text(PMEventSource.recorder.rawValue)])
            }
        }
    }

    /// The most recent event (by the order it was written).
    func lastEvent() throws -> PMEvent? {
        try events("SELECT at_ms, kind, detail, source FROM events ORDER BY id DESC LIMIT 1").first
    }

    /// What `PMTimeline.lanes` needs for `[from, to)`: the events from the
    /// latest anchor at or before `from` (or from the beginning) up to `to`,
    /// and a run of heartbeats that began before `to` and beats on after it.
    func events(from: Date, to: Date) throws -> [PMEvent] {
        let anchors = PMEvent.anchorKinds.map { "'\($0.rawValue)'" }.sorted().joined(separator: ", ")
        return try events("""
            SELECT at_ms, kind, detail, source FROM events
            WHERE at_ms >= COALESCE((SELECT MAX(at_ms) FROM events WHERE at_ms <= ?1 AND kind IN (\(anchors))), 0)
              AND (at_ms < ?2 OR (kind = '\(PMEventKind.heartbeat.rawValue)' AND CAST(detail AS INTEGER) < ?2))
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

    // MARK: Log import

    /// `meta` key: the time stamp (ms) of the last line imported from the log.
    static let logImportedToKey = "logImportedTo"
    /// `meta` key: "unknown" while the log's format could not be read.
    static let logFormatKey = "logFormat"

    struct LogImport: Equatable {
        var events = 0
        var spans = 0
        var reasons = 0
        var formatRecognized = true
    }

    /// Stores what one read of the log yields. Everything from the last line
    /// of the previous import on is replaced, so lines of the same second are
    /// neither lost nor doubled: the log reaches back a week, and every span
    /// can be rebuilt from it (a closing line carries the duration, a held
    /// assertion is repeated with its age every 15 minutes).
    @discardableResult
    func importLog(_ parse: PMLogParse) throws -> LogImport {
        guard parse.formatRecognized else {
            try setMeta(Self.logFormatKey, "unknown")
            return LogImport(formatRecognized: false)
        }
        var summary = LogImport()
        try connection.transaction {
            try setMeta(Self.logFormatKey, nil)
            let cutoff = try meta(Self.logImportedToKey).flatMap { Int($0) } ?? Int.min
            try connection.run("DELETE FROM events WHERE source = ?1 AND at_ms >= ?2",
                               [.text(PMEventSource.log.rawValue), .int(cutoff)])
            let log = parse.events.filter { Self.milliseconds($0.at) >= cutoff }
            var own: [PMEvent] = []
            if let first = log.map(\.at).min(), let last = log.map(\.at).max() {
                own = try events("""
                    SELECT at_ms, kind, detail, source FROM events
                    WHERE source = ?1 AND at_ms BETWEEN ?2 AND ?3 ORDER BY at_ms, id
                    """, [.text(PMEventSource.recorder.rawValue),
                          .int(Self.milliseconds(first.addingTimeInterval(-PMMerge.tolerance))),
                          .int(Self.milliseconds(last.addingTimeInterval(PMMerge.tolerance)))])
            }
            let merged = PMMerge.merge(log: log, recorder: own)
            try insert(merged.insert)
            for reason in merged.reasons {
                try connection.run("""
                    UPDATE events SET detail = ?1
                    WHERE source = ?2 AND kind = ?3 AND at_ms = ?4 AND detail IS NULL
                    """, [.text(reason.detail), .text(PMEventSource.recorder.rawValue),
                          .text(reason.event.kind.rawValue), .int(Self.milliseconds(reason.event.at))])
            }
            summary.events = merged.insert.count
            summary.reasons = merged.reasons.count

            try connection.run("DELETE FROM assertion_spans WHERE end_ms IS NULL OR end_ms >= ?1", [.int(cutoff)])
            let spanStatement = try connection.prepare("""
                INSERT OR IGNORE INTO assertion_spans
                    (start_ms, end_ms, pid, process, type, name, on_behalf_pid, log_id)
                VALUES (?1, ?2, ?3, ?4, ?5, ?6, NULL, ?7)
                """)
            for span in parse.spans where span.end.map({ Self.milliseconds($0) >= cutoff }) ?? true {
                try spanStatement.bind([.int(Self.milliseconds(span.start)), .optional(span.end.map(Self.milliseconds)),
                                 .optional(span.pid.map(Int.init)), .text(span.process), .text(span.type),
                                 .text(span.name), .text(span.logID)])
                while try spanStatement.step() {}
                summary.spans += 1
            }
            if let last = parse.lastLineAt {
                try setMeta(Self.logImportedToKey, String(Self.milliseconds(last)))
            }
        }
        return summary
    }

    /// The spans that overlap `[from, to)`, longest first.
    func spans(from: Date, to: Date) throws -> [PMAssertionSpan] {
        try connection.query("""
            SELECT start_ms, end_ms, pid, process, type, name, log_id FROM assertion_spans
            WHERE start_ms < ?2 AND (end_ms IS NULL OR end_ms > ?1)
            ORDER BY COALESCE(end_ms, ?2) - start_ms DESC, start_ms
            """, [.int(Self.milliseconds(from)), .int(Self.milliseconds(to))]) { row in
            PMAssertionSpan(start: Self.date(row.int(0)), end: row.optionalInt(1).map(Self.date),
                            pid: row.optionalInt(2).map { Int32(truncatingIfNeeded: $0) }, process: row.text(3),
                            type: row.text(4), name: row.optionalText(5) ?? "", logID: row.optionalText(6) ?? "")
        }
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
