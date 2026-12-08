// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management: records when the Mac was awake, asleep or in DarkWake
/// and shows what keeps it from sleeping.
///
/// This is the groundwork: the service follows the hub and its own switch,
/// but does not observe anything yet. The blocker monitor, the recorder, the
/// history store and the log import arrive in later milestones (see
/// docs/POWER-MANAGEMENT-PLAN.md).
final class PowerManagementService: ObservableObject {
    static let shared = PowerManagementService()

    /// Whether the feature is installed and its recording switch is on.
    @Published private(set) var isActive = false

    private init() {}

    /// Called by the hub, by the settings switch and at launch. An
    /// uninstalled feature keeps nothing resident.
    func syncWithPreferences() {
        let active = AppFeature.powerManagement.isAvailable
            && UserDefaults.standard.bool(forKey: DefaultsKey.powerManagementEnabled)
        guard active != isActive else { return }
        isActive = active
    }

    /// Notes a regular quit before the app ends. Nothing to note yet.
    func shutdown() {}
}
