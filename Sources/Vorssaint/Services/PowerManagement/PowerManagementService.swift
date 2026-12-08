// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management: records when the Mac was awake, asleep or in DarkWake
/// and shows what keeps it from sleeping.
///
/// With the recording switch on, `PowerEventRecorder` writes the power
/// history into `PowerHistoryStore`; every database access runs on one serial
/// queue. The blocker list (`SleepBlockerMonitor`) needs no switch: it reads
/// only while the panel shows it. See docs/POWER-MANAGEMENT-PLAN.md.
final class PowerManagementService: ObservableObject {
    static let shared = PowerManagementService()

    /// Whether the feature is installed and its recording switch is on.
    @Published private(set) var isActive = false
    /// Why the history cannot be written or read, if it cannot.
    @Published private(set) var fault: String?

    private let queue = DispatchQueue(label: "PowerManagement.History", qos: .utility)
    /// Only touched on `queue`.
    private var store: PowerHistoryStore?
    private var recorder: PowerEventRecorder?

    private init() {}

    /// Called by the hub, by the settings switch and at launch. An
    /// uninstalled feature keeps nothing resident.
    func syncWithPreferences() {
        let active = AppFeature.powerManagement.isAvailable
            && UserDefaults.standard.bool(forKey: DefaultsKey.powerManagementEnabled)
        guard active != isActive else { return }
        if active { activate() } else { deactivate() }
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
        self.recorder = recorder
        recorder.start()
    }

    private func deactivate() {
        recorder?.stop()
        recorder = nil
        queue.sync { store = nil }
        isActive = false
        fault = nil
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
