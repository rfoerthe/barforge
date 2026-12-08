// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// One power assertion a process holds, as `IOPMCopyAssertionsByProcess`
/// reports it. Only the keys Power Management uses are read; a missing key is
/// left empty rather than rejecting the assertion.
struct PMAssertion: Equatable {
    /// The process that holds the assertion.
    let pid: Int32
    /// Its name as power management knows it (`Process Name`).
    let processName: String
    /// The effective type (`AssertionTrueType`): `NoIdleSleepAssertion`
    /// becomes `PreventUserIdleSystemSleep`, for example. Classify by this.
    let type: String
    /// The type as the process asked for it (`AssertType`).
    let declaredType: String
    /// The name the process gave it (`AssertName`).
    let name: String
    /// The app a daemon holds the assertion for (`AssertionOnBehalfOfPID`),
    /// e.g. the app playing audio when `coreaudiod` holds it.
    let onBehalfOfPID: Int32?
    /// What it keeps busy (`ResourcesUsed`), e.g. `audio-out`.
    let resources: [String]
    /// When it was created (`AssertStartWhen`).
    let since: Date?
    /// Seconds until it is released on its own, if it has a timeout.
    let timeoutLeft: TimeInterval?

    init(pid: Int32, processName: String, type: String, declaredType: String? = nil, name: String = "",
         onBehalfOfPID: Int32? = nil, resources: [String] = [], since: Date? = nil,
         timeoutLeft: TimeInterval? = nil) {
        self.pid = pid
        self.processName = processName
        self.type = type
        self.declaredType = declaredType ?? type
        self.name = name
        self.onBehalfOfPID = onBehalfOfPID
        self.resources = resources
        self.since = since
        self.timeoutLeft = timeoutLeft
    }

    /// Reads one entry. `nil` for a released assertion (level 0) or one
    /// without a type or a process.
    init?(dictionary d: [String: Any], pid listedPID: Int32?) {
        if let level = Self.int(d["AssertLevel"]), level == 0 { return nil }
        guard let declared = d["AssertType"] as? String ?? d["AssertionTrueType"] as? String,
              let pid = Self.int(d["AssertPID"]).map(Int32.init) ?? listedPID
        else { return nil }
        let behalf = Self.int(d["AssertionOnBehalfOfPID"]).map(Int32.init)
        self.init(pid: pid,
                  processName: d["Process Name"] as? String ?? "",
                  type: d["AssertionTrueType"] as? String ?? declared,
                  declaredType: declared,
                  name: d["AssertName"] as? String ?? "",
                  onBehalfOfPID: behalf.flatMap { $0 > 0 && $0 != pid ? $0 : nil },
                  resources: d["ResourcesUsed"] as? [String] ?? [],
                  since: d["AssertStartWhen"] as? Date,
                  timeoutLeft: Self.double(d["AssertTimeoutTimeLeft"]))
    }

    /// Every active assertion in the dictionary `IOPMCopyAssertionsByProcess`
    /// returns: PID → list of assertion dictionaries.
    static func list(from byProcess: [AnyHashable: Any]) -> [PMAssertion] {
        byProcess.flatMap { key, value -> [PMAssertion] in
            guard let entries = value as? [[String: Any]] else { return [] }
            let pid = int(key.base).map(Int32.init)
            return entries.compactMap { PMAssertion(dictionary: $0, pid: pid) }
        }
    }

    /// The app this assertion is really for.
    var responsiblePID: Int32 { onBehalfOfPID ?? pid }

    static func int(_ value: Any?) -> Int? {
        switch value {
        case let n as NSNumber: return n.intValue
        case let n as Int: return n
        case let n as Int32: return Int(n)
        case let n as Int64: return Int(n)
        default: return nil
        }
    }

    private static func double(_ value: Any?) -> Double? {
        switch value {
        case let n as NSNumber: return n.doubleValue
        case let n as Double: return n
        case let n as Int: return Double(n)
        default: return nil
        }
    }
}

/// One assertion a kernel driver holds, from the `DriverPMAssertionsDetailed`
/// property of `IOPMrootDomain` (what `pmset -g assertions` lists as "Kernel
/// Assertions").
struct PMKernelAssertion: Equatable {
    /// The `kIOPMDriverAssertion…Bit` values from `IOPM.h`. 0x20 is missing
    /// from the public header; `pmset` calls it `THNDR`.
    struct Bits: OptionSet, Equatable {
        let rawValue: UInt32
        static let cpu = Bits(rawValue: 0x01)
        static let preventSystemIdleSleep = Bits(rawValue: 0x02)
        static let usbExternalDevice = Bits(rawValue: 0x04)
        static let bluetoothHIDPaired = Bits(rawValue: 0x08)
        static let externalMediaMounted = Bits(rawValue: 0x10)
        static let thunderbolt = Bits(rawValue: 0x20)
        static let preventDisplaySleep = Bits(rawValue: 0x40)
        static let magicPacketWake = Bits(rawValue: 0x100)
        static let networkKeepAlive = Bits(rawValue: 0x200)
        static let forceWakeup = Bits(rawValue: 0x400)
        static let forceFullWakeup = Bits(rawValue: 0x800)
    }

    let id: Int
    /// The driver or device, e.g. `com.apple.usb.externaldevice.00100000`.
    let owner: String
    let bits: Bits
    /// The registry entry of the device, to look up a readable name.
    let registryEntryID: UInt64?

    init(id: Int, owner: String, bits: Bits, registryEntryID: UInt64? = nil) {
        self.id = id
        self.owner = owner
        self.bits = bits
        self.registryEntryID = registryEntryID
    }

    /// Reads one entry. `nil` while it is not asserted (level 0).
    init?(dictionary d: [String: Any]) {
        guard let level = PMAssertion.int(d["Level"]), level > 0,
              let id = PMAssertion.int(d["ID"]),
              let bits = PMAssertion.int(d["Assertions"]), bits > 0
        else { return nil }
        let entry = (d["RegistryEntryID"] as? NSNumber)?.uint64Value
        self.init(id: id, owner: d["Owner"] as? String ?? "", bits: Bits(rawValue: UInt32(truncatingIfNeeded: bits)),
                  registryEntryID: entry.flatMap { $0 > 0 ? $0 : nil })
    }
}
