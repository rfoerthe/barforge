// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit
import CoreGraphics
import Darwin
import IOKit.ps
import IOKit.pwr_mgt

/// Barforge's own observers of the power state (docs/POWER-MANAGEMENT-PLAN.md
/// §4.2): sleep and wake, display sleep, lock and session switches, shutdown,
/// the power source, and a heartbeat that tells a crash from a quiet Mac.
///
/// It lives on the main thread and hands every row to `write`, which runs it
/// on the history's own queue. Only changes are written; nothing is polled
/// apart from the heartbeat every five minutes.
final class PowerEventRecorder {
    typealias Write = (@escaping (PowerHistoryStore) throws -> Void) -> Void
    typealias WriteNow = ((PowerHistoryStore) throws -> Void) -> Void

    private static let screenLockNotification = Notification.Name("com.apple.screenIsLocked")
    private static let screenUnlockNotification = Notification.Name("com.apple.screenIsUnlocked")
    private static let pruneInterval: TimeInterval = 86_400

    private let write: Write
    private let writeNow: WriteNow

    /// What the history says now.
    private var recorded = PMSnapshot.afterStart
    private var displayOn = true
    private var screenLocked = false
    private var sessionAway = false
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private var timer: Timer?
    private var powerSource: CFRunLoopSource?
    private var lastPrune = Date.distantPast
    private(set) var isRunning = false
    /// After a full wake, and with every heartbeat (main thread).
    var onWake: (() -> Void)?
    var onHeartbeat: (() -> Void)?

    /// `write` runs a body on the history's queue later; `writeNow` runs it
    /// there and waits (for the last row before the app ends).
    init(write: @escaping Write, writeNow: @escaping WriteNow) {
        self.write = write
        self.writeNow = writeNow
    }

    deinit { stop() }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        let now = Date()
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        screenLocked = KeepAwakeAutomationSupport.isScreenLocked(sessionDictionary: session)
        sessionAway = !SessionActivitySupport.isOnConsole(session)
        displayOn = CGDisplayIsAsleep(CGMainDisplayID()) == 0
        recorded = .afterStart
        let changes = PMRecording.update(&recorded, with: observed(), at: now)
        let boot = Self.bootTime()
        lastPrune = now
        write { store in
            // `willPowerOff` also comes for a logout: a shutdown since the
            // current boot was none.
            if let boot { try store.deleteEvents(kind: .shutdown, after: boot) }
            let opening = PMRecording.startEvents(last: try store.lastEvent(), bootTime: boot, now: now)
            try store.append(opening + changes)
            try store.prune(before: PMTimeline.retentionCutoff(now: now))
        }
        startObservers()
        startTimer()
        startPowerSource()
    }

    /// Writes `appStop` and waits for it, so it is on disk before the app ends.
    func stop() {
        guard isRunning else { return }
        isRunning = false
        for observer in observers { observer.center.removeObserver(observer.token) }
        observers.removeAll()
        timer?.invalidate()
        timer = nil
        if let powerSource {
            CFRunLoopSourceInvalidate(powerSource)
            self.powerSource = nil
        }
        let now = Date()
        writeNow { try $0.append(PMEvent(at: now, kind: .appStop)) }
    }

    // MARK: Observing

    private func startObservers() {
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Self.screenLockNotification) { $0.screenLocked = true; $0.recordChanges() }
        observe(distributed, Self.screenUnlockNotification) { $0.screenLocked = false; $0.recordChanges() }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.willSleepNotification) { $0.record(.sleep) }
        observe(workspace, NSWorkspace.didWakeNotification) { recorder in
            recorder.record(.wake)
            // The power source may have changed while asleep.
            recorder.recordChanges()
            recorder.onWake?()
        }
        observe(workspace, NSWorkspace.screensDidSleepNotification) { $0.displayOn = false; $0.recordChanges() }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.displayOn = true; $0.recordChanges() }
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.sessionAway = true; $0.recordChanges() }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.sessionAway = false; $0.recordChanges() }
        observe(workspace, NSWorkspace.willPowerOffNotification) { $0.record(.shutdown) }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name,
                         _ action: @escaping (PowerEventRecorder) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.isRunning else { return }
            action(self)
        }
        observers.append((center, token))
    }

    private func startTimer() {
        let timer = Timer(timeInterval: PMTimeline.heartbeatInterval, repeats: true) { [weak self] _ in
            self?.heartbeat()
        }
        timer.tolerance = 30
        // Common modes: the heartbeat also runs while a menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// `IOPSNotificationCreateRunLoopSource` fires on every change of a power
    /// source, the estimated time included; `recordChanges` keeps only the
    /// ones worth a row.
    private func startPowerSource() {
        let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        powerSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let recorder = Unmanaged<PowerEventRecorder>.fromOpaque(context).takeUnretainedValue()
            guard recorder.isRunning else { return }
            recorder.recordChanges()
        }, context)?.takeRetainedValue()
        if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .defaultMode) }
    }

    // MARK: Writing

    private func record(_ kind: PMEventKind) {
        let event = PMEvent(at: Date(), kind: kind)
        write { try $0.append(event) }
    }

    private func recordChanges() {
        let events = PMRecording.update(&recorded, with: observed(), at: Date())
        guard !events.isEmpty else { return }
        write { try $0.append(events) }
    }

    private func heartbeat() {
        let now = Date()
        let prune = now.timeIntervalSince(lastPrune) >= Self.pruneInterval
        if prune { lastPrune = now }
        write { store in
            try store.heartbeat(at: now)
            if prune { try store.prune(before: PMTimeline.retentionCutoff(now: now)) }
        }
        onHeartbeat?()
    }

    // MARK: Reading

    private func observed() -> PMSnapshot {
        PMSnapshot(displayOn: displayOn, screenLocked: screenLocked, sessionAway: sessionAway,
                   power: Self.readPower())
    }

    /// The source in use and, on a Mac with a battery, its charge.
    private static func readPower() -> PMPowerReading? {
        guard let type = IOPSGetProvidingPowerSourceType(nil)?.takeUnretainedValue() as String? else { return nil }
        let source: PMPowerSourceKind
        switch type {
        case kIOPMACPowerKey: source = .ac
        case kIOPMBatteryPowerKey: source = .battery
        case kIOPMUPSPowerKey: source = .ups
        default: return nil
        }
        return PMPowerReading(source: source, charge: SystemInfo.batterySnapshot()?.percent)
    }

    /// When the Mac started up (`kern.boottime`).
    static func bootTime() -> Date? {
        var boot = timeval()
        var size = MemoryLayout<timeval>.stride
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0, boot.tv_sec > 0 else { return nil }
        return Date(timeIntervalSince1970: Double(boot.tv_sec) + Double(boot.tv_usec) / 1_000_000)
    }
}
