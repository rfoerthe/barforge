// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// What a sleep or wake reason of the power log means. The log names the
/// hardware that woke the Mac and, after the last "/", what the system made
/// of it: "NUB.SPMI0Sw3IRQ nub-spmi0.0x02 rtc/Maintenance" is the clock
/// waking it for maintenance, "smc.sysState.Wake wifibt … ARPT/" the Wi-Fi
/// chip. Sleep reasons are IOKit's names, such as "Idle Sleep".
enum PMReason: String, CaseIterable, Equatable {
    // Wake
    case maintenance
    case backgroundTask
    case scheduled
    case network
    case notification
    case usb
    case powerSource
    case input
    case lidOpened
    case powerButton
    // Sleep
    case idle
    case lidClosed
    case backToSleep
    case requested
    case lowBattery
    case thermal

    /// The meaning of a reason, or nil when it is not known: then the raw
    /// text is all there is to show.
    static func classify(_ detail: String) -> PMReason? {
        let text = detail.trimmingCharacters(in: .whitespaces)
        if let sleep = sleepReason(text) { return sleep }
        let slash = text.lastIndex(of: "/")
        let hardware = slash.map { String(text[..<$0]) } ?? text
        let software = slash.map { String(text[text.index(after: $0)...]) } ?? text
        // A lid, a button or a cable is what happened, whatever the system
        // made of it; the system's reason is more telling than the chip.
        return physical(hardware) ?? systemReason(software.trimmingCharacters(in: .whitespaces)) ?? device(hardware)
    }

    /// "Software Sleep pid=180" → requested. IOKit's kIOPMSleepReason… names.
    private static func sleepReason(_ text: String) -> PMReason? {
        if text.hasPrefix("Idle Sleep") { return .idle }
        if text.hasPrefix("Clamshell Sleep") { return .lidClosed }
        if text.hasPrefix("Maintenance Sleep") || text.hasSuffix("Back to Sleep") { return .backToSleep }
        if text.hasPrefix("Software Sleep") { return .requested }
        if text.hasPrefix("Power Button Sleep") { return .powerButton }
        if text.hasPrefix("Low Power Sleep") { return .lowBattery }
        if text.contains("Thermal Emergency Sleep") { return .thermal }
        return nil
    }

    /// Case matters: "LID" is also in "E_TKO_SEQ_NUM_INVALID".
    private static func physical(_ hardware: String) -> PMReason? {
        if ["LidOpen", "LID0"].contains(where: hardware.contains) { return .lidOpened }
        if ["PowerButton", "PWRB", "pwrbtn"].contains(where: hardware.contains) { return .powerButton }
        if ["_plug", "ACAttach"].contains(where: hardware.contains) { return .powerSource }
        if ["keyboard", "Keyboard", "trackpad", "Trackpad", "HID"].contains(where: hardware.contains) { return .input }
        return nil
    }

    private static func systemReason(_ software: String) -> PMReason? {
        switch software {
        case "Maintenance": return .maintenance
        case "SleepService": return .backgroundTask
        case "Notification": return .notification
        default:
            return software.hasPrefix("HID Activity") || software.hasPrefix("UserActivity") ? .input : nil
        }
    }

    private static func device(_ hardware: String) -> PMReason? {
        if ["wifibt", "ARPT", "WLAN", "ENET"].contains(where: hardware.contains) { return .network }
        if ["USB", "XHC"].contains(where: hardware.contains) { return .usb }
        if ["rtc", "RTC"].contains(where: hardware.contains) { return .scheduled }
        return nil
    }
}

/// A reason as the totals count it: by its meaning, or by the start of its
/// raw text when the meaning is not known.
enum PMReasonGroup: Hashable, Comparable {
    case known(PMReason)
    case other(String)

    init(_ detail: String) {
        self = PMReason.classify(detail).map(PMReasonGroup.known) ?? .other(PMHistory.reasonGroup(detail))
    }

    /// Known reasons in their order, then the others by name.
    static func < (lhs: PMReasonGroup, rhs: PMReasonGroup) -> Bool {
        switch (lhs, rhs) {
        case let (.known(a), .known(b)):
            return PMReason.allCases.firstIndex(of: a)! < PMReason.allCases.firstIndex(of: b)!
        case (.known, .other): return true
        case (.other, .known): return false
        case let (.other(a), .other(b)): return a < b
        }
    }
}
