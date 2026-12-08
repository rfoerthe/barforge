// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management: records when the Mac was awake, asleep or in DarkWake
/// and shows what keeps it from sleeping.
///
/// With the recording switch on, `PowerEventRecorder` writes the power
/// history into `PowerHistoryStore`, and `PowerLogImporter` adds what the
/// system log knows (DarkWake, wake reasons, who held which assertion, the
/// week before). Every database access runs on one serial queue. The blocker list (`SleepBlockerMonitor`) needs no switch: it reads
/// only while the panel shows it. See docs/POWER-MANAGEMENT-PLAN.md.
/// One stretch of the history, as the strip and the window read it.
struct PMHistorySlice {
    var lanes: PMTimeline.Lanes
    var spans: [PMAssertionSpan]
    var events: [PMEvent]
}

final class PowerManagementService: ObservableObject {
    static let shared = PowerManagementService()

    /// Whether the feature is installed and its recording switch is on.
    @Published private(set) var isActive = false
    /// Why the history cannot be written or read, if it cannot.
    @Published private(set) var fault: String?
    /// The last read of the system log understood none of it.
    @Published private(set) var logFormatUnknown = false
    /// Goes up when an import changed the history, so views reload.
    @Published private(set) var revision = 0

    private let queue = DispatchQueue(label: "PowerManagement.History", qos: .utility)
    /// Only touched on `queue`.
    private var store: PowerHistoryStore?
    private var recorder: PowerEventRecorder?
    /// The `pmset -g log` run itself, kept off `queue` so the recorder's rows
    /// do not wait a second for it.
    private let logQueue = DispatchQueue(label: "PowerManagement.LogImport", qos: .utility)
    private var lastLogImport: Date?
    private var importingLog = false
    private var scheduledImport: DispatchWorkItem?

    private init() {}

    /// Called by the hub, by the settings switch and at launch. An
    /// uninstalled feature keeps nothing resident.
    func syncWithPreferences() {
        if !AppFeature.powerManagement.isAvailable { PowerHistoryWindowController.shared.close() }
        let active = AppFeature.powerManagement.isAvailable
            && UserDefaults.standard.bool(forKey: DefaultsKey.powerManagementEnabled)
        guard active != isActive else { return }
        if active { activate() } else { deactivate() }
    }

    /// "Show History…" in the panel and in Settings, and a click on the
    /// panel strip (`date`): opens the Power History window or brings it to
    /// the front. It also works while recording is off.
    func showHistory(at date: Date? = nil) {
        PowerHistoryWindowController.shared.show(at: date)
    }

    /// Notes a regular quit before the app ends: `appStop` is on disk when
    /// this returns.
    func shutdown() {
        recorder?.stop()
        recorder = nil
    }

    /// The chart lanes for `[from, to)`, read off the main thread. Works with
    /// the recording switch off as long as there is a history.
    func lanes(from: Date, to: Date, completion: @escaping (Result<PMTimeline.Lanes, Error>) -> Void) {
        queue.async { [weak self] in
            let result = Result { () -> PMTimeline.Lanes in
                let store = try self?.openStore(createIfMissing: false)
                let events = try store?.events(from: from, to: to) ?? []
                return PMTimeline.lanes(events, from: from, to: to, now: Date())
            }
            DispatchQueue.main.async { completion(result) }
        }
    }

    /// The lanes, the assertion spans and the events of `[from, to)`, as the
    /// panel strip and the window draw them. Read off the main thread.
    func history(from: Date, to: Date, completion: @escaping (Result<PMHistorySlice, Error>) -> Void) {
        queue.async { [weak self] in
            let result = Result { () -> PMHistorySlice in
                guard let store = try self?.openStore(createIfMissing: false) else {
                    return PMHistorySlice(lanes: PMTimeline.Lanes(states: [], power: []), spans: [], events: [])
                }
                let events = try store.events(from: from, to: to)
                return PMHistorySlice(lanes: PMTimeline.lanes(events, from: from, to: to, now: Date()),
                                      spans: try store.spans(from: from, to: to), events: events)
            }
            DispatchQueue.main.async { completion(result) }
        }
    }

    /// Deletes the whole history (Settings, "Clear History"). The recording,
    /// if on, starts afresh, and the log import fills the last week in again.
    func clearHistory(completion: @escaping () -> Void = {}) {
        queue.async { [weak self] in
            if let store = try? self?.openStore(createIfMissing: false) {
                self?.perform { _ in try store.clear() }
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.lastLogImport = nil
                if let recorder = self.recorder {
                    // A fresh start writes what the Mac is doing right now,
                    // and the log fills in the last week again.
                    recorder.stop()
                    recorder.start()
                    self.importLogIfDue(force: true)
                }
                self.revision += 1
                completion()
            }
        }
    }

    // MARK: Recording

    private func activate() {
        isActive = true
        queue.async { [weak self] in
            guard let self else { return }
            do {
                _ = try openStore(createIfMissing: true)
                publish(fault: nil)
            } catch {
                publish(fault: error)
            }
        }
        let recorder = PowerEventRecorder(
            write: { [weak self] body in
                self?.queue.async { self?.perform(body) }
            },
            writeNow: { [weak self] body in
                self?.queue.sync { self?.perform(body) }
            })
        recorder.onWake = { [weak self] in self?.scheduleLogImport(after: PowerLogImporter.wakeDelay) }
        recorder.onHeartbeat = { [weak self] in self?.importLogIfDue() }
        self.recorder = recorder
        recorder.start()
        scheduleLogImport(after: PowerLogImporter.launchDelay)
    }

    private func deactivate() {
        scheduledImport?.cancel()
        scheduledImport = nil
        lastLogImport = nil
        logFormatUnknown = false
        recorder?.stop()
        recorder = nil
        queue.sync { store = nil }
        isActive = false
        fault = nil
    }

    // MARK: Log import

    private func scheduleLogImport(after delay: TimeInterval) {
        scheduledImport?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.importLogIfDue(force: true) }
        scheduledImport = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Reads the system log when it is due (`force`: now), unless a read is
    /// running or the battery is nearly empty.
    func importLogIfDue(force: Bool = false) {
        guard isActive, !importingLog else { return }
        if !force, let last = lastLogImport, Date().timeIntervalSince(last) < PowerLogImporter.interval { return }
        if PowerLogImporter.batteryTooLow(SystemInfo.batterySnapshot()) { return }
        importingLog = true
        let boot = PowerEventRecorder.bootTime()
        logQueue.async { [weak self] in
            let now = Date()
            let parse = PowerLogImporter.read(now: now, bootTime: boot)
            self?.queue.async {
                var recognized: Bool?
                if let parse {
                    self?.perform { store in recognized = try store.importLog(parse).formatRecognized }
                }
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.importingLog = false
                    guard self.isActive else { return }
                    self.lastLogImport = now
                    if recognized == true { self.revision += 1 }
                    if let recognized, self.logFormatUnknown == recognized { self.logFormatUnknown = !recognized }
                }
            }
        }
    }

    /// The open store, opening it if needed. Without `createIfMissing` a
    /// history that was never recorded stays absent (`nil`). On `queue` only.
    private func openStore(createIfMissing: Bool) throws -> PowerHistoryStore? {
        if let store { return store }
        guard let directory = PowerHistoryStore.defaultDirectory else {
            throw PowerHistoryStoreError.directory("Application Support")
        }
        if !createIfMissing,
           !FileManager.default.fileExists(atPath: directory.appendingPathComponent(PowerHistoryStore.fileName).path) {
            return nil
        }
        let store = try PowerHistoryStore(directory: directory)
        self.store = store
        return store
    }

    /// Runs a write on `queue`; a failure becomes the published fault.
    private func perform(_ body: (PowerHistoryStore) throws -> Void) {
        guard let store else { return }
        do {
            try body(store)
        } catch {
            publish(fault: error)
        }
    }

    private func publish(fault error: Error?) {
        let text = error.map { String(describing: $0) }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.fault != text else { return }
            self.fault = text
        }
    }
}
