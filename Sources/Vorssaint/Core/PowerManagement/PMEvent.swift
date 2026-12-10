// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// What happened. The raw values are stored in the database: never rename one.
enum PMEventKind: String, CaseIterable {
    /// Barforge started recording (launch, or the feature turned on).
    case appStart
    /// Barforge stopped recording (quit, or the feature turned off).
    case appStop
    /// Barforge is still recording. Beats without a gap share one row:
    /// `detail` holds when that run began (ms since 1970), `at` its latest
    /// beat. Rows written before runs were kept have no `detail`.
    case heartbeat
    /// The Mac started up (from `kern.boottime`).
    case boot
    /// The Mac is shutting down, or was off. `detail` "inferred" when it was
    /// derived from a reboot nobody saw coming.
    case shutdown
    case sleep, wake, darkWake
    case displayOn, displayOff
    /// The screen locked, or (`detail` "session") another user took over.
    case lock, unlock
    /// The power source or the battery charge changed (`PMPowerReading`).
    case powerSource
}

/// Who saw it.
enum PMEventSource: String {
    /// Barforge's own observers.
    case recorder
    /// `pmset -g log` (M3).
    case log
}

/// One recorded event.
struct PMEvent: Equatable {
    var at: Date
    var kind: PMEventKind
    /// The reason ("Idle Sleep", "HID Activity"), a `PMPowerReading`, or a note.
    var detail: String?
    var source: PMEventSource = .recorder

    init(at: Date, kind: PMEventKind, detail: String? = nil, source: PMEventSource = .recorder) {
        self.at = at
        self.kind = kind
        self.detail = detail
        self.source = source
    }

    /// A heartbeat row for the run of beats from `since` to `at`.
    static func heartbeat(at: Date, since: Date) -> PMEvent {
        PMEvent(at: at, kind: .heartbeat, detail: String(Int64((since.timeIntervalSince1970 * 1000).rounded())))
    }

    /// For a heartbeat, when its run of beats began; `nil` for a single beat
    /// or a row written before runs were kept.
    var beatingSince: Date? {
        guard kind == .heartbeat, let detail, let ms = Int64(detail) else { return nil }
        let since = Date(timeIntervalSince1970: Double(ms) / 1000)
        return since < at ? since : nil
    }

    /// The events that reset everything before them; reading a range starts
    /// at the latest of these before it.
    static let anchorKinds: Set<PMEventKind> = [.appStart, .appStop, .boot, .shutdown]
}

enum PMPowerSourceKind: String, Equatable {
    case ac, battery, ups
}

/// The power source and, on a Mac with a battery, its charge. Stored as the
/// event detail: "battery 54", "ac 80", "ac".
struct PMPowerReading: Equatable {
    let source: PMPowerSourceKind
    let charge: Int?

    init(source: PMPowerSourceKind, charge: Int? = nil) {
        self.source = source
        self.charge = charge
    }

    init?(detail: String?) {
        let parts = detail?.split(separator: " ") ?? []
        guard let first = parts.first, let source = PMPowerSourceKind(rawValue: String(first)) else { return nil }
        self.init(source: source, charge: parts.count > 1 ? Int(parts[1]) : nil)
    }

    var detail: String { charge.map { "\(source.rawValue) \($0)" } ?? source.rawValue }
}

/// The state of the Mac at a moment, for the State lane.
enum PMState: String, CaseIterable {
    case active, locked, displayOff, darkWake, sleep, off, unknown

    /// The states in which the Mac is fully awake. Only for these does the
    /// inspector say why it stayed awake and what kept the display on; in a
    /// DarkWake, asleep or off a held assertion explains nothing.
    var isAwake: Bool {
        switch self {
        case .active, .locked, .displayOff: return true
        case .darkWake, .sleep, .off, .unknown: return false
        }
    }

    /// The states in which the Blocked lane and the captions show a held
    /// blocker: awake, and also without data, where a recorded blocker may
    /// be the only hint at what the Mac did.
    var canBeBlocked: Bool { isAwake || self == .unknown }
}

/// A stretch of time with one value.
struct PMInterval<Value: Equatable>: Equatable {
    let start: Date
    let end: Date
    let value: Value

    var duration: TimeInterval { end.timeIntervalSince(start) }
}
