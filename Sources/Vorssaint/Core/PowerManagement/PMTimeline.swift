// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Turns recorded events into the lanes of the chart: one state at a time,
/// and the power source. Intervals are never stored; they are computed from
/// the events on every query, so a later import can fill a gap.
enum PMTimeline {
    /// How often the recorder notes that it is still running.
    static let heartbeatInterval: TimeInterval = 300
    /// Silence while awake longer than this means Barforge was not running
    /// (a crash or a hang): the time after the last sign of life plus one
    /// heartbeat becomes unknown.
    static let maxSilence: TimeInterval = 2 * heartbeatInterval + 60
    /// How long the history is kept.
    static let keepDays = 30

    struct Lanes: Equatable {
        var states: [PMInterval<PMState>]
        /// `nil` where the source is unknown (Barforge not running, Mac off).
        var power: [PMInterval<PMPowerSourceKind?>]
    }

    /// The lanes for `[from, to)`, cut off at `now`. `events` must reach back
    /// to the latest anchor (`PMEvent.anchorKinds`) before `from`, or the
    /// start of the range is unknown.
    static func lanes(_ events: [PMEvent], from: Date, to: Date, now: Date) -> Lanes {
        let end = min(to, now)
        guard from < end else { return Lanes(states: [], power: []) }
        // A clock set back leaves events out of order: replay them by time,
        // keeping the recorded order among equal times.
        let sorted = expandingHeartbeats(events).enumerated()
            .sorted { $0.element.at != $1.element.at ? $0.element.at < $1.element.at : $0.offset < $1.offset }
            .map(\.element)

        var replay = Replay()
        var states = LaneBuilder<PMState>(initial: replay.state)
        var power = LaneBuilder<PMPowerSourceKind?>(initial: replay.powerValue)
        func mark(_ at: Date) {
            states.change(to: replay.state, at: at)
            power.change(to: replay.powerValue, at: at)
        }
        for event in sorted where event.at < end {
            if let silent = replay.silenceStart(before: event.at) {
                replay.fellSilent()
                mark(silent)
            }
            replay.apply(event)
            mark(event.at)
        }
        if let silent = replay.silenceStart(before: end) {
            replay.fellSilent()
            mark(silent)
        }
        return Lanes(states: states.finish(from: from, to: end), power: power.finish(from: from, to: end))
    }

    /// The events with every run of heartbeats spelled out again as one beat
    /// per interval, so the replay sees Barforge alive all through the run
    /// and not just at its last beat.
    static func expandingHeartbeats(_ events: [PMEvent]) -> [PMEvent] {
        events.flatMap { event -> [PMEvent] in
            guard var since = event.beatingSince else { return [event] }
            // No run reaches further back than the history is kept.
            since = max(since, event.at.addingTimeInterval(-Double(keepDays + 1) * 86_400))
            let beats = Int(event.at.timeIntervalSince(since) / heartbeatInterval)
            return (0 ... beats).compactMap { index -> PMEvent? in
                let at = since.addingTimeInterval(Double(index) * heartbeatInterval)
                return at < event.at ? PMEvent(at: at, kind: .heartbeat) : nil
            } + [event]
        }
    }

    /// The local day around `date`: 23 or 25 hours on the days the clock changes.
    static func day(containing date: Date, calendar: Calendar) -> DateInterval {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return DateInterval(start: start, end: end)
    }

    /// Events before this moment are deleted. One day more than is shown, so
    /// the first day shown still knows how it began.
    static func retentionCutoff(now: Date) -> Date {
        now.addingTimeInterval(-Double(keepDays + 1) * 86_400)
    }

    /// The replayed state of the Mac.
    private struct Replay {
        enum System { case on, sleep, darkWake }

        var known = false
        /// Barforge is recording (between `appStart` and `appStop`, and not
        /// silent): only then does silence mean anything, and a row from it
        /// after a silence means it hung and is back.
        var recording = false
        var off = false
        var system = System.on
        var displayOn = true
        var locked = false
        var power: PMPowerSourceKind?
        /// The last row from the recorder.
        var lastSeen: Date?

        var state: PMState {
            if off { return .off }
            if !known { return .unknown }
            switch system {
            case .sleep: return .sleep
            case .darkWake: return .darkWake
            case .on: return !displayOn ? .displayOff : locked ? .locked : .active
            }
        }

        var powerValue: PMPowerSourceKind? { off || !known ? nil : power }

        /// Where unknown begins, if Barforge fell silent while the Mac was
        /// awake. Asleep or in DarkWake, apps do not run, so silence is normal;
        /// what only the log knows has no heartbeat to miss.
        func silenceStart(before time: Date) -> Date? {
            guard recording, known, !off, system == .on, let lastSeen,
                  time.timeIntervalSince(lastSeen) > PMTimeline.maxSilence else { return nil }
            return lastSeen.addingTimeInterval(PMTimeline.heartbeatInterval)
        }

        mutating func fellSilent() {
            known = false
            recording = false
        }

        mutating func apply(_ event: PMEvent) {
            switch event.kind {
            case .appStart:
                known = true
                recording = true
                off = false
                system = .on
                displayOn = true
                locked = false
            case .appStop:
                known = false
                recording = false
            case .heartbeat: break
            case .boot:
                off = false
                known = false
                recording = false
                system = .on
            case .shutdown: off = true
            case .sleep: system = .sleep
            case .wake: system = .on
            case .darkWake: system = .darkWake
            case .displayOn: displayOn = true
            case .displayOff: displayOn = false
            case .lock: locked = true
            case .unlock: locked = false
            case .powerSource: power = PMPowerReading(detail: event.detail)?.source ?? power
            }
            switch event.source {
            case .log:
                // The log sees sleep, wake and the display whether Barforge
                // runs or not; the display turning on means the Mac is awake.
                if [.sleep, .wake, .darkWake, .displayOn, .displayOff].contains(event.kind) { known = true }
                if event.kind == .displayOn { system = .on }
            case .recorder:
                if ![.appStop, .shutdown, .boot].contains(event.kind) {
                    recording = true
                    known = true
                }
                // `willPowerOff` also comes for a logout, and a shutdown can
                // be cancelled: Barforge still beating or waking means it was not off.
                if [.heartbeat, .wake].contains(event.kind) { off = false }
                lastSeen = event.at
            }
        }
    }

    /// Collects the changes of one lane into intervals.
    private struct LaneBuilder<Value: Equatable> {
        private var current: Value
        private var since = Date.distantPast
        private var done: [PMInterval<Value>] = []

        init(initial: Value) { current = initial }

        mutating func change(to value: Value, at time: Date) {
            guard value != current else { return }
            if time > since { done.append(PMInterval(start: since, end: time, value: current)) }
            current = value
            since = max(since, time)
        }

        /// The intervals clipped to `[from, to)`, empty ones dropped and equal
        /// neighbours joined.
        func finish(from: Date, to: Date) -> [PMInterval<Value>] {
            var all = done
            if to > since { all.append(PMInterval(start: since, end: to, value: current)) }
            var result: [PMInterval<Value>] = []
            for interval in all {
                let start = max(interval.start, from)
                let end = min(interval.end, to)
                guard start < end else { continue }
                if let last = result.last, last.value == interval.value, last.end == start {
                    result[result.count - 1] = PMInterval(start: last.start, end: end, value: last.value)
                } else {
                    result.append(PMInterval(start: start, end: end, value: interval.value))
                }
            }
            return result
        }
    }
}
