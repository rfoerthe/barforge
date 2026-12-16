// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit

/// Asks for the recovery key of an encrypted database until one is accepted or
/// the user cancels (`menubar.rs` `ask_recovery_key`). Not modal, so recording
/// and the menu bar go on meanwhile.
enum TimeTrackingKeyPrompt {
    private static var current: NonModalAlert?

    /// `reason` says why it asks, `info` what the key is for. `accept` returns
    /// what is wrong with the key, or `nil` when it was taken.
    static func ask(reason: String?, info: String, accept: @escaping (DatabaseKey) -> String?) {
        if let window = current?.alert.window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        present(problem: reason, info: info, text: "", accept: accept)
    }

    private static func present(problem: String?, info: String, text: String,
                                accept: @escaping (DatabaseKey) -> String?) {
        let language = L10n.shared.language
        let strings = FeatureStrings.timeTrackingEncryption(language)
        let field = NSTextField(string: text)
        field.placeholderString = "XXXXXXXX-XXXXXXXX-XXXXXXXX-…"
        field.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        field.setAccessibilityLabel(strings.keyTitle)
        field.setFrameSize(NSSize(width: 320, height: field.fittingSize.height))

        let alert = NSAlert()
        alert.messageText = strings.unlockTitle
        alert.informativeText = [problem, info].compactMap { $0 }.joined(separator: "\n\n")
        alert.addButton(withTitle: strings.unlockButton)
        alert.addButton(withTitle: FeatureStrings.timeTrackingSettings(language).cancel).keyEquivalent = "\u{1b}"
        alert.accessoryView = field
        alert.layout()
        alert.window.initialFirstResponder = field
        current = NonModalAlert.present(alert) { response in
            current = nil
            guard response == .alertFirstButtonReturn else { return }
            let entered = field.stringValue
            let problem = DatabaseKey(recoveryText: entered).map(accept) ?? strings.notAKey
            if let problem { present(problem: problem, info: info, text: entered, accept: accept) }
        }
    }
}
