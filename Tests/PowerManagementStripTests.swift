// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management M4: the layout of the 24-hour strip in the panel.
extension PowerManagementTests {
    static func strip(_ suite: TestSuite) {
        stripLayout(suite)
        stripBlocked(suite)
        stripTicks(suite)
        stripStrings(suite)
    }

    private static let stripNow = Date(timeIntervalSince1970: 1_796_000_000)

    private static func ago(_ hours: Double) -> Date { stripNow.addingTimeInterval(-hours * 3600) }

    private static func stripLayout(_ suite: TestSuite) {
        let range = PMStrip.range(now: stripNow)
        suite.expect(range.duration == 86_400 && range.end == stripNow, "the strip shows the last 24 hours")
        suite.expect(PMStrip.x(ago(12), in: range, width: 240) == 120
                     && PMStrip.x(ago(30), in: range, width: 240) == 0
                     && PMStrip.x(stripNow.addingTimeInterval(60), in: range, width: 240) == 240
                     && PMStrip.date(atX: 60, in: range, width: 240) == ago(18),
                     "times map to positions and back, clamped to the strip")

        let states = [PMInterval(start: ago(30), end: ago(20), value: PMState.unknown),
                      PMInterval(start: ago(20), end: ago(8), value: .sleep),
                      PMInterval(start: ago(8), end: ago(2), value: .active),
                      PMInterval(start: ago(2), end: stripNow, value: .displayOff)]
        let segments = PMStrip.segments(states, range: range, width: 240)
        suite.expect(segments.map(\.state) == [.unknown, .sleep, .active, .displayOff]
                     && segments.first?.start == range.start && segments.first?.x0 == 0
                     && segments[1].x0 == 40 && segments[1].x1 == 160 && segments.last?.x1 == 240,
                     "segments are clipped to the strip and placed")
        suite.expect(PMStrip.segment(atX: 100, in: segments)?.state == .sleep
                     && PMStrip.segment(atX: 160, in: segments)?.state == .active
                     && PMStrip.segment(atX: 240, in: segments)?.state == .displayOff
                     && PMStrip.segment(atX: 100, in: []) == nil,
                     "hovering finds the segment under the pointer, the right edge included")
        suite.expect(segments[1].duration == 12 * 3600, "a segment knows its length")

        let order: [PMState] = [.active, .displayOff, .darkWake, .sleep, .off]
        suite.expect(zip(order, order.dropFirst()).allSatisfy { PMStrip.height(of: $0) > PMStrip.height(of: $1) }
                     && PMStrip.height(of: .off) > 0
                     && PMStrip.height(of: .locked) == PMStrip.height(of: .active),
                     "the more awake, the taller: the strip reads without its colors")
        let totals = PMStrip.totals(states)
        suite.expect(totals[.sleep] == 12 * 3600 && totals[.active] == 6 * 3600 && totals[.locked] == nil,
                     "the time in each state adds up")
    }

    private static func stripBlocked(_ suite: TestSuite) {
        let range = PMStrip.range(now: stripNow)
        func span(_ type: String, _ from: Double, _ to: Double?) -> PMAssertionSpan {
            PMAssertionSpan(start: ago(from), end: to.map(ago), pid: 1, process: "p", type: type, name: "n",
                            logID: "\(type)\(from)")
        }
        let blocked = PMStrip.blocked([span("PreventUserIdleSystemSleep", 30, 22),
                                       span("PreventUserIdleSystemSleep", 10, 6),
                                       span("NoIdleSleepAssertion", 7, 4),
                                       span("PreventUserIdleDisplaySleep", 3, 1),
                                       span("PreventSystemSleep", 1, nil)],
                                      states: [PMInterval(start: ago(30), end: stripNow, value: .active)],
                                      range: range, now: stripNow)
        suite.expect(blocked == [DateInterval(start: ago(24), end: ago(22)), DateInterval(start: ago(10), end: ago(4)),
                                 DateInterval(start: ago(1), end: stripNow)],
                     "overlapping sleep blockers become one stretch; display-only assertions do not count; held ones run until now")
        suite.expect(PMStrip.blocked([], states: [PMInterval(start: ago(30), end: stripNow, value: .active)],
                                     range: range, now: stripNow).isEmpty, "nothing held, nothing blocked")

        // Held all day, while the Mac went through every state.
        let states = [PMInterval(start: ago(24), end: ago(20), value: PMState.active),
                      PMInterval(start: ago(20), end: ago(18), value: .displayOff),
                      PMInterval(start: ago(18), end: ago(14), value: .sleep),
                      PMInterval(start: ago(14), end: ago(13), value: .darkWake),
                      PMInterval(start: ago(13), end: ago(10), value: .off),
                      PMInterval(start: ago(10), end: ago(8), value: .unknown),
                      PMInterval(start: ago(8), end: ago(6), value: .locked),
                      PMInterval(start: ago(6), end: stripNow, value: .sleep)]
        let allDay = PMStrip.blocked([span("PreventUserIdleSystemSleep", 30, nil)], states: states,
                                     range: range, now: stripNow)
        suite.expect(allDay == [DateInterval(start: ago(24), end: ago(18)), DateInterval(start: ago(10), end: ago(6))],
                     "the lane shows a blocker only while the Mac was awake or nothing is known; touching states join")
    }

    private static func stripTicks(_ suite: TestSuite) {
        var berlin = Calendar(identifier: .gregorian)
        berlin.timeZone = TimeZone(identifier: "Europe/Berlin")!
        func at(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            berlin.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
        }
        let ticks = PMStrip.ticks(in: PMStrip.range(now: at(12, 8, 17, 40)), calendar: berlin)
        suite.expect(ticks == [at(12, 7, 18), at(12, 8, 0), at(12, 8, 6), at(12, 8, 12)],
                     "the marks sit at 0, 6, 12 and 18 o'clock")
        let spring = PMStrip.ticks(in: PMStrip.range(now: at(3, 29, 13)), calendar: berlin)
        let autumn = PMStrip.ticks(in: PMStrip.range(now: at(10, 25, 13)), calendar: berlin)
        suite.expect(spring == [at(3, 28, 18), at(3, 29, 0), at(3, 29, 6), at(3, 29, 12)]
                     && autumn == [at(10, 24, 18), at(10, 25, 0), at(10, 25, 6), at(10, 25, 12)],
                     "the marks stay on the full hours when the clocks change")
        suite.expect(PMStrip.ticks(in: PMStrip.range(now: at(12, 8, 18)), calendar: berlin).last == at(12, 8, 18),
                     "a mark at now is shown")
    }

    private static func stripStrings(_ suite: TestSuite) {
        for strings in [PowerManagementPanelStrings.enUS, .de] {
            let texts = [strings.stripTitle, strings.stripNoHistory, strings.stripBlocked, strings.stripNow,
                         strings.stateActive, strings.stateLocked, strings.stateDisplayOff, strings.stateDarkWake,
                         strings.stateSleep, strings.stateOff, strings.stateUnknown, strings.darkWakeHelp]
            suite.expect(texts.allSatisfy { !$0.isEmpty } && Set(texts).count == texts.count
                         && String(format: strings.stripAsleepFormat, "2 h").contains("2 h"),
                         "the strip has distinct texts in English and German")
            suite.expect(strings.help(for: .darkWake) == strings.darkWakeHelp && strings.help(for: .sleep).isEmpty,
                         "only DarkWake explains itself in a tooltip")
        }
    }
}
