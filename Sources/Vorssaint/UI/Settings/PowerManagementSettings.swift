// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import SwiftUI

/// Settings page of Power Management: the recording switch, and a note when
/// the system log cannot be read.
struct PowerManagementSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.powerManagementEnabled) private var enabled = false
    @ObservedObject private var service = PowerManagementService.shared

    private var strings: PowerManagementFeatureStrings { FeatureStrings.powerManagement(l10n.language) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(strings.title).font(.title2.bold())
                    Text(strings.hubDescription)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                SettingsCard {
                    SettingsRow(symbol: AppFeature.powerManagement.symbolName, title: strings.recordToggle,
                                caption: strings.recordCaption) {
                        Toggle(strings.recordToggle, isOn: $enabled)
                            .labelsHidden()
                            .onChange(of: enabled) { _, _ in
                                PowerManagementService.shared.syncWithPreferences()
                            }
                    }
                }
                if service.isActive, service.logFormatUnknown {
                    Label(FeatureStrings.powerManagementPanel(l10n.language).logFormatUnknown,
                          systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(strings.betaNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .padding(22)
        }
        .toggleStyle(.switch)
    }
}
