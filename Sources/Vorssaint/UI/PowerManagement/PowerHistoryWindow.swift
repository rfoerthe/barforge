// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit
import Combine
import SwiftUI

/// The Power History window: an `NSWindow` around SwiftUI content, after the
/// pattern of the Time Tracking records. Barforge shows in the Dock while it
/// is open. The controls sit in the window's own header, as the content is
/// one view with day, week, totals and inspector.
final class PowerHistoryWindowController: NSObject, NSWindowDelegate {
    static let shared = PowerHistoryWindowController()

    private var window: NSWindow?
    private var model: PowerHistoryModel?
    private var cancellables: Set<AnyCancellable> = []
    private var timer: Timer?

    /// The history is read again this often while the window is open, so
    /// today keeps growing.
    private static let reloadInterval: TimeInterval = 60

    private var strings: PowerHistoryStrings { FeatureStrings.powerHistory(L10n.shared.language) }

    var isVisible: Bool { window?.isVisible == true }

    /// Opens the window; with `date`, at that moment with its interval selected.
    func show(at date: Date? = nil) {
        guard AppFeature.powerManagement.isAvailable else { return }
        let window = self.window ?? makeWindow()
        self.window = window
        if !window.isVisible {
            model?.load()
            WindowActivationPolicy.retain()
            startUpdates()
            if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(window.frame) }) { window.center() }
        }
        if let date { model?.show(date) }
        window.title = strings.windowTitle
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// Closes the window and lets go of it (feature uninstalled).
    func close() {
        guard let window else { return }
        if window.isVisible { window.close() }
        self.window = nil
        model = nil
    }

    private func makeWindow() -> NSWindow {
        let model = PowerHistoryModel()
        self.model = model
        let host = NSHostingController(rootView: PowerHistoryView(model: model))
        host.sizingOptions = []
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.setContentSize(NSSize(width: 1040, height: 640))
        window.contentMinSize = NSSize(width: 860, height: 520)
        window.center()
        window.setFrameAutosaveName("BarforgePowerHistory")
        window.delegate = self
        return window
    }

    private func startUpdates() {
        guard let model else { return }
        cancellables.removeAll()
        PowerManagementService.shared.$revision.dropFirst()
            .sink { [weak model] _ in model?.load() }
            .store(in: &cancellables)
        L10n.shared.objectWillChange
            .sink { [weak self] _ in DispatchQueue.main.async { self?.window?.title = self?.strings.windowTitle ?? "" } }
            .store(in: &cancellables)
        timer?.invalidate()
        let timer = Timer(timeInterval: Self.reloadInterval, repeats: true) { [weak model] _ in model?.load() }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
        cancellables.removeAll()
        WindowActivationPolicy.release()
        window = nil
        model = nil
    }
}
