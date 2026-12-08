// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management M3: reading `pmset -g log`, merging it with the own
/// recording, and importing it into the history.
extension PowerManagementTests {
    static func logImport(_ suite: TestSuite) {
        logFixture(suite)
        logLines(suite)
        logSpans(suite)
        merge(suite)
        timelineWithLog(suite)
        logStore(suite)
    }

    // MARK: Helpers

    private static let fixturePath = "Tests/Fixtures/PowerManagement/pmset-log.txt"

    /// A UTC moment from "2026-12-07 09:34:44".
    private static func utc(_ text: String) -> Date {
        PMLogParser.timestamp(Substring(text + " +0000"))!
    }

    /// One log line as `pmset -g log` writes it.
    private static func line(_ time: String, _ type: String, _ message: String) -> String {
        "\(time) +0000 \(type.padding(toLength: max(20, type.count), withPad: " ", startingAt: 0))\t\(message)\t          "
    }

    private static func assertion(_ time: String, _ action: String, _ type: String, _ name: String,
                                  _ duration: String, id: String, process: String = "Tool", pid: Int = 42) -> String {
        line(time, "Assertions",
             "PID \(pid)(\(process)) \(action) \(type) \"\(name)\" \(duration)  id:\(id) [System: PrevIdle kDisp]")
    }

    private static func ev(_ time: String, _ kind: PMEventKind, _ detail: String? = nil,
                           _ source: PMEventSource = .log) -> PMEvent {
        PMEvent(at: utc(time), kind: kind, detail: detail, source: source)
    }

    // MARK: Fixture

    /// Anonymized excerpt of a real week (macOS 27.2): a clamshell sleep with
    /// DarkWakes, wakes with reasons, and the assertions around them.
    private static func logFixture(_ suite: TestSuite) {
        guard let text = try? String(contentsOfFile: fixturePath, encoding: .utf8) else {
            suite.expect(false, "the pmset log fixture is readable")
            return
        }
        let parse = PMLogParser.parse(text, now: utc("2026-12-08 16:40:11"))
        suite.expect(parse.formatRecognized && parse.datedLines == 77 && parse.unknownLines == 1,
                     "the real log is read; only the trailing listing is not a log line (\(parse.unknownLines))")
        suite.expect(parse.firstLineAt == utc("2026-12-01 16:44:54") && parse.lastLineAt == utc("2026-12-08 16:40:11"),
                     "the first and last line are found, in their time zone")
        let events = parse.events
        suite.expect(events.contains(ev("2026-12-07 09:34:44", .sleep, "Clamshell Sleep"))
                     && events.contains(ev("2026-12-07 09:35:15", .darkWake,
                                           "smc.sysState.Wake(0x70070000) wifibt SMC.OutboxNotEmpty centauri-alpha E_TKO_SEQ_NUM_INVALID ARPT/"))
                     && events.contains(ev("2026-12-07 09:35:20", .sleep, "Maintenance Sleep"))
                     && events.contains(ev("2026-12-07 09:51:56", .wake, "Notification"))
                     && events.contains(ev("2026-12-07 09:52:00", .darkWake, "Notification Wake Back to Sleep"))
                     && events.contains(ev("2026-12-07 09:52:08", .wake, "HID Activity"))
                     && events.contains(ev("2026-12-01 17:46:40", .displayOn)),
                     "sleep, DarkWake, wake and the display come with their reasons")
        suite.expect(events.filter { $0.kind == .powerSource }.map(\.detail) == ["battery 80", "ac 80"],
                     "the power source is written when it changes")
        suite.expect(events.allSatisfy { $0.source == .log }, "everything parsed is marked as from the log")

        let spans = parse.spans
        suite.expect(spans.allSatisfy { span in
            [.preventsSleep, .keepsDisplayOn].contains(PMBlockerClassifier.impact(ofType: span.type))
                && (span.duration ?? .infinity) >= PMLogParser.minimumSpan
                && span.name.count <= PMLogParser.maxTextLength
        }, "only long assertions that keep the Mac or its display awake are kept")
        suite.expect(!spans.contains { $0.process == "cloudd" || $0.process == "powerd" },
                     "downloads and powerd's own display assertion are left out")
        suite.expect(spans.filter { $0.end == nil }.map(\.process) == ["WindowServer"],
                     "an assertion created and not released is still held")
        let agent = spans.first { $0.process == "Example Agent" }
        suite.expect(agent?.start == utc("2026-12-01 16:48:41").addingTimeInterval(-(65 * 3600 + 34 * 60 + 38))
                     && agent?.end == utc("2026-12-07 09:34:40"),
                     "a summary reaches back by the assertion's age, and it ends after its last report")
        suite.expect(spans.filter { $0.name.contains("audio.context") }.count == 2,
                     "audio contexts held together become one span per type")
        suite.expect(Set(spans.map(\.logID)).count == spans.count, "every span has its own log id")

        // The day of the sleep, from the log alone.
        let lanes = PMTimeline.lanes(events, from: utc("2026-12-07 09:30:00"), to: utc("2026-12-07 10:00:00"),
                                     now: utc("2026-12-08 00:00:00"))
        let expected: [(String, String, PMState)] = [
            ("09:30:00", "09:34:40", .active), ("09:34:40", "09:34:44", .displayOff),
            ("09:34:44", "09:35:15", .sleep), ("09:35:15", "09:35:20", .darkWake), ("09:35:20", "09:51:56", .sleep),
            ("09:51:56", "09:52:00", .active), ("09:52:00", "09:52:08", .darkWake), ("09:52:08", "10:00:00", .active),
        ]
        suite.expect(lanes.states.count == expected.count
                     && zip(lanes.states, expected).allSatisfy {
                         $0.start == utc("2026-12-07 \($1.0)") && $0.end == utc("2026-12-07 \($1.1)") && $0.value == $1.2
                     },
                     "the log alone draws the sleep, its DarkWakes and the wakes")
        suite.expect(lanes.power.map(\.value) == [nil, .battery, .ac],
                     "the power lane starts with the first reading in the log")
    }

    // MARK: Lines

    private static func logLines(_ suite: TestSuite) {
        let now = utc("2026-12-01 12:00:00")
        let foreign = PMLogParser.parse("2026-06-01 10:00:00 -0700 Notification        \tDisplay is turned on\t ",
                                        now: now)
        suite.expect(foreign.events == [ev("2026-06-01 17:00:00", .displayOn)],
                     "a time stamp in another time zone is read as the same moment")
        suite.expect(PMLogParser.timestamp("2026-13-01 10:00:00 +0100") == nil
                     && PMLogParser.timestamp("2026-12-01 10:00") == nil
                     && PMLogParser.timestamp("2026-12-01T10:00:00 +0100") == nil
                     && PMLogParser.timestamp("2024-02-29 00:00:00 +0000")
                         == Date(timeIntervalSince1970: 1_709_164_800),
                     "only well-formed time stamps count, leap days included")

        let odd = [
            line("2026-12-01 10:00:00", "Brand New Type", "something"),
            line("2026-12-01 10:00:01", "Sleep", "Something else entirely"),
            line("2026-12-01 10:00:02", "Notification", "Display is dimmed"),
            "2026-12-01 10:00:03 +0100 Assertions",
            "Total Sleep/Wakes since boot: 3",
            line("2026-12-01 10:00:04", "Notification", "Display is turned off"),
        ].joined(separator: "\n")
        let parsed = PMLogParser.parse(odd, now: now)
        suite.expect(parsed.datedLines == 5 && parsed.unknownLines == 4 && parsed.recognizedLines == 1
                     && parsed.events == [ev("2026-12-01 10:00:04", .displayOff)],
                     "unknown types, unknown messages and cut-off lines are counted and skipped")
        suite.expect(parsed.formatRecognized, "one readable line is enough")
        let changed = [line("2026-12-01 10:00:00", "Slp", "Entering Sleep"),
                       line("2026-12-01 10:00:01", "Disp", "on")].joined(separator: "\n")
        suite.expect(!PMLogParser.parse(changed, now: now).formatRecognized,
                     "a log of which not a single line can be read means the format changed")
        suite.expect(PMLogParser.parse("", now: now).formatRecognized
                     && PMLogParser.parse("PM ASL data store: /var/log/powermanagement", now: now).formatRecognized,
                     "an empty log is no format change")

        suite.expect(PMLogParser.power(in: "Using BATT (Charge:54%) 5 secs") == PMPowerReading(source: .battery, charge: 54)
                     && PMLogParser.power(in: "Using AC(Charge: 80)") == PMPowerReading(source: .ac, charge: 80)
                     && PMLogParser.power(in: "due to HID Activity Using AC") == PMPowerReading(source: .ac)
                     && PMLogParser.power(in: "Using Solar (Charge:80%)") == nil
                     && PMLogParser.power(in: "no source") == nil,
                     "the power source and charge are read from a sleep or wake line")

        let line1 = PMLogParser.AssertionLine(
            "PID 849(Siri AI) Summary PreventUserIdleSystemSleep \"Some \"quoted\" name\" 198:22:34  id:0x0x100008c73 [System: PrevIdle]")
        suite.expect(line1?.pid == 849 && line1?.process == "Siri AI" && line1?.action == "Summary"
                     && line1?.type == "PreventUserIdleSystemSleep" && line1?.name == "Some \"quoted\" name"
                     && line1?.duration == 198 * 3600 + 22 * 60 + 34 && line1?.id == "0x0x100008c73",
                     "an assertion line with spaces in the process and quotes in the name is read")
        let line2 = PMLogParser.AssertionLine("PID 7(a (b)) Created PreventSystemSleep  00:06:33  id:0x7 [System: PrevIdle]")
        suite.expect(line2?.process == "a (b)" && line2?.name == "" && line2?.duration == 393,
                     "a process name with parentheses and an assertion without a name are read")
        suite.expect(PMLogParser.AssertionLine("PID x(y) Wobbled Z \"n\" 00:00:00  id:0x1") == nil
                     && PMLogParser.AssertionLine("Summary- [System: PrevIdle]") == nil
                     && PMLogParser.AssertionLine("PID 7(a) Created Z \"n\" 00:00:00") == nil,
                     "unknown actions and lines without an id are not assertions")
        let long = String(repeating: "x", count: 300)
        suite.expect(PMLogParser.clip(long).count == PMLogParser.maxTextLength && PMLogParser.clip(long).hasSuffix("…")
                     && PMLogParser.clip("short") == "short",
                     "names and reasons are cut to 120 characters")
    }

    // MARK: Spans

    private static func logSpans(_ suite: TestSuite) {
        let now = utc("2026-12-01 12:00:00")
        let text = [
            assertion("2026-12-01 10:00:00", "Created", "PreventUserIdleSystemSleep", "render", "00:00:00", id: "0xA"),
            assertion("2026-12-01 10:05:00", "Released", "PreventUserIdleSystemSleep", "render", "00:05:00", id: "0xA"),
            assertion("2026-12-01 10:10:00", "TimedOut", "PreventUserIdleDisplaySleep", "video", "00:02:00", id: "0xB"),
            assertion("2026-12-01 10:20:00", "ClientDied", "PreventSystemSleep", "short", "00:00:30", id: "0xC"),
            assertion("2026-12-01 10:30:00", "Released", "BackgroundTask", "index", "01:00:00", id: "0xD"),
            assertion("2026-12-01 11:00:00", "Created", "NoIdleSleepAssertion", "held", "00:00:00", id: "0xE"),
            assertion("2026-12-01 11:59:50", "Created", "NoIdleSleepAssertion", "fresh", "00:00:00", id: "0xF"),
            assertion("2026-12-01 11:10:00", "TurnedOn", "PreventUserIdleSystemSleep", "audio", "00:00:00", id: "0x10"),
            assertion("2026-12-01 11:20:00", "TurnedOff", "PreventUserIdleSystemSleep", "audio", "00:10:00", id: "0x10"),
        ].joined(separator: "\n")
        let spans = PMLogParser.parse(text, now: now).spans
        let byName = Dictionary(spans.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        suite.expect(byName["render"]?.start == utc("2026-12-01 10:00:00") && byName["render"]?.end == utc("2026-12-01 10:05:00")
                     && byName["video"]?.start == utc("2026-12-01 10:08:00")
                     && byName["audio"]?.duration == 600,
                     "created and released lines pair up; a lone closing line reaches back by its duration")
        suite.expect(byName["short"] == nil && byName["index"] == nil && byName["fresh"] == nil,
                     "short, transient and just-created assertions are dropped")
        suite.expect(byName["held"]?.end == nil && byName["held"]?.pid == 42 && byName["held"]?.process == "Tool"
                     && byName["held"]?.logID == "0xE@\(Int(utc("2026-12-01 11:00:00").timeIntervalSince1970))",
                     "an assertion still held stays open")
        let rebooted = PMLogParser.parse(text, now: now, bootTime: utc("2026-12-01 11:30:00")).spans
        suite.expect(rebooted.first { $0.name == "held" }?.end == utc("2026-12-01 11:30:00"),
                     "an assertion still open from before the restart ends with it")

        func span(_ name: String, _ from: String, _ to: String?, id: String) -> PMAssertionSpan {
            PMAssertionSpan(start: utc("2026-12-01 \(from)"), end: to.map { utc("2026-12-01 \($0)") }, pid: 307,
                            process: "coreaudiod", type: "PreventUserIdleSystemSleep", name: name, logID: id)
        }
        let joined = PMLogParser.join([
            span("context13668", "10:00:00", "10:30:00", id: "a"), span("context13669", "10:00:01", "10:30:00", id: "b"),
            span("context13670", "10:30:40", "10:40:00", id: "c"), span("context13671", "11:00:00", nil, id: "d"),
            span("other", "10:00:00", "10:40:00", id: "e"),
        ])
        suite.expect(joined.count == 3
                     && joined.contains(span("context13668", "10:00:00", "10:40:00", id: "a"))
                     && joined.contains(span("context13671", "11:00:00", nil, id: "d"))
                     && joined.contains(span("other", "10:00:00", "10:40:00", id: "e")),
                     "spans of one holder that overlap or nearly touch become one; numbers in names are ignored")
    }

    // MARK: Merge

    private static func merge(_ suite: TestSuite) {
        let own = [ev("2026-12-01 10:00:00", .sleep, nil, .recorder), ev("2026-12-01 11:00:00", .wake, "known", .recorder),
                   ev("2026-12-01 12:00:00", .displayOff, nil, .recorder)]
        let log = [ev("2026-12-01 10:00:02", .sleep, "Idle Sleep"), ev("2026-12-01 10:00:03", .sleep, "Idle Sleep"),
                   ev("2026-12-01 10:05:00", .darkWake, "smc"), ev("2026-12-01 11:00:01", .wake, "HID Activity"),
                   ev("2026-12-01 12:00:05", .displayOff)]
        let result = PMMerge.merge(log: log, recorder: own)
        suite.expect(result.insert == [ev("2026-12-01 10:00:03", .sleep, "Idle Sleep"), ev("2026-12-01 10:05:00", .darkWake, "smc"),
                                       ev("2026-12-01 12:00:05", .displayOff)],
                     "a log event within 3 s of the same own event is the same; each own event matches once")
        suite.expect(result.reasons == [PMMerge.Reason(event: own[0], detail: "Idle Sleep")],
                     "the log's reason goes to the own event that has none")
        suite.expect(PMMerge.merge(log: log, recorder: []).insert == log, "without an own recording everything is kept")
    }

    // MARK: Timeline

    private static func timelineWithLog(_ suite: TestSuite) {
        func states(_ events: [PMEvent], _ from: String, _ to: String) -> [(String, PMState)] {
            PMTimeline.lanes(events, from: utc("2026-12-01 \(from)"), to: utc("2026-12-01 \(to)"),
                             now: utc("2026-12-02 00:00:00")).states.map {
                (String(ISO8601DateFormatter().string(from: $0.start).dropFirst(11).prefix(8)), $0.value)
            }
        }
        func same(_ a: [(String, PMState)], _ b: [(String, PMState)]) -> Bool {
            a.count == b.count && zip(a, b).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        }
        let logOnly = [ev("2026-12-01 10:00:00", .displayOn), ev("2026-12-01 14:00:00", .displayOff)]
        suite.expect(same(states(logOnly, "09:00:00", "18:00:00"),
                          [("09:00:00", .unknown), ("10:00:00", .active), ("14:00:00", .displayOff)]),
                     "the display from the log is known for hours without any heartbeat")
        let afterQuit = [ev("2026-12-01 10:00:00", .appStart, nil, .recorder), ev("2026-12-01 10:02:00", .appStop, nil, .recorder),
                         ev("2026-12-01 11:00:00", .displayOff)]
        suite.expect(same(states(afterQuit, "10:00:00", "12:00:00"),
                          [("10:00:00", .active), ("10:02:00", .unknown), ("11:00:00", .displayOff)]),
                     "the log fills the time after a quit")
        let afterCrash = [ev("2026-12-01 10:00:00", .appStart, nil, .recorder), ev("2026-12-01 10:05:00", .heartbeat, nil, .recorder),
                          ev("2026-12-01 11:00:00", .sleep, "Idle Sleep"), ev("2026-12-01 12:00:00", .wake, "HID Activity")]
        suite.expect(same(states(afterCrash, "10:00:00", "12:30:00"),
                          [("10:00:00", .active), ("10:10:00", .unknown), ("11:00:00", .sleep), ("12:00:00", .active)]),
                     "after a crash the log takes over without a heartbeat to miss")
    }

    // MARK: Store

    private static func withLogStore(_ suite: TestSuite, _ name: String, _ body: (PowerHistoryStore) throws -> Void) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("powerhistory-log-\(name)-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try body(try PowerHistoryStore(directory: dir, container: dir))
        } catch {
            suite.expect(false, "power history log \(name): \(error)")
        }
    }

    private static func logStore(_ suite: TestSuite) {
        let all = utc("2026-11-01 00:00:00")
        let end = utc("2026-12-31 00:00:00")
        withLogStore(suite, "fixture") { store in
            guard let text = try? String(contentsOfFile: fixturePath, encoding: .utf8) else { return }
            try store.append(ev("2026-12-07 09:34:43", .sleep, nil, .recorder))
            let parse = PMLogParser.parse(text, now: utc("2026-12-08 16:40:11"))
            let first = try store.importLog(parse)
            let events = try store.events(from: all, to: end)
            suite.expect(first.formatRecognized && first.events == parse.events.count - 1 && first.reasons == 1
                         && first.spans == parse.spans.count,
                         "the import stores the log's events and spans (\(first))")
            suite.expect(events.first { $0.source == .recorder }?.detail == "Clamshell Sleep"
                         && !events.contains(ev("2026-12-07 09:34:44", .sleep, "Clamshell Sleep")),
                         "a sleep seen by both is stored once, with the log's reason")
            suite.expect(try store.meta(PowerHistoryStore.logImportedToKey)
                         == String(PowerHistoryStore.milliseconds(utc("2026-12-08 16:40:11"))),
                         "the import remembers its last line")
            try store.importLog(parse)
            suite.expect(try store.events(from: all, to: end) == events
                         && store.spans(from: all, to: end).count == parse.spans.count,
                         "importing the same log again changes nothing")
            let held = try store.spans(from: utc("2026-12-07 09:00:00"), to: utc("2026-12-07 10:00:00"))
            suite.expect(held.map(\.process) == ["Example Agent", "WindowServer"],
                         "the spans of a time range come longest first")
        }

        withLogStore(suite, "incremental") { store in
            let created = assertion("2026-12-01 10:00:00", "Created", "PreventSystemSleep", "job", "00:00:00", id: "0x1")
            let display = line("2026-12-01 10:30:00", "Notification", "Display is turned off")
            try store.importLog(PMLogParser.parse([created, display].joined(separator: "\n"), now: utc("2026-12-01 10:40:00")))
            suite.expect(try store.spans(from: all, to: end).map(\.end) == [nil], "a held assertion is stored open")
            let released = assertion("2026-12-01 11:00:00", "Released", "PreventSystemSleep", "job", "01:00:00", id: "0x1")
            let on = line("2026-12-01 11:00:00", "Notification", "Display is turned on")
            try store.importLog(PMLogParser.parse([created, display, released, on].joined(separator: "\n"),
                                                  now: utc("2026-12-01 11:10:00")))
            let spans = try store.spans(from: all, to: end)
            suite.expect(spans.count == 1 && spans.first?.end == utc("2026-12-01 11:00:00"),
                         "a later import closes the open span instead of adding one")
            suite.expect(try store.events(from: all, to: end).map(\.kind) == [.displayOff, .displayOn],
                         "a later import adds only the new lines")

            let unreadable = PMLogParser.parse(line("2026-12-01 12:00:00", "Zzz", "?"), now: utc("2026-12-01 12:10:00"))
            suite.expect(try !store.importLog(unreadable).formatRecognized
                         && store.meta(PowerHistoryStore.logFormatKey) == "unknown"
                         && store.count() == 2,
                         "an unreadable log is noted and changes nothing")
            try store.importLog(PMLogParser.parse(on, now: utc("2026-12-01 12:10:00")))
            suite.expect(try store.meta(PowerHistoryStore.logFormatKey) == nil, "a readable log clears the note")
        }
    }
}
