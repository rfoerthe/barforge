// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit
import Combine
import Darwin
import IOKit
import IOKit.pwr_mgt

/// What keeps the Mac from sleeping right now: the power assertions of
/// processes, the kernel assertions of drivers, and the `pmset` settings
/// that keep it awake.
///
/// It reads only while someone is looking: a view registers with
/// `beginObserving()`, and the reads run every 2 s while the menu panel is
/// open (`pmset -g` every 30 s). macOS posts no notification when an
/// assertion changes (docs/POWER-MANAGEMENT-PLAN.md §3.3), so it polls; one
/// round costs well under a millisecond plus, rarely, one `pmset` run.
final class SleepBlockerMonitor: ObservableObject {
    static let shared = SleepBlockerMonitor()

    @Published private(set) var blockers: [PMBlocker] = []
    @Published private(set) var summary = PMBlockerSummary(preventingSleep: 0, keepingDisplayOn: 0)
    /// False until the first round has been read.
    @Published private(set) var hasReading = false
    /// App icons by PID, for the rows of processes that are apps.
    private(set) var icons: [Int32: NSImage] = [:]

    private static let interval: TimeInterval = 2
    private static let settingsInterval: TimeInterval = 30

    private var observers = 0
    private var panelVisible = false
    private var timer: Timer?
    private var reading = false
    private var settings: PMPmsetSettings?
    private var settingsReadAt: Date?
    private var deviceNames: [UInt64: String] = [:]
    private var visibility: AnyCancellable?
    private let queue = DispatchQueue(label: "PowerManagement.SleepBlockers", qos: .utility)

    private init() {
        visibility = MenuPanelFocus.shared.$popoverIsVisible
            .removeDuplicates()
            .sink { [weak self] visible in
                self?.panelVisible = visible
                self?.updatePolling()
            }
    }

    /// A view showing the blockers appeared.
    func beginObserving() {
        observers += 1
        updatePolling()
    }

    /// That view went away.
    func endObserving() {
        observers = max(0, observers - 1)
        updatePolling()
    }

    private func updatePolling() {
        let run = observers > 0 && panelVisible && AppFeature.powerManagement.isAvailable
        if run, timer == nil {
            let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in self?.refresh() }
            timer.tolerance = 0.5
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
            refresh()
        } else if !run, let timer {
            timer.invalidate()
            self.timer = nil
            // Re-read `pmset -g` on the next open: a minute-old setting is
            // worse than one extra run.
            settingsReadAt = nil
        }
    }

    /// Reads one round off the main thread and publishes it.
    func refresh() {
        guard !reading else { return }
        reading = true
        let now = Date()
        let needsSettings = settingsReadAt.map { now.timeIntervalSince($0) >= Self.settingsInterval } ?? true
        let knownNames = deviceNames
        queue.async { [weak self] in
            let assertions = Self.readAssertions()
            let kernel = Self.readKernelAssertions()
            var names = knownNames
            for id in kernel.compactMap(\.registryEntryID) where names[id] == nil {
                names[id] = Self.deviceName(registryEntryID: id) ?? ""
            }
            let settings = needsSettings ? Self.readSettings() : nil
            let sessions = Self.remoteSessionCount()
            DispatchQueue.main.async {
                self?.publish(assertions: assertions, kernel: kernel, names: names, settings: settings,
                              sessions: sessions, readAt: now)
            }
        }
    }

    private func publish(assertions: [PMAssertion], kernel: [PMKernelAssertion], names: [UInt64: String],
                         settings: PMPmsetSettings?, sessions: Int, readAt: Date) {
        reading = false
        deviceNames = names
        if let settings {
            self.settings = settings
            settingsReadAt = readAt
        }
        var apps: [Int32: PMAppInfo] = [:]
        var icons: [Int32: NSImage] = [:]
        for pid in Set(assertions.map(\.responsiblePID)) {
            let holder = assertions.first { $0.pid == pid }?.processName ?? ""
            if let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated {
                apps[pid] = PMAppInfo(name: ResponsibleProcess.displayName(pid: pid, fallback: holder),
                                      bundlePath: app.bundleURL?.path,
                                      isRegularApp: app.activationPolicy == .regular)
                if let icon = app.icon { icons[pid] = icon }
            } else {
                apps[pid] = PMAppInfo(name: ResponsibleProcess.displayName(pid: pid, fallback: holder.isEmpty ? "PID \(pid)" : holder),
                                      bundlePath: nil, isRegularApp: false)
            }
        }
        let input = PMBlockerInput(
            assertions: assertions, kernel: kernel, deviceNames: names.filter { !$0.value.isEmpty },
            settings: self.settings, remoteSessions: sessions, apps: apps, ownPID: getpid(),
            ownSleepDisabled: UserDefaults.standard.bool(forKey: DefaultsKey.sleepDisabledFlag))
        let rows = PMBlockerClassifier.blockers(input)
        self.icons = icons
        if rows != blockers { blockers = rows }
        let summary = PMBlockerClassifier.summary(rows)
        if summary != self.summary { self.summary = summary }
        if !hasReading { hasReading = true }
    }

    // MARK: Reading

    private static func readAssertions() -> [PMAssertion] {
        var snapshot: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&snapshot) == kIOReturnSuccess,
              let byProcess = snapshot?.takeRetainedValue() as? [AnyHashable: Any]
        else { return [] }
        return PMAssertion.list(from: byProcess)
    }

    private static func readKernelAssertions() -> [PMKernelAssertion] {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != IO_OBJECT_NULL else { return [] }
        defer { IOObjectRelease(root) }
        guard let list = IORegistryEntryCreateCFProperty(root, "DriverPMAssertionsDetailed" as CFString,
                                                         kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? [[String: Any]]
        else { return [] }
        return list.compactMap(PMKernelAssertion.init(dictionary:))
    }

    /// A readable name for a device: its product name, as USB devices carry
    /// one ("USB3 HUB"). Other entries only have driver class names
    /// ("AppleThunderboltHALType7"), which say less than the assertion's own
    /// owner ("acio0"), so they get none.
    private static func deviceName(registryEntryID: UInt64) -> String? {
        guard let matching = IORegistryEntryIDMatching(registryEntryID) else { return nil }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }
        for key in ["USB Product Name", "kUSBProductString", "Product Name"] {
            if let name = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? String, !name.isEmpty {
                return name
            }
        }
        return nil
    }

    private static func readSettings() -> PMPmsetSettings? {
        let result = BoundedProcessRunner.run("/usr/bin/pmset", ["-g"], timeout: 3, maxOutputBytes: 64 * 1024)
        guard !result.timedOut, result.status == 0 else { return nil }
        return PMPmsetSettings.parse(String(decoding: result.output, as: UTF8.self))
    }

    /// Logged-in sessions that came from another host (SSH), which
    /// `ttyskeepawake` keeps the Mac awake for.
    private static func remoteSessionCount() -> Int {
        setutxent()
        defer { endutxent() }
        var count = 0
        while let entry = getutxent() {
            guard Int32(entry.pointee.ut_type) == USER_PROCESS else { continue }
            let host = withUnsafeBytes(of: entry.pointee.ut_host) { bytes in
                String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
            }
            if !host.isEmpty { count += 1 }
        }
        return count
    }
}

/// The one action on a blocker: asking a regular app to quit, the way its
/// own Quit command would. Unsaved documents stay the app's business.
enum SleepBlockerActions {
    /// `false` when the app is gone, is Barforge, is not a regular app,
    /// belongs to the system, or refused at once.
    @discardableResult
    static func quit(pid: Int32) -> Bool {
        guard pid != getpid(),
              let app = NSRunningApplication(processIdentifier: pid),
              !app.isTerminated, app.activationPolicy == .regular,
              app.bundleURL.map({ !$0.path.hasPrefix("/System/") }) ?? false
        else { return false }
        return app.terminate()
    }
}
