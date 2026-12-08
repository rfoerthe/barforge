// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management: its place in the catalog, its texts and its settings.
/// The classifier, timeline and log parser suites join here as the
/// milestones in docs/POWER-MANAGEMENT-PLAN.md land.
enum PowerManagementTests {
    static func run(_ suite: TestSuite) {
        catalog(suite)
        strings(suite)
        preferences(suite)
    }

    private static func catalog(_ suite: TestSuite) {
        let feature = AppFeature.powerManagement
        suite.expect(feature.rawValue == "powerManagement", "the Power Management id is stable")
        suite.expect(feature.group == .energyDisplay && !feature.installedByDefault && feature.isBeta,
                     "Power Management is an opt-in beta in Energy and display")
        suite.expect(feature.enabledKeys == [DefaultsKey.powerManagementEnabled],
                     "installing Power Management turns its recording switch on")
        suite.expect(feature.permissions.isEmpty, "Power Management needs no permission")
        suite.expect(feature.energyProfile == .periodic,
                     "Power Management keeps a heartbeat and polls while it is visible")
        suite.expect(feature.settingsDestination == FeatureSettingsDestination(.powerManagement),
                     "Power Management has a Settings page of its own")
        suite.expect(FeatureVisibilitySupport.features(for: .powerManagement) == [feature],
                     "the Power Management page is gated by the feature")
        suite.expect(feature.symbolName != AppFeature.keepAwake.symbolName,
                     "Power Management looks different from Keep Awake")
    }

    private static func strings(_ suite: TestSuite) {
        let english = PowerManagementFeatureStrings.enUS
        for language in AppLanguage.allCases where language != .enUS {
            let text = FeatureStrings.powerManagement(language)
            suite.expect(text.title != english.title && text.hubDescription != english.hubDescription
                         && text.recordToggle != english.recordToggle
                         && text.recordCaption != english.recordCaption
                         && text.betaNote != english.betaNote,
                         "\(language.rawValue) translates Power Management")
        }
    }

    private static func preferences(_ suite: TestSuite) {
        suite.expect(Defaults.registeredDefaults[DefaultsKey.powerManagementEnabled] as? Bool == false,
                     "Power Management records nothing until it is installed")
        suite.expect(SettingsBackupSupport.exportKeys().contains(DefaultsKey.powerManagementEnabled),
                     "the Power Management switch travels with backups")
    }
}
