// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit
import SwiftUI

/// What the sheet with the recovery key is open for.
struct TimeTrackingKeyRequest: Identifiable {
    let id = UUID()
    let key: DatabaseKey
    /// `true`: the question before encrypting with this key.
    let encrypts: Bool
}

/// Shows the recovery key to write down or copy: before encrypting the
/// database, and later from the settings (`settings_window.rs`
/// `confirm_encryption`, `show_recovery_key`).
struct TimeTrackingKeySheet: View {
    let request: TimeTrackingKeyRequest
    /// The user wants to encrypt; the sheet closes itself.
    let onEncrypt: () -> Void

    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private var strings: TimeTrackingEncryptionStrings { FeatureStrings.timeTrackingEncryption(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(request.encrypts ? strings.encryptTitle : strings.keyTitle).font(.headline)
            Text(request.encrypts ? strings.encryptInfo : strings.keyInfo)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 8) {
                Text(lines)
                    .font(.system(size: 13, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize()
                    .accessibilityLabel(strings.keyTitle)
                    .accessibilityValue(request.key.recoveryText)
                Button(copied ? strings.keyCopied : strings.copyKey) { copy() }
                    .controlSize(.small)
            }
            HStack {
                Spacer()
                if request.encrypts {
                    Button(FeatureStrings.timeTrackingSettings(l10n.language).cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                    Button(strings.encryptButton) {
                        onEncrypt()
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                } else {
                    Button(strings.done) { dismiss() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 460)
    }

    /// Two lines of four groups.
    private var lines: String {
        let groups = request.key.recoveryText.split(separator: "-")
        return groups.prefix(4).joined(separator: "-") + "-\n" + groups.dropFirst(4).joined(separator: "-")
    }

    /// Marked as concealed, so clipboard histories (Barforge's own too) leave it out.
    private func copy() {
        let item = NSPasteboardItem()
        item.setString(request.key.recoveryText, forType: .string)
        item.setString("", forType: NSPasteboard.PasteboardType(ClipboardHistorySensitiveText.concealedPasteboardType))
        NSPasteboard.general.clearContents()
        copied = NSPasteboard.general.writeObjects([item])
    }
}
