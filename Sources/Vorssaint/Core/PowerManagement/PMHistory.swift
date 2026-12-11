// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// The logic of the Power History window (docs/POWER-MANAGEMENT-PLAN.md, M5)
/// as pure functions: which days it can show, the DarkWake filter, the
/// totals, and what the inspector says about one interval.
enum PMHistory {
    /// How many days the window reaches back, today included.
    static let days = PMTimeline.keepDays
    /// A row in the week view.
    static let weekDays = 7
    /// An event this close to the edge of an interval explains it.
    static let reasonTolerance: TimeInterval = 3
    /// An assertion held this long keeps the Mac awake day after day: on its
    /// own it is the answer to "why didn't it sleep?".
    static let longRunning: TimeInterval = 86_400

    // MARK: Days

    /// The first day the window offers (local midnight).
    static func firstDay(today: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: today)
        return calendar.date(byAdding: .day, value: -(days - 1), to: start) ?? start
    }

    /// `day` moved into the days the window offers, as local midnight.
    static func clamp(_ day: Date, today: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: day)
        return min(max(start, firstDay(today: today, calendar: calendar)), calendar.startOfDay(for: today))
    }

    /// The local days of the week that ends with `lastDay`, oldest first.
    static func week(endingWith lastDay: Date, calendar: Calendar) -> [DateInterval] {
        let last = calendar.startOfDay(for: lastDay)
        return (0 ..< weekDays).reversed().compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: last).map { PMTimeline.day(containing: $0, calendar: calendar) }
        }
    }

    /// `states` cut to `range`.
    static func clip<V>(_ intervals: [PMInterval<V>], to range: DateInterval) -> [PMInterval<V>] {
        intervals.compactMap { interval in
            let start = max(interval.start, range.start)
            let end = min(interval.end, range.end)
            return start < end ? PMInterval(start: start, end: end, value: interval.value) : nil
        }
    }

    /// With the DarkWake filter off, a DarkWake counts as part of the sleep
    /// around it.
    static func hidingDarkWake(_ states: [PMInterval<PMState>]) -> [PMInterval<PMState>] {
        var result: [PMInterval<PMState>] = []
        for interval in states {
            let value = interval.value == .darkWake ? PMState.sleep : interval.value
            if let last = result.last, last.value == value, last.end == interval.start {
                result[result.count - 1] = PMInterval(start: last.start, end: interval.end, value: value)
            } else {
                result.append(PMInterval(start: interval.start, end: interval.end, value: value))
            }
        }
        return result
    }

    /// The interval at `date`.
    static func interval(at date: Date, in states: [PMInterval<PMState>]) -> PMInterval<PMState>? {
        states.first { $0.start <= date && date < $0.end }
    }

    /// The time the pointer refers to inside `range`, none outside it or
    /// after the data loaded. A state ends where the next begins, so the very
    /// end belongs to none: the pointer there means the moment just before.
    static func hoverDate(_ date: Date, in range: DateInterval, loadedAt: Date) -> Date? {
        let end = min(range.end, loadedAt)
        guard date >= range.start, date <= end else { return nil }
        return date < end ? date : max(range.start, end.addingTimeInterval(-1))
    }

    // MARK: Totals

    struct ReasonCount: Equatable {
        let reason: PMReasonGroup
        let count: Int
    }

    struct Stats: Equatable {
        var totals: [PMState: TimeInterval] = [:]
        var darkWakes = 0
        var wakes = 0
        /// Most frequent first.
        var wakeReasons: [ReasonCount] = []

        /// Asleep, DarkWake included.
        var asleep: TimeInterval { (totals[.sleep] ?? 0) + (totals[.darkWake] ?? 0) }
        /// Awake in any form.
        var awake: TimeInterval { totals.filter(\.key.isAwake).values.reduce(0, +) }
    }

    /// Time per state, DarkWakes and wakes with their most frequent reasons,
    /// for the events inside `range`. A DarkWake seen by the log and by
    /// nobody else counts once; reasons are grouped by what they mean.
    static func stats(states: [PMInterval<PMState>], events: [PMEvent], range: DateInterval,
                      topReasons: Int = 3) -> Stats {
        var stats = Stats()
        for interval in clip(states, to: range) { stats.totals[interval.value, default: 0] += interval.duration }
        var reasons: [PMReasonGroup: Int] = [:]
        for event in events where range.contains(event.at) && event.at < range.end {
            switch event.kind {
            case .darkWake: stats.darkWakes += 1
            case .wake: stats.wakes += 1
            default: continue
            }
            if let detail = event.detail { reasons[PMReasonGroup(detail), default: 0] += 1 }
        }
        stats.wakeReasons = reasons
            .map { ReasonCount(reason: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.reason < $1.reason }
            .prefix(topReasons)
            .map { $0 }
        return stats
    }

    /// A reason whose meaning is not known: "smc.sysState.Wake(0x70070000)
    /// wifibt SMC.OutboxNotEmpty …" → "smc.sysState.Wake wifibt": the register
    /// values and the long tail of driver names differ from wake to wake, the
    /// start says what woke it.
    static func reasonGroup(_ detail: String) -> String {
        let cleaned = detail.replacingOccurrences(of: #"\(0x[0-9A-Fa-f]+\)"#, with: "", options: .regularExpression)
        let words = cleaned.split(separator: " ").prefix(2)
        return words.isEmpty ? detail : words.joined(separator: " ")
    }

    // MARK: Inspector

    /// An assertion held during the interval, for how much of it, and for how
    /// long in all (until now if it is still held).
    struct Held: Equatable {
        let span: PMAssertionSpan
        let overlap: TimeInterval
        let total: TimeInterval

        var isLongRunning: Bool { total >= PMHistory.longRunning }
    }

    struct Inspection: Equatable {
        let interval: PMInterval<PMState>
        /// Why it began and why it ended, when an event at its edge says so.
        let began: String?
        let ended: String?
        /// What kept the Mac from sleeping: those held for more than a day
        /// first, longest first, then by how long they overlapped. The answer
        /// to "why didn't it sleep?".
        let blockers: [Held]
        /// What kept only the display on.
        let display: [Held]
    }

    /// What the inspector shows for `interval`. Spans still held run until
    /// `now`. Blockers only while the Mac was awake or nothing is known,
    /// held displays only while it was awake.
    static func inspect(_ interval: PMInterval<PMState>, events: [PMEvent], spans: [PMAssertionSpan],
                        now: Date) -> Inspection {
        func reason(at time: Date) -> String? {
            events
                .filter { [.sleep, .wake, .darkWake].contains($0.kind) && $0.detail != nil
                    && abs($0.at.timeIntervalSince(time)) <= reasonTolerance }
                .min { abs($0.at.timeIntervalSince(time)) < abs($1.at.timeIntervalSince(time)) }?
                .detail
        }
        var blockers: [Held] = []
        var display: [Held] = []
        // Asleep, in a DarkWake or off, a held assertion does not explain the
        // stretch: the Mac was not kept awake. Without data a blocker is the
        // only hint, as on the Blocked lane; a held display says nothing.
        for span in spans where interval.value.canBeBlocked {
            let end = span.end ?? now
            let overlap = min(end, interval.end).timeIntervalSince(max(span.start, interval.start))
            guard overlap > 0 else { continue }
            let held = Held(span: span, overlap: overlap, total: end.timeIntervalSince(span.start))
            switch PMBlockerClassifier.impact(ofType: span.type) {
            case .preventsSleep: blockers.append(held)
            case .keepsDisplayOn: if interval.value.isAwake { display.append(held) }
            case .transient, .normal: break
            }
        }
        let order: (Held, Held) -> Bool = {
            if $0.isLongRunning != $1.isLongRunning { return $0.isLongRunning }
            if $0.isLongRunning, $0.total != $1.total { return $0.total > $1.total }
            return $0.overlap != $1.overlap ? $0.overlap > $1.overlap : $0.span.start < $1.span.start
        }
        return Inspection(interval: interval, began: reason(at: interval.start), ended: reason(at: interval.end),
                          blockers: blockers.sorted(by: order), display: display.sorted(by: order))
    }
}
