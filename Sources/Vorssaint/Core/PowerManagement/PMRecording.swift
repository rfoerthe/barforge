// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// What the recorder can read about the Mac at any moment.
struct PMSnapshot: Equatable {
    var displayOn: Bool
    /// The screen is locked.
    var screenLocked: Bool
    /// This login session is not the one on screen (fast user switching).
    var sessionAway: Bool
    /// `nil` when it cannot be read.
    var power: PMPowerReading?

    var locked: Bool { screenLocked || sessionAway }

    /// What the history assumes right after `appStart` (see `PMTimeline`).
    static let afterStart = PMSnapshot(displayOn: true, screenLocked: false, sessionAway: false, power: nil)
}

/// The decisions of the recorder, as pure functions: which events to write
/// when recording starts, and which observed changes are worth a row.
enum PMRecording {
    /// A battery charge is written again only after it moved this far.
    static let chargeStep = 5

    /// The last events after which a reboot needs no inferred shutdown: the
    /// Mac was seen going off, going to sleep, or Barforge stopped watching
    /// (then the time until the boot stays unknown).
    static let endKinds: Set<PMEventKind> = [.shutdown, .sleep, .appStop]

    /// The events that open a recording at `now`, before the first
    /// `update` from `PMSnapshot.afterStart`.
    ///
    /// When the Mac booted after the last event, the boot is written, and if
    /// that last event says the Mac was awake (a crash, a power loss, a
    /// forced restart) an inferred shutdown at that moment ends the awake time.
    static func startEvents(last: PMEvent?, bootTime: Date?, now: Date) -> [PMEvent] {
        var events: [PMEvent] = []
        if let bootTime, bootTime <= now, last.map({ $0.at < bootTime }) ?? true {
            if let last, !endKinds.contains(last.kind) {
                events.append(PMEvent(at: last.at, kind: .shutdown, detail: "inferred"))
            }
            events.append(PMEvent(at: bootTime, kind: .boot))
        }
        events.append(PMEvent(at: now, kind: .appStart))
        return events
    }

    /// The events that bring `recorded` (what the history says) to
    /// `observed`, and `recorded` updated to match. A battery charge that
    /// moved only a little is not written, and `recorded` keeps the old one,
    /// so a slow drift is still written once it adds up.
    static func update(_ recorded: inout PMSnapshot, with observed: PMSnapshot, at time: Date) -> [PMEvent] {
        var events: [PMEvent] = []
        if observed.displayOn != recorded.displayOn {
            events.append(PMEvent(at: time, kind: observed.displayOn ? .displayOn : .displayOff))
        }
        if observed.locked != recorded.locked {
            let detail = observed.sessionAway && !observed.screenLocked ? "session" : nil
            events.append(PMEvent(at: time, kind: observed.locked ? .lock : .unlock,
                                  detail: observed.locked ? detail : nil))
        }
        recorded.displayOn = observed.displayOn
        recorded.screenLocked = observed.screenLocked
        recorded.sessionAway = observed.sessionAway
        if let power = observed.power, powerChanged(from: recorded.power, to: power) {
            events.append(PMEvent(at: time, kind: .powerSource, detail: power.detail))
            recorded.power = power
        }
        return events
    }

    /// A new source, a first reading, a charge that moved by `chargeStep`
    /// or reached full.
    static func powerChanged(from old: PMPowerReading?, to new: PMPowerReading) -> Bool {
        guard let old, old.source == new.source else { return true }
        switch (old.charge, new.charge) {
        case (nil, nil): return false
        case let (before?, after?): return abs(after - before) >= chargeStep || (after == 100 && before != 100)
        default: return true
        }
    }
}
