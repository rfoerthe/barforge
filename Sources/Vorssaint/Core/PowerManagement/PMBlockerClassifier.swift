// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// How much a blocker matters, most serious first.
enum PMBlockerImpact: Int, Comparable, CaseIterable {
    /// Keeps the Mac from sleeping when idle.
    case preventsSleep
    /// Keeps only the display on.
    case keepsDisplayOn
    /// Short system work that ends on its own (downloads, user input …).
    case transient
    /// Expected behavior, e.g. powerd keeping the Mac awake while the
    /// display is on, or a USB hub holding power for its devices.
    case normal

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// What a kernel assertion is about, for its explanation.
enum PMDeviceKind: Equatable {
    case cpu, idleSleep, externalMedia, display, usb, thunderbolt, bluetooth,
         networkKeepAlive, networkWake, wake, other
}

/// A setting that keeps the Mac awake without any assertion.
enum PMSettingReason: Equatable {
    /// `pmset disablesleep 1`, e.g. Keep Awake's closed-lid mode.
    case sleepDisabled
    /// The idle sleep timer is 0.
    case neverSleeps
    /// `ttyskeepawake` with remote terminal sessions open.
    case remoteSessions(Int)
}

/// What the app behind an assertion is, as the service resolves it.
struct PMAppInfo: Equatable {
    let name: String
    let bundlePath: String?
    /// An app with a Dock icon (`activationPolicy == .regular`).
    let isRegularApp: Bool
}

/// One row of the blocker list: an app with all its assertions, a device or
/// a setting.
struct PMBlocker: Identifiable, Equatable {
    enum Source: Equatable {
        case process(pid: Int32)
        case device(PMDeviceKind)
        case setting(PMSettingReason)
    }

    let id: String
    let source: Source
    let impact: PMBlockerImpact
    /// App, process or device name; empty for a setting.
    let title: String
    /// The names the assertions carry, most serious first, without repeats.
    let details: [String]
    /// The daemon holding the assertion for the app, e.g. `coreaudiod`.
    let via: String?
    /// Since when the most serious assertion of the row has been held.
    let since: Date?
    /// Barforge itself (Keep Awake).
    let isOwn: Bool
    /// A regular app that can be asked to quit.
    let canQuit: Bool
}

/// The whole picture for the summary line.
struct PMBlockerSummary: Equatable {
    let preventingSleep: Int
    let keepingDisplayOn: Int
    var canSleep: Bool { preventingSleep == 0 }
}

/// Everything the classifier needs, read by the service.
struct PMBlockerInput {
    var assertions: [PMAssertion] = []
    var kernel: [PMKernelAssertion] = []
    /// Readable device names by registry entry ID.
    var deviceNames: [UInt64: String] = [:]
    var settings: PMPmsetSettings?
    /// Remote terminal sessions currently logged in.
    var remoteSessions = 0
    /// The apps and processes behind the assertions, by PID.
    var apps: [Int32: PMAppInfo] = [:]
    var ownPID: Int32 = 0
    /// Barforge's Keep Awake turned sleep off (`pmset disablesleep`).
    var ownSleepDisabled = false
}

enum PMBlockerClassifier {
    /// How an assertion type affects sleep.
    static func impact(ofType type: String) -> PMBlockerImpact {
        switch type {
        case "PreventUserIdleSystemSleep", "PreventSystemSleep", "NoIdleSleepAssertion",
             "ExternalMedia", "InternalPreventSleep":
            return .preventsSleep
        case "PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion", "InternalPreventDisplaySleep":
            return .keepsDisplayOn
        default:
            // UserIsActive, BackgroundTask, ApplePushServiceTask, SystemIsActive,
            // MaintenanceWake, NetworkClientActive, SoftwareUpdateTask and
            // whatever a later macOS adds.
            return .transient
        }
    }

    /// The name powerd gives its own assertion while the display is on.
    static let displayOnAssertionPrefix = "Powerd - Prevent sleep while display is on"

    static func impact(of assertion: PMAssertion) -> PMBlockerImpact {
        if assertion.processName == "powerd", assertion.name.hasPrefix(displayOnAssertionPrefix) {
            return .normal
        }
        return impact(ofType: assertion.type)
    }

    static func impact(of bits: PMKernelAssertion.Bits) -> PMBlockerImpact {
        if !bits.isDisjoint(with: [.cpu, .preventSystemIdleSleep, .externalMediaMounted]) { return .preventsSleep }
        if bits.contains(.preventDisplaySleep) { return .keepsDisplayOn }
        return .normal
    }

    static func kind(of bits: PMKernelAssertion.Bits) -> PMDeviceKind {
        let order: [(PMKernelAssertion.Bits, PMDeviceKind)] = [
            (.cpu, .cpu), (.preventSystemIdleSleep, .idleSleep), (.externalMediaMounted, .externalMedia),
            (.preventDisplaySleep, .display), (.usbExternalDevice, .usb), (.thunderbolt, .thunderbolt),
            (.bluetoothHIDPaired, .bluetooth), (.networkKeepAlive, .networkKeepAlive),
            (.magicPacketWake, .networkWake), (.forceWakeup, .wake), (.forceFullWakeup, .wake),
        ]
        return order.first { bits.contains($0.0) }?.1 ?? .other
    }

    /// The rows of the blocker list, most serious first and, within the same
    /// impact, the longest held first.
    static func blockers(_ input: PMBlockerInput) -> [PMBlocker] {
        var rows = processBlockers(input) + kernelBlockers(input) + settingBlockers(input)
        rows.sort { a, b in
            if a.impact != b.impact { return a.impact < b.impact }
            switch (a.since, b.since) {
            case let (x?, y?) where x != y: return x < y
            case (.some, nil): return true
            case (nil, .some): return false
            default: return a.title.localizedStandardCompare(b.title) == .orderedAscending
            }
        }
        return rows
    }

    static func summary(_ blockers: [PMBlocker]) -> PMBlockerSummary {
        PMBlockerSummary(preventingSleep: blockers.filter { $0.impact == .preventsSleep }.count,
                         keepingDisplayOn: blockers.filter { $0.impact == .keepsDisplayOn }.count)
    }

    private static func processBlockers(_ input: PMBlockerInput) -> [PMBlocker] {
        let groups = Dictionary(grouping: input.assertions, by: \.responsiblePID)
        return groups.map { pid, assertions in
            let ranked = assertions.sorted { impact(of: $0) < impact(of: $1) }
            let impact = impact(of: ranked[0])
            let top = ranked.filter { Self.impact(of: $0) == impact }
            let holders = Set(assertions.filter { $0.pid != pid }.map(\.processName)).sorted()
            let info = input.apps[pid]
            let ownName = assertions.first { $0.pid == pid }?.processName
            let title = info?.name ?? ownName.flatMap { $0.isEmpty ? nil : $0 } ?? "PID \(pid)"
            var seen = Set<String>()
            let details = ranked.map(\.name).filter { !$0.isEmpty && seen.insert($0).inserted }
            let isOwn = pid == input.ownPID
            let isSystemApp = info?.bundlePath.map { $0.hasPrefix("/System/") } ?? true
            return PMBlocker(id: "process-\(pid)", source: .process(pid: pid), impact: impact, title: title,
                             details: details, via: holders.isEmpty ? nil : holders.joined(separator: ", "),
                             since: top.compactMap(\.since).min(), isOwn: isOwn,
                             canQuit: info?.isRegularApp == true && !isOwn && !isSystemApp && impact != .normal)
        }
    }

    private static func kernelBlockers(_ input: PMBlockerInput) -> [PMBlocker] {
        input.kernel.map { assertion in
            let name = assertion.registryEntryID.flatMap { input.deviceNames[$0] } ?? assertion.owner
            return PMBlocker(id: "kernel-\(assertion.id)", source: .device(kind(of: assertion.bits)),
                             impact: impact(of: assertion.bits), title: name,
                             details: name == assertion.owner ? [] : [assertion.owner], via: nil,
                             since: nil, isOwn: false, canQuit: false)
        }
    }

    private static func settingBlockers(_ input: PMBlockerInput) -> [PMBlocker] {
        guard let settings = input.settings else { return [] }
        var reasons: [PMSettingReason] = []
        if settings.sleepDisabled { reasons.append(.sleepDisabled) }
        if settings.sleepMinutes == 0 { reasons.append(.neverSleeps) }
        if settings.ttysKeepAwake, input.remoteSessions > 0 { reasons.append(.remoteSessions(input.remoteSessions)) }
        return reasons.map { reason in
            let key: String
            switch reason {
            case .sleepDisabled: key = "sleepDisabled"
            case .neverSleeps: key = "neverSleeps"
            case .remoteSessions: key = "remoteSessions"
            }
            return PMBlocker(id: "setting-\(key)", source: .setting(reason), impact: .preventsSleep, title: "",
                             details: [], via: nil, since: nil,
                             isOwn: reason == .sleepDisabled && input.ownSleepDisabled, canQuit: false)
        }
    }
}

enum PMFormat {
    /// "<1 min", "12 min", "3 h 05 min", "9 d 15 h".
    static func duration(_ seconds: TimeInterval, _ s: PowerManagementPanelStrings) -> String {
        let total = max(0, Int(seconds))
        let minutes = total / 60
        if minutes < 1 { return s.lessThanMinute }
        if minutes < 60 { return "\(minutes) \(s.unitMinute)" }
        let hours = minutes / 60
        if hours < 24 {
            return "\(hours) \(s.unitHour) \(String(format: "%02d", minutes % 60)) \(s.unitMinute)"
        }
        return "\(hours / 24) \(s.unitDay) \(hours % 24) \(s.unitHour)"
    }
}
