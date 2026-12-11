// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management M5: the logic of the Power History window.
extension PowerManagementTests {
    static func historyWindow(_ suite: TestSuite) {
        historyDays(suite)
        historyDarkWake(suite)
        historyStats(suite)
        historyReasons(suite)
        historyInspector(suite)
        historyStrings(suite)
    }

    private static var berlin: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private static func berlinDate(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        berlin.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private static func historyDays(_ suite: TestSuite) {
        let today = berlinDate(12, 8, 17, 40)
        suite.expect(PMHistory.firstDay(today: today, calendar: berlin) == berlinDate(11, 9),
                     "the window reaches back 30 days, today included")
        suite.expect(PMHistory.clamp(berlinDate(12, 2, 9), today: today, calendar: berlin) == berlinDate(12, 2)
                     && PMHistory.clamp(berlinDate(10, 1), today: today, calendar: berlin) == berlinDate(11, 9)
                     && PMHistory.clamp(berlinDate(12, 20), today: today, calendar: berlin) == berlinDate(12, 8),
                     "a day outside the 30 days moves to their edge, as local midnight")

        let week = PMHistory.week(endingWith: berlinDate(12, 8, 12), calendar: berlin)
        suite.expect(week.count == 7 && week.first?.start == berlinDate(12, 2) && week.last?.end == berlinDate(12, 9),
                     "a week is seven local days ending with the day shown")
        let autumn = PMHistory.week(endingWith: berlinDate(10, 27), calendar: berlin)
        suite.expect(autumn.map(\.duration).filter { $0 == 25 * 3600 }.count == 1
                     && zip(autumn, autumn.dropFirst()).allSatisfy { $0.end == $1.start },
                     "the day the clocks go back has 25 hours and the days still join")

        let states = [PMInterval(start: berlinDate(12, 7, 20), end: berlinDate(12, 8, 7), value: PMState.sleep),
                      PMInterval(start: berlinDate(12, 8, 7), end: berlinDate(12, 8, 9), value: .active)]
        let clipped = PMHistory.clip(states, to: PMTimeline.day(containing: berlinDate(12, 8), calendar: berlin))
        suite.expect(clipped.first?.start == berlinDate(12, 8) && clipped.first?.end == berlinDate(12, 8, 7)
                     && clipped.count == 2,
                     "intervals are cut to the day")
        suite.expect(PMHistory.clip(states, to: DateInterval(start: berlinDate(12, 9), duration: 3600)).isEmpty,
                     "intervals outside the range drop out")
        suite.expect(PMHistory.interval(at: berlinDate(12, 8, 7), in: states)?.value == .active
                     && PMHistory.interval(at: berlinDate(12, 8, 9), in: states) == nil,
                     "the interval at a moment starts there or before and ends after it")
    }

    private static func historyDarkWake(_ suite: TestSuite) {
        let t0 = berlinDate(12, 8)
        func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }
        let states = [PMInterval(start: at(0), end: at(30), value: PMState.sleep),
                      PMInterval(start: at(30), end: at(32), value: .darkWake),
                      PMInterval(start: at(32), end: at(60), value: .sleep),
                      PMInterval(start: at(60), end: at(62), value: .darkWake),
                      PMInterval(start: at(62), end: at(90), value: .active)]
        let hidden = PMHistory.hidingDarkWake(states)
        suite.expect(hidden == [PMInterval(start: at(0), end: at(62), value: .sleep),
                                PMInterval(start: at(62), end: at(90), value: .active)],
                     "with DarkWake hidden, it becomes part of the sleep around it")
        suite.expect(PMHistory.hidingDarkWake([]).isEmpty, "no states, nothing to fold")
    }

    private static func historyStats(_ suite: TestSuite) {
        let day = PMTimeline.day(containing: berlinDate(12, 8), calendar: berlin)
        let states = [PMInterval(start: berlinDate(12, 7, 22), end: berlinDate(12, 8, 3), value: PMState.sleep),
                      PMInterval(start: berlinDate(12, 8, 3), end: berlinDate(12, 8, 3, 1), value: .darkWake),
                      PMInterval(start: berlinDate(12, 8, 3, 1), end: berlinDate(12, 8, 7), value: .sleep),
                      PMInterval(start: berlinDate(12, 8, 7), end: berlinDate(12, 8, 12), value: .active),
                      PMInterval(start: berlinDate(12, 8, 12), end: berlinDate(12, 8, 13), value: .locked),
                      PMInterval(start: berlinDate(12, 8, 13), end: berlinDate(12, 8, 14), value: .displayOff)]
        let events = [PMEvent(at: berlinDate(12, 7, 23), kind: .darkWake, detail: "rtc/Maintenance", source: .log),
                      PMEvent(at: berlinDate(12, 8, 3), kind: .darkWake,
                              detail: "smc.sysState.Wake(0x70070000) wifibt SMC.OutboxNotEmpty", source: .log),
                      PMEvent(at: berlinDate(12, 8, 5), kind: .darkWake,
                              detail: "smc.sysState.Wake(0x7f0a0000) wifibt SMC.Other", source: .log),
                      PMEvent(at: berlinDate(12, 8, 6), kind: .darkWake, detail: "rtc/Maintenance", source: .log),
                      PMEvent(at: berlinDate(12, 8, 7), kind: .wake, detail: "EC.LidOpen", source: .log),
                      PMEvent(at: berlinDate(12, 8, 8), kind: .lock),
                      PMEvent(at: day.end, kind: .darkWake, detail: "rtc/Maintenance", source: .log)]
        let stats = PMHistory.stats(states: states, events: events, range: day)
        suite.expect(stats.totals[.sleep] == 6 * 3600 + 59 * 60 && stats.totals[.darkWake] == 60
                     && stats.totals[.active] == 5 * 3600,
                     "the time in each state is counted inside the day only")
        suite.expect(stats.asleep == 7 * 3600 && stats.awake == 7 * 3600,
                     "asleep includes DarkWake, awake includes locked and display off")
        suite.expect(stats.darkWakes == 3 && stats.wakes == 1,
                     "DarkWakes and wakes inside the day count, the edges of the next day do not")
        suite.expect(stats.wakeReasons == [PMHistory.ReasonCount(reason: .known(.network), count: 2),
                                           PMHistory.ReasonCount(reason: .known(.maintenance), count: 1),
                                           PMHistory.ReasonCount(reason: .known(.lidOpened), count: 1)],
                     "wake reasons are grouped by what they mean, most frequent first")
        let unknown = [PMEvent(at: berlinDate(12, 8, 3), kind: .darkWake, detail: "XYZ.Wake(0x1) foo bar", source: .log),
                       PMEvent(at: berlinDate(12, 8, 4), kind: .darkWake, detail: "XYZ.Wake(0x2) foo baz", source: .log)]
        suite.expect(PMHistory.stats(states: [], events: unknown, range: day).wakeReasons
                     == [PMHistory.ReasonCount(reason: .other("XYZ.Wake foo"), count: 2)],
                     "a reason whose meaning is not known is grouped by its start, without register values")
        suite.expect(PMHistory.stats(states: states, events: events, range: day, topReasons: 1).wakeReasons.count == 1,
                     "only the most frequent reasons are kept")
        suite.expect(PMHistory.reasonGroup("smc.sysState.Wake(0x70070000) wifibt SMC.OutboxNotEmpty")
                     == "smc.sysState.Wake wifibt"
                     && PMHistory.reasonGroup("EC.LidOpen") == "EC.LidOpen",
                     "a reason keeps what woke the Mac and drops the details")
        suite.expect(PMHistory.stats(states: [], events: [], range: day) == PMHistory.Stats(),
                     "an empty day has empty totals")
    }

    private static func historyReasons(_ suite: TestSuite) {
        // Lines of a real power log: the reasons as the parser keeps them.
        let cases: [(String, PMReason?)] = [
            ("NUB.SPMI0Sw3IRQ nub-spmi0.0x02 rtc/Maintenance", .maintenance),
            ("NUB.SPMI0Sw3IRQ nub-spmi0.0x02 nub-spmi-a0.0x0B rtc/Maintenance", .maintenance),
            ("NUB.SPMI0Sw3IRQ nub-spmi0.0x02 rtc/SleepService", .backgroundTask),
            ("smc.sysState.Wake(0x70070000) wifibt SMC.OutboxNotEmpty centauri-beta/", .network),
            ("smc.sysState.Wake wifibt SMC.OutboxNotEmpty centauri-alpha E_TKO_TCP_DATA ARPT/", .network),
            ("smc.sysState.Wake wifibt SMC.OutboxNotEmpty centauri-alpha E_TKO_SEQ_NUM_INVALID ARPT/", .network),
            ("smc.sysState.Wake wifibt SMC.OutboxNotEmpty centauri-alpha E_TKO_TCP_DATA ARPT/Notification", .notification),
            ("smc.sysState.Wake USB2_wake SMC.OutboxNotEmpty nub-spmi-a0.0x0B/", .usb),
            ("smc.sysState.Wake USB2_wake SMC.OutboxNotEmpty nub-spmi-a0.0x0B/HID Activity", .input),
            ("smc.sysState.Wake USB2_wake SMC.OutboxNotEmpty nub-spmi-a0.0x0B/UserActivity Assertion", .input),
            ("smc.sysState.Wake USB-C_plug SMC.OutboxNotEmpty nub-spmi-a0.0x0B/Notification", .powerSource),
            ("MTP.DOCK.CHANNELS.AP0.IRQ RTP.keyboard/UserActivity Assertion", .input),
            ("HID Activity", .input),
            ("UserActivity Assertion", .input),
            ("Notification", .notification),
            ("EC.LidOpen", .lidOpened),
            ("rtc/Alarm", .scheduled),
            ("Idle Sleep", .idle),
            ("Clamshell Sleep", .lidClosed),
            ("Maintenance Sleep", .backToSleep),
            ("Sleep Service Back to Sleep", .backToSleep),
            ("Notification Wake Back to Sleep", .backToSleep),
            ("Software Sleep pid=180", .requested),
            ("Power Button Sleep", .powerButton),
            ("Low Power Sleep", .lowBattery),
            ("Thermal Emergency Sleep", .thermal),
            ("XYZ.Wake foo", nil),
        ]
        for (detail, expected) in cases {
            suite.expect(PMReason.classify(detail) == expected, "\(detail) means \(expected.map(\.rawValue) ?? "nothing known")")
        }
        suite.expect(PowerReasonStrings.de.label(of: "NUB.SPMI0Sw3IRQ nub-spmi0.0x02 rtc/Maintenance") == "Wartung (Power Nap)"
                     && PowerReasonStrings.de.label(of: "XYZ.Wake foo") == "XYZ.Wake foo",
                     "a known reason is named in words, an unknown one keeps its raw text")
        for language in AppLanguage.allCases {
            let strings = FeatureStrings.powerReasons(language)
            let labels = PMReason.allCases.map(strings.label)
            let helps = PMReason.allCases.compactMap(strings.help)
            suite.expect(labels.allSatisfy { !$0.isEmpty } && Set(labels).count == labels.count
                         && helps.count == 5 && helps.allSatisfy { !$0.isEmpty }
                         && !(labels + helps).contains { $0.contains("'") },
                         "every reason has its own words in \(language), and the unseen wakes explain themselves")
        }
    }

    private static func historyInspector(_ suite: TestSuite) {
        let start = berlinDate(12, 8, 9)
        let end = berlinDate(12, 8, 11)
        let now = berlinDate(12, 8, 12)
        let interval = PMInterval(start: start, end: end, value: PMState.active)
        func span(_ id: String, _ type: String, _ from: Date, _ to: Date?) -> PMAssertionSpan {
            PMAssertionSpan(start: from, end: to, pid: 1, process: id, type: type, name: "n", logID: id)
        }
        let spans = [span("short", "PreventUserIdleSystemSleep", berlinDate(12, 8, 9, 30), berlinDate(12, 8, 9, 40)),
                     span("long", "NoIdleSleepAssertion", berlinDate(12, 8, 8), berlinDate(12, 8, 10)),
                     span("held", "PreventSystemSleep", berlinDate(12, 8, 10, 30), nil),
                     span("video", "PreventUserIdleDisplaySleep", berlinDate(12, 8, 10), berlinDate(12, 8, 13)),
                     span("task", "BackgroundTask", berlinDate(12, 8, 9), berlinDate(12, 8, 10)),
                     span("before", "PreventUserIdleSystemSleep", berlinDate(12, 8, 7), berlinDate(12, 8, 9))]
        let events = [PMEvent(at: start.addingTimeInterval(2), kind: .wake, detail: "EC.LidOpen", source: .log),
                      PMEvent(at: start, kind: .unlock),
                      PMEvent(at: end.addingTimeInterval(-10), kind: .sleep, detail: "Idle Sleep", source: .log),
                      PMEvent(at: end.addingTimeInterval(1), kind: .sleep, detail: "Clamshell Sleep", source: .log)]
        let inspection = PMHistory.inspect(interval, events: events, spans: spans, now: now)
        suite.expect(inspection.began == "EC.LidOpen" && inspection.ended == "Clamshell Sleep",
                     "the reasons come from sleep and wake events at the edges of the interval")
        suite.expect(inspection.blockers.map(\.span.logID) == ["long", "held", "short"]
                     && inspection.blockers.map(\.overlap) == [3600, 1800, 600],
                     "sleep blockers are sorted by how long they overlapped; held ones run until now")
        suite.expect(inspection.display.map(\.span.logID) == ["video"] && inspection.display.first?.overlap == 3600,
                     "display assertions are listed apart; short system tasks and earlier spans are left out")
        suite.expect(inspection.blockers.map(\.total) == [7200, 5400, 600]
                     && !inspection.blockers.contains(where: \.isLongRunning),
                     "each blocker knows how long it was held in all, until now if still held")

        let days = span("days", "PreventUserIdleSystemSleep", berlinDate(12, 5, 0, 14), nil)
        let ended = span("ended", "PreventUserIdleSystemSleep", berlinDate(12, 6, 9), berlinDate(12, 8, 9, 50))
        let withDays = PMHistory.inspect(interval, events: events, spans: spans + [ended, days], now: now)
        suite.expect(withDays.blockers.map(\.span.logID) == ["days", "ended", "long", "held", "short"]
                     && withDays.blockers.prefix(2).allSatisfy(\.isLongRunning)
                     && withDays.blockers.first?.total == now.timeIntervalSince(berlinDate(12, 5, 0, 14)),
                     "blockers held for more than a day come first, the longest first, however little they overlapped")
        suite.expect(PMHistory.Held(span: days, overlap: 1, total: PMHistory.longRunning).isLongRunning
                     && !PMHistory.Held(span: days, overlap: 1, total: PMHistory.longRunning - 1).isLongRunning,
                     "a day held is long-running")

        for state in [PMState.sleep, .darkWake, .off] {
            let asleep = PMHistory.inspect(PMInterval(start: start, end: end, value: state), events: events,
                                           spans: spans, now: now)
            suite.expect(asleep.blockers.isEmpty && asleep.display.isEmpty && asleep.began == "EC.LidOpen",
                         "a stretch the Mac was not awake for names no blockers and no held display (\(state))")
        }
        let unknown = PMHistory.inspect(PMInterval(start: start, end: end, value: .unknown), events: events,
                                        spans: spans, now: now)
        suite.expect(unknown.blockers.map(\.span.logID) == ["long", "held", "short"] && unknown.display.isEmpty,
                     "a stretch without data names its blockers, as the Blocked lane shows them, but no held display")

        let day = DateInterval(start: berlinDate(12, 8, 0), end: berlinDate(12, 9, 0))
        suite.expect(PMHistory.hoverDate(start, in: day, loadedAt: now) == start
                     && PMHistory.hoverDate(now, in: day, loadedAt: now) == now.addingTimeInterval(-1)
                     && PMHistory.hoverDate(day.end, in: day, loadedAt: day.end.addingTimeInterval(60))
                         == day.end.addingTimeInterval(-1)
                     && PMHistory.hoverDate(now.addingTimeInterval(1), in: day, loadedAt: now) == nil
                     && PMHistory.hoverDate(day.start.addingTimeInterval(-1), in: day, loadedAt: now) == nil,
                     "the pointer at the end of the data or the day refers to the last state, after it to none")
        suite.expect(PMHistory.interval(at: PMHistory.hoverDate(end, in: day, loadedAt: end)!, in: [interval]) == interval,
                     "the last state is found at the right edge")

        let quiet = PMHistory.inspect(PMInterval(start: berlinDate(12, 8, 1), end: berlinDate(12, 8, 2), value: .sleep),
                                      events: events, spans: spans, now: now)
        suite.expect(quiet.began == nil && quiet.ended == nil && quiet.blockers.isEmpty && quiet.display.isEmpty,
                     "an interval without events or assertions has nothing to say")
    }

    private static func historyStrings(_ suite: TestSuite) {
        for strings in [PowerHistoryStrings.enUS, .de] {
            let texts = [strings.windowTitle, strings.day, strings.week, strings.today, strings.previous, strings.next,
                         strings.showDarkWake, strings.laneState, strings.lanePower, strings.laneBlocked,
                         strings.powerAC, strings.powerBattery, strings.powerUPS, strings.powerUnknown,
                         strings.inspectorEmpty, strings.whyAwake, strings.nothingBlocked, strings.mayHaveKeptAwake,
                         strings.keptDisplay,
                         strings.stillHeld, strings.longRunning, strings.longRunningHint, strings.totalsDay, strings.totalsWeek, strings.wakeReasons, strings.noData,
                         strings.showHistory, strings.clearHistory, strings.clearTitle, strings.clearMessage,
                         strings.clearButton, strings.cancel]
            suite.expect(texts.allSatisfy { !$0.isEmpty } && Set(texts).count == texts.count,
                         "the window has distinct texts in English and German")
            let formats = [strings.beganFormat, strings.endedFormat, strings.heldFormat, strings.awakeFormat,
                           strings.asleepFormat]
            suite.expect(formats.allSatisfy { String(format: $0, "X7").contains("X7") }
                         && [strings.darkWakesFormat, strings.wakesFormat].allSatisfy { String(format: $0, 7).contains("7") }
                         && String(format: strings.heldSinceFormat, "X7", "Y8").contains("X7")
                         && String(format: strings.heldSinceFormat, "X7", "Y8").contains("Y8"),
                         "the window's formats take their value")
            suite.expect(!texts.contains { $0.contains("'") }, "the window's texts use typographic apostrophes")
        }
        let panel = PowerManagementPanelStrings.de
        suite.expect(Set(PMState.allCases.map { panel.name(of: $0) }).count == PMState.allCases.count
                     && Set(PMBlockerImpact.allCases.map { panel.impactText($0) }).count == PMBlockerImpact.allCases.count,
                     "every state and every impact has its own name")
    }
}
