// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Who held which assertion, and when, as the system log tells it.
struct PMAssertionSpan: Equatable {
    var start: Date
    /// `nil`: still held when the log was read.
    var end: Date?
    var pid: Int32?
    var process: String
    var type: String
    var name: String
    /// The log's `id:` of the first assertion in the span, plus its start,
    /// so the same span read twice is stored once.
    var logID: String

    var duration: TimeInterval? { end.map { $0.timeIntervalSince(start) } }
}

/// What one read of `pmset -g log` yields.
struct PMLogParse: Equatable {
    var events: [PMEvent] = []
    var spans: [PMAssertionSpan] = []
    var firstLineAt: Date?
    var lastLineAt: Date?
    /// Lines that start with a time stamp.
    var datedLines = 0
    /// Dated lines of a known type whose content was understood.
    var recognizedLines = 0
    /// Dated lines of a type the parser does not know, or a known type with
    /// content it does not understand. Counted, never an error.
    var unknownLines = 0

    /// False when there were dated lines but not a single one could be read:
    /// then the format has changed and the history relies on Barforge's own
    /// recording (docs/POWER-MANAGEMENT-PLAN.md, M3 self-protection).
    var formatRecognized: Bool { datedLines == 0 || recognizedLines > 0 }
}

/// Reads the undocumented output of `pmset -g log` (plan §3.4): a time stamp
/// with time zone, a type padded to 20 characters, a tab, the message.
/// Tolerant: whatever it does not understand is counted and skipped.
enum PMLogParser {
    /// Spans shorter than this are dropped (downloads, short tasks, the
    /// address book's 30-second syncs).
    static let minimumSpan: TimeInterval = 60
    /// Spans of the same holder this close together become one.
    static let joinGap: TimeInterval = 60
    /// Names and reasons are cut to this length (privacy, plan §7).
    static let maxTextLength = 120

    /// - Parameters:
    ///   - now: when the log was read; spans still held must be older than
    ///     `minimumSpan` by then.
    ///   - bootTime: spans still open from before this moment ended with the
    ///     restart: the log has no line for that.
    static func parse(_ text: String, now: Date, bootTime: Date? = nil) -> PMLogParse {
        var result = PMLogParse()
        var open: [String: OpenAssertion] = [:]
        var closed: [PMAssertionSpan] = []
        var lastPower: PMPowerReading?
        var lastSummary: Date?

        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let at = timestamp(line) else { continue }
            result.datedLines += 1
            if result.firstLineAt == nil { result.firstLineAt = at }
            result.lastLineAt = at
            let fields = line.dropFirst(26).split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard fields.count >= 2 else {
                result.unknownLines += 1
                continue
            }
            let type = trimmed(fields[0])
            let message = trimmed(fields[1])
            var understood = true
            switch type {
            case "Sleep", "DarkWake", "Wake":
                if let event = transition(type: type, message: message, at: at) {
                    result.events.append(event)
                    if let power = power(in: message), PMRecording.powerChanged(from: lastPower, to: power) {
                        result.events.append(PMEvent(at: at, kind: .powerSource, detail: power.detail, source: .log))
                        lastPower = power
                    }
                } else {
                    understood = false
                }
            case "Notification":
                if message == "Display is turned on" {
                    result.events.append(PMEvent(at: at, kind: .displayOn, source: .log))
                } else if message == "Display is turned off" {
                    result.events.append(PMEvent(at: at, kind: .displayOff, source: .log))
                } else {
                    understood = false
                }
            case "Assertions":
                understood = assertion(message, at: at, open: &open, closed: &closed, lastSummary: &lastSummary)
            case "WakeDetails", "Wake Requests", "WakeTime", "HibernateStats", "Kernel Client Acks",
                 "PM Client Acks", "com.apple.sleepservices.sessionStarted",
                 "com.apple.sleepservices.sessionTerminated":
                // Known, not used yet (the inspector in M5 may want them).
                break
            default:
                understood = false
            }
            if understood { result.recognizedLines += 1 } else { result.unknownLines += 1 }
        }

        var spans = closed
        for (id, held) in open {
            // Known only from summaries and missing from the latest one: it
            // ended after its last report, and the log has no line for that.
            let ended = held.fromSummary && lastSummary.map { held.lastReport < $0 } ?? false
            var span = held.span(id: id, end: ended ? held.lastReport : nil)
            if let bootTime, span.start < bootTime { span.end = bootTime }
            spans.append(span)
        }
        result.spans = join(spans.filter { relevant($0, now: now) })
        return result
    }

    // MARK: Lines

    /// "2026-12-01 17:44:54 +0100" at the start of the line.
    static func timestamp(_ line: Substring) -> Date? {
        let bytes = Array(line.utf8.prefix(25))
        guard bytes.count == 25, bytes[4] == 0x2D, bytes[7] == 0x2D, bytes[10] == 0x20, bytes[13] == 0x3A,
              bytes[16] == 0x3A, bytes[19] == 0x20, bytes[20] == 0x2B || bytes[20] == 0x2D else { return nil }
        func number(_ from: Int, _ count: Int) -> Int? {
            var value = 0
            for byte in bytes[from ..< from + count] {
                guard byte >= 0x30, byte <= 0x39 else { return nil }
                value = value * 10 + Int(byte - 0x30)
            }
            return value
        }
        guard let year = number(0, 4), let month = number(5, 2), let day = number(8, 2),
              let hour = number(11, 2), let minute = number(14, 2), let second = number(17, 2),
              let zoneHours = number(21, 2), let zoneMinutes = number(23, 2),
              (1 ... 12).contains(month), (1 ... 31).contains(day), hour < 24, minute < 60, second < 61
        else { return nil }
        let offset = (zoneHours * 3600 + zoneMinutes * 60) * (bytes[20] == 0x2D ? -1 : 1)
        let seconds = daysSince1970(year: year, month: month, day: day) * 86_400
            + hour * 3600 + minute * 60 + second - offset
        return Date(timeIntervalSince1970: TimeInterval(seconds))
    }

    /// Days from 1970-01-01 to a date of the proleptic Gregorian calendar.
    private static func daysSince1970(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    /// A Sleep, DarkWake or Wake line.
    private static func transition(type: String, message: String, at: Date) -> PMEvent? {
        let kind: PMEventKind
        let reason: String?
        switch type {
        case "Sleep":
            if message.hasPrefix("Entering Sleep state") {
                kind = .sleep
            } else if message.hasPrefix("Entering DarkWake state") {
                kind = .darkWake
            } else {
                return nil
            }
            reason = quoted(after: "due to '", in: message)
        case "DarkWake":
            guard message.hasPrefix("DarkWake from") else { return nil }
            kind = .darkWake
            reason = cause(in: message)
        default:
            guard message.contains("FullWake") || message.hasPrefix("Wake from") else { return nil }
            kind = .wake
            reason = cause(in: message)
        }
        return PMEvent(at: at, kind: kind, detail: reason.map(clip), source: .log)
    }

    /// "… due to 'Idle Sleep':…" → "Idle Sleep".
    private static func quoted(after marker: String, in message: String) -> String? {
        guard let start = message.range(of: marker)?.upperBound,
              let end = message[start...].firstIndex(of: "'") else { return nil }
        let text = String(message[start ..< end])
        return text.isEmpty ? nil : text
    }

    /// "… : due to HID Activity Using AC (Charge:80%)" → "HID Activity".
    private static func cause(in message: String) -> String? {
        guard let start = message.range(of: "due to ")?.upperBound else { return nil }
        let rest = message[start...]
        let end = rest.range(of: " Using ")?.lowerBound ?? rest.endIndex
        let text = rest[..<end].trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }

    /// "Using AC (Charge:80%)", "Using Batt (Charge:54%)", "Using BATT".
    static func power(in message: String) -> PMPowerReading? {
        guard let start = message.range(of: "Using ")?.upperBound else { return nil }
        let rest = message[start...]
        let word = rest.prefix { $0.isLetter }.lowercased()
        let source: PMPowerSourceKind
        switch word {
        case "ac": source = .ac
        case "batt", "battery": source = .battery
        case "ups": source = .ups
        default: return nil
        }
        var charge: Int?
        if let marker = rest.range(of: "Charge:")?.upperBound {
            let digits = rest[marker...].drop { $0 == " " }.prefix { $0.isNumber }
            charge = Int(digits).flatMap { (0 ... 100).contains($0) ? $0 : nil }
        }
        return PMPowerReading(source: source, charge: charge)
    }

    // MARK: Assertions

    private struct OpenAssertion {
        var start: Date
        var pid: Int32?
        var process: String
        var type: String
        var name: String
        /// Seen only in `Summary` lines, not created within the log.
        var fromSummary = false
        var lastReport: Date

        func span(id: String, end: Date?) -> PMAssertionSpan {
            PMAssertionSpan(start: start, end: end, pid: pid, process: process, type: type, name: name,
                            logID: "\(id)@\(Int(start.timeIntervalSince1970))")
        }
    }

    private static let openingActions: Set<String> = ["Created", "TurnedOn"]
    private static let closingActions: Set<String> = ["Released", "TimedOut", "ClientDied", "TurnedOff"]

    /// `PID 567(cloudd) Created SystemIsActive "name" 00:00:00  id:0x0xc000084cc [System: …]`,
    /// or a `Summary- [System: …]` line. False when not understood.
    private static func assertion(_ message: String, at: Date, open: inout [String: OpenAssertion],
                                  closed: inout [PMAssertionSpan], lastSummary: inout Date?) -> Bool {
        if message.hasPrefix("Summary-") { return true }
        guard let line = AssertionLine(message) else { return false }
        if openingActions.contains(line.action) {
            if open[line.id] == nil {
                open[line.id] = OpenAssertion(start: at, pid: line.pid, process: line.process, type: line.type,
                                              name: line.name, lastReport: at)
            }
        } else if closingActions.contains(line.action) {
            let held = open.removeValue(forKey: line.id)
                ?? OpenAssertion(start: at.addingTimeInterval(-(line.duration ?? 0)), pid: line.pid,
                                 process: line.process, type: line.type, name: line.name, lastReport: at)
            closed.append(held.span(id: line.id, end: at))
        } else if line.action == "Summary" {
            // Every 15 minutes while awake, the assertions held in that time
            // with their age, which reaches back before the oldest line.
            lastSummary = at
            if open[line.id] == nil {
                open[line.id] = OpenAssertion(start: at.addingTimeInterval(-(line.duration ?? 0)), pid: line.pid,
                                              process: line.process, type: line.type, name: line.name,
                                              fromSummary: true, lastReport: at)
            } else {
                open[line.id]?.lastReport = at
            }
        }
        return true
    }

    /// The parts of one assertion line.
    struct AssertionLine: Equatable {
        var pid: Int32?
        var process: String
        var action: String
        var type: String
        var name: String
        /// How long it was held (closing) or how old it is (`Summary`).
        var duration: TimeInterval?
        var id: String

        private static let actions = ["Created", "Released", "TimedOut", "ClientDied", "TurnedOn", "TurnedOff",
                                      "Summary"]

        init?(_ message: String) {
            guard message.hasPrefix("PID "), let open = message.firstIndex(of: "(") else { return nil }
            pid = Int32(message[message.index(message.startIndex, offsetBy: 4) ..< open])
            // A process name can hold spaces and parentheses ("Siri AI"): it
            // ends where ") <action> " begins.
            var found: (range: Range<String.Index>, action: String)?
            for action in Self.actions {
                if let range = message.range(of: ") \(action) ", range: open ..< message.endIndex),
                   found.map({ range.lowerBound < $0.range.lowerBound }) ?? true {
                    found = (range, action)
                }
            }
            guard let found else { return nil }
            process = String(message[message.index(after: open) ..< found.range.lowerBound])
            action = found.action
            let rest = message[found.range.upperBound...]
            guard let typeEnd = rest.firstIndex(of: " ") else { return nil }
            type = String(rest[..<typeEnd])
            guard let idRange = rest.range(of: " id:", options: .backwards) else { return nil }
            id = String(rest[idRange.upperBound...].prefix { $0 != " " })
            let middle = rest[typeEnd ..< idRange.lowerBound]
            guard !id.isEmpty, !process.isEmpty, !type.isEmpty else { return nil }
            if let first = middle.firstIndex(of: "\""), let last = middle.lastIndex(of: "\""), first < last {
                name = PMLogParser.clip(String(middle[middle.index(after: first) ..< last]))
                duration = Self.duration(middle[middle.index(after: last)...])
            } else {
                // Some assertions have no name at all: `… PreventUserIdleSystemSleep  00:06:33  id:…`.
                name = ""
                duration = Self.duration(middle)
            }
        }

        /// "00:05:00", "198:22:34".
        static func duration(_ text: Substring) -> TimeInterval? {
            let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":")
            guard parts.count == 3, let h = Int(parts[0]), let m = Int(parts[1]), let s = Int(parts[2]) else { return nil }
            return TimeInterval(h * 3600 + m * 60 + s)
        }
    }

    // MARK: Spans

    /// Only what can keep the Mac or its display awake, for long enough;
    /// powerd's own assertion while the display is on is normal behavior.
    private static func relevant(_ span: PMAssertionSpan, now: Date) -> Bool {
        switch PMBlockerClassifier.impact(ofType: span.type) {
        case .preventsSleep, .keepsDisplayOn: break
        case .transient, .normal: return false
        }
        if span.process == "powerd", span.name.hasPrefix(PMBlockerClassifier.displayOnAssertionPrefix) { return false }
        return (span.end ?? now).timeIntervalSince(span.start) >= minimumSpan
    }

    /// Spans of one holder that overlap or nearly touch become one: audio
    /// creates one assertion per playback context, dozens at once. Names are
    /// compared with their numbers left out ("context13668" = "context13669").
    static func join(_ spans: [PMAssertionSpan]) -> [PMAssertionSpan] {
        struct Key: Hashable { let pid: Int32?; let process: String; let type: String; let name: String }
        var groups: [Key: [PMAssertionSpan]] = [:]
        for span in spans {
            let name = String(span.name.map { $0.isNumber ? "#" : $0 })
                .replacingOccurrences(of: "#+", with: "#", options: .regularExpression)
            groups[Key(pid: span.pid, process: span.process, type: span.type, name: name), default: []].append(span)
        }
        var result: [PMAssertionSpan] = []
        for group in groups.values {
            var current: PMAssertionSpan?
            for span in group.sorted(by: { ($0.start, $0.logID) < ($1.start, $1.logID) }) {
                guard var joined = current else {
                    current = span
                    continue
                }
                if let end = joined.end, span.start.timeIntervalSince(end) > joinGap {
                    result.append(joined)
                    current = span
                } else {
                    if let end = joined.end { joined.end = span.end.map { max($0, end) } }
                    current = joined
                }
            }
            if let current { result.append(current) }
        }
        return result.sorted { ($0.start, $0.logID) < ($1.start, $1.logID) }
    }

    static func clip(_ text: String) -> String {
        text.count > maxTextLength ? String(text.prefix(maxTextLength - 1)) + "…" : text
    }

    private static func trimmed(_ text: Substring) -> String {
        text.trimmingCharacters(in: .whitespaces)
    }
}
