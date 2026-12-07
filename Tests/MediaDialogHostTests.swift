// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

/// The dialog host is extracted from production. Panels and the application
/// are doubles: no dialog opens and nothing activates.
enum MediaDialogHostContract {
    enum AppFeature {
        struct Feature { var isAvailable = true }
        static var mediaTools = Feature()
    }
    final class DialogState {
        var pendingDrop: UUID?
        var running = false
        var tool = MediaTool.imageCompressor
        var inputs: [URL] = []
    }
    final class NSSavePanel {
        var modalRuns = 0
        var response = NSApplication.ModalResponse.OK
        func runModal() -> NSApplication.ModalResponse {
            modalRuns += 1
            return response
        }
    }
    final class Application {
        var activations = 0
        func activate(ignoringOtherApps: Bool) { activations += 1 }
    }
    static var NSApp = Application()
    enum DispatchQueue {
        static var main = Queue()
        final class Queue {
            var jobs: [() -> Void] = []
            func async(execute action: @escaping () -> Void) { jobs.append(action) }
            func drain() { while !jobs.isEmpty { jobs.removeFirst()() } }
        }
    }
    final class QuickLauncherService {
        static var shared = QuickLauncherService()
        var refocuses = 0
        func refocusAfterModal() { refocuses += 1 }
    }

    static func reset() {
        AppFeature.mediaTools.isAvailable = true
        NSApp = Application()
        DispatchQueue.main = DispatchQueue.Queue()
        QuickLauncherService.shared = QuickLauncherService()
        Dialogs.panelModalActive = false
    }
}

enum MediaDialogHostTests {
    private typealias Context = MediaDialogHostContract

    static func run(expect: (Bool, String) -> Void) {
        Context.reset()
        let panel = Context.NSSavePanel()
        var responses: [NSApplication.ModalResponse] = []
        Context.Dialogs.runPanelModal(panel) { responses.append($0) }
        expect(panel.modalRuns == 0 && Context.NSApp.activations == 1 && Context.Dialogs.panelModalActive,
               "a dialog activates the app first and runs modal on the next turn")
        let second = Context.NSSavePanel()
        Context.Dialogs.runPanelModal(second) { _ in }
        expect(second.modalRuns == 0 && Context.NSApp.activations == 1,
               "a second request while the dialog is pending is ignored")
        Context.DispatchQueue.main.drain()
        expect(panel.modalRuns == 1 && responses == [.OK] && !Context.Dialogs.panelModalActive
               && Context.QuickLauncherService.shared.refocuses == 1,
               "the modal path hands focus back through the launcher")

        // Each picker runs its dialog to completion on the next turn; the
        // state changes below happen while that dialog is still pending.
        Context.reset()
        let selection = Context.DialogState()
        let picker = Context.Dialogs(workspace: selection)
        var applied = 0
        func pick(_ response: NSApplication.ModalResponse = .OK, meanwhile: () -> Void = {}) {
            let panel = Context.NSSavePanel()
            panel.response = response
            picker.pickFile(panel) { applied += 1 }
            meanwhile()
            Context.DispatchQueue.main.drain()
        }
        pick()
        expect(applied == 1 && selection.pendingDrop == nil, "a current choice applies once")
        pick { selection.running = true }
        expect(applied == 1, "a picker returning during a conversion leaves the selection alone")
        selection.running = false
        pick { Context.AppFeature.mediaTools.isAvailable = false }
        expect(applied == 1, "disabling Media revokes a pending picker")
        Context.AppFeature.mediaTools.isAvailable = true
        let newer = UUID()
        pick { selection.pendingDrop = newer }
        expect(applied == 1 && selection.pendingDrop == newer,
               "a stale panel neither replaces the selection nor invalidates a newer drop")
        selection.pendingDrop = nil
        pick { selection.inputs = [URL(fileURLWithPath: "/changed.jpg")] }
        expect(applied == 1, "a changed selection rejects the old destination")
        pick(.cancel)
        expect(applied == 1 && selection.pendingDrop == nil, "cancelling the current choice releases it")
        selection.running = true
        let blocked = Context.NSSavePanel()
        picker.pickFile(blocked) { applied += 1 }
        Context.DispatchQueue.main.drain()
        expect(blocked.modalRuns == 0 && applied == 1, "no dialog opens while a conversion runs")
    }
}
