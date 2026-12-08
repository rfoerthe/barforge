// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// The settings from `pmset -g` that decide whether the Mac sleeps on its
/// own. Only the first value of each key counts: `pmset -g` lists the
/// system-wide settings first and then the ones currently in use.
struct PMPmsetSettings: Equatable {
    /// `SleepDisabled 1`: sleep is off entirely (`pmset disablesleep 1`).
    var sleepDisabled = false
    /// Minutes of idle time before the system sleeps; 0 means never.
    var sleepMinutes: Int?
    /// Minutes of idle time before the display sleeps; 0 means never.
    var displaySleepMinutes: Int?
    /// Remote terminal sessions keep the Mac awake.
    var ttysKeepAwake = false
    var powerNap = false
    /// The names after "sleep prevented by", as powerd sums them up.
    var sleepPreventedBy: [String] = []

    static func parse(_ output: String) -> PMPmsetSettings {
        var result = PMPmsetSettings()
        var seen = Set<String>()
        for line in output.split(whereSeparator: \.isNewline) {
            let fields = line.split(maxSplits: 2, omittingEmptySubsequences: true) { $0 == " " || $0 == "\t" }
            guard fields.count >= 2, let value = Int(fields[1]) else { continue }
            let key = String(fields[0])
            guard seen.insert(key).inserted else { continue }
            let rest = fields.count > 2 ? String(fields[2]) : ""
            switch key {
            case "SleepDisabled": result.sleepDisabled = value != 0
            case "sleep":
                result.sleepMinutes = value
                result.sleepPreventedBy = preventedBy(in: rest)
            case "displaysleep": result.displaySleepMinutes = value
            case "ttyskeepawake": result.ttysKeepAwake = value != 0
            case "powernap": result.powerNap = value != 0
            default: break
            }
        }
        return result
    }

    /// `(sleep prevented by powerd, Siri AI, Claude)` → the names.
    private static func preventedBy(in text: String) -> [String] {
        guard let range = text.range(of: "prevented by ") else { return [] }
        let list = text[range.upperBound...].prefix { $0 != ")" }
        return list.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}
