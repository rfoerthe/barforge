// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// The layout of the 24-hour strip in the panel (docs/POWER-MANAGEMENT-PLAN.md,
/// M4), as pure functions: where each state goes, how tall it is, when sleep
/// was blocked, and where the hour marks sit.
enum PMStrip {
    /// How far back the strip reaches.
    static let span: TimeInterval = 24 * 3600
    /// The hour marks are this many hours apart.
    static let tickHours = 6

    /// The time the strip shows, ending now.
    static func range(now: Date) -> DateInterval {
        DateInterval(start: now.addingTimeInterval(-span), end: now)
    }

    struct Segment: Equatable {
        let start: Date
        let end: Date
        let state: PMState
        let x0: Double
        let x1: Double

        var duration: TimeInterval { end.timeIntervalSince(start) }
    }

    /// The position of `date` on a strip `width` wide.
    static func x(_ date: Date, in range: DateInterval, width: Double) -> Double {
        guard range.duration > 0 else { return 0 }
        let share = date.timeIntervalSince(range.start) / range.duration
        return min(max(share, 0), 1) * width
    }

    /// The time under `x`.
    static func date(atX x: Double, in range: DateInterval, width: Double) -> Date {
        guard width > 0 else { return range.start }
        return range.start.addingTimeInterval(min(max(x / width, 0), 1) * range.duration)
    }

    /// The states placed on the strip, clipped to its range.
    static func segments(_ states: [PMInterval<PMState>], range: DateInterval, width: Double) -> [Segment] {
        states.compactMap { interval in
            let start = max(interval.start, range.start)
            let end = min(interval.end, range.end)
            guard start < end else { return nil }
            return Segment(start: start, end: end, state: interval.value,
                           x0: x(start, in: range, width: width), x1: x(end, in: range, width: width))
        }
    }

    /// The segment under `x`. Between segments (where nothing is drawn yet,
    /// e.g. while loading) none.
    static func segment(atX x: Double, in segments: [Segment]) -> Segment? {
        segments.first { x >= $0.x0 && x < $0.x1 } ?? segments.last.flatMap { x >= $0.x1 && x - $0.x1 < 1 ? $0 : nil }
    }

    /// The height of a state as a share of the lane: the more awake, the
    /// taller, so the strip reads without its colors (plan M4). Off is a
    /// thin line; unknown is full height but drawn only as a faint hatch.
    static func height(of state: PMState) -> Double {
        switch state {
        case .active, .locked, .unknown: return 1
        case .displayOff: return 0.62
        case .darkWake: return 0.42
        case .sleep: return 0.26
        case .off: return 0.1
        }
    }

    /// The stretches in which something kept the Mac from sleeping: the
    /// union of the spans that prevent sleep, clipped to the range and to the
    /// states that can be blocked, so the lane stays empty while the Mac
    /// slept anyway. Spans still held run until `now`.
    static func blocked(_ spans: [PMAssertionSpan], states: [PMInterval<PMState>], range: DateInterval,
                        now: Date) -> [DateInterval] {
        let held = spans
            .filter { PMBlockerClassifier.impact(ofType: $0.type) == .preventsSleep }
            .compactMap { span -> DateInterval? in
                let start = max(span.start, range.start)
                let end = min(span.end ?? now, range.end)
                return start < end ? DateInterval(start: start, end: end) : nil
            }
        let blockable = states.filter(\.value.canBeBlocked)
            .map { DateInterval(start: $0.start, end: $0.end) }
        let parts = union(held).flatMap { stretch in
            blockable.compactMap { state -> DateInterval? in
                let start = max(stretch.start, state.start)
                let end = min(stretch.end, state.end)
                return start < end ? DateInterval(start: start, end: end) : nil
            }
        }
        return union(parts)
    }

    /// Overlapping and touching stretches merged, in order.
    private static func union(_ stretches: [DateInterval]) -> [DateInterval] {
        var union: [DateInterval] = []
        for part in stretches.sorted(by: { $0.start < $1.start }) {
            if let last = union.last, part.start <= last.end {
                union[union.count - 1] = DateInterval(start: last.start, end: max(last.end, part.end))
            } else {
                union.append(part)
            }
        }
        return union
    }

    /// The full hours divisible by `tickHours` inside the range, in local
    /// time. Walked hour by hour, so a clock change keeps the marks on 0, 6,
    /// 12 and 18 o'clock.
    static func ticks(in range: DateInterval, calendar: Calendar) -> [Date] {
        var ticks: [Date] = []
        var hour = range.start
        for _ in 0 ..< Int(range.duration / 3600) + 2 {
            guard let next = calendar.nextDate(after: hour, matching: DateComponents(minute: 0, second: 0),
                                               matchingPolicy: .nextTime),
                  next <= range.end else { break }
            if calendar.component(.hour, from: next) % tickHours == 0 { ticks.append(next) }
            hour = next
        }
        return ticks
    }

    /// The time spent in each state.
    static func totals(_ states: [PMInterval<PMState>]) -> [PMState: TimeInterval] {
        states.reduce(into: [:]) { $0[$1.value, default: 0] += $1.duration }
    }
}
