// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Reads `pmset -g log` (docs/POWER-MANAGEMENT-PLAN.md §3.4, M3). It needs no
/// permission and reaches back about a week; one run costs about a second of
/// CPU, so it runs at launch, a while after a full wake and once a day, never
/// on a nearly empty battery.
enum PowerLogImporter {
    /// The first import after the recording starts.
    static let launchDelay: TimeInterval = 20
    /// After a full wake: the Mac is busy enough right then.
    static let wakeDelay: TimeInterval = 120
    /// At least this often while the recording runs.
    static let interval: TimeInterval = 86_400
    /// Below this charge on battery, no import.
    static let minimumCharge = 10

    /// Whether the battery is too low for a run.
    static func batteryTooLow(_ battery: BatteryInfo?) -> Bool {
        guard let battery else { return false }
        return battery.isOnBattery && battery.percent < minimumCharge
    }

    /// Runs `pmset -g log` and parses it; `nil` when it failed or timed out.
    /// Blocks for about a second: call it off the main thread.
    static func read(now: Date, bootTime: Date?) -> PMLogParse? {
        let result = BoundedProcessRunner.run("/usr/bin/pmset", ["-g", "log"], timeout: 10,
                                              maxOutputBytes: 64 * 1024 * 1024)
        guard !result.timedOut, result.status == 0 else { return nil }
        return PMLogParser.parse(String(decoding: result.output, as: UTF8.self), now: now, bootTime: bootTime)
    }
}
