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
        assertions(suite)
        kernel(suite)
        pmset(suite)
        classifier(suite)
        format(suite)
        history(suite)
        logImport(suite)
        strip(suite)
        historyWindow(suite)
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
        translations(suite)
    }

    /// The panel and the window in every language: translated, with the same
    /// placeholders as English, and in each language's typography.
    private static func translations(_ suite: TestSuite) {
        func texts(_ value: Any) -> [(String, String)] {
            Mirror(reflecting: value).children.compactMap { child in
                (child.value as? String).map { (child.label ?? "", $0) }
            }
        }
        let englishPanel = Dictionary(uniqueKeysWithValues: texts(PowerManagementPanelStrings.enUS))
        let englishHistory = Dictionary(uniqueKeysWithValues: texts(PowerHistoryStrings.enUS))
        for language in AppLanguage.allCases where language != .enUS {
            let panel = FeatureStrings.powerManagementPanel(language)
            let history = FeatureStrings.powerHistory(language)
            let name = language.rawValue
            suite.expect(panel.canSleep != PowerManagementPanelStrings.enUS.canSleep
                         && panel.stripTitle != PowerManagementPanelStrings.enUS.stripTitle
                         && panel.quitWaiting != PowerManagementPanelStrings.enUS.quitWaiting
                         && panel.stateSleep != PowerManagementPanelStrings.enUS.stateSleep
                         && history.windowTitle != PowerHistoryStrings.enUS.windowTitle
                         && history.whyAwake != PowerHistoryStrings.enUS.whyAwake
                         && history.inspectorEmpty != PowerHistoryStrings.enUS.inspectorEmpty
                         && history.clearMessage != PowerHistoryStrings.enUS.clearMessage,
                         "\(name) translates the Power Management panel and window")
            let all = texts(panel).map { ("panel.\($0.0)", $0.1, englishPanel[$0.0] ?? "") }
                + texts(history).map { ("history.\($0.0)", $0.1, englishHistory[$0.0] ?? "") }
            for (field, text, english) in all {
                let conversions = TestFormat.parse(text)?.conversions
                suite.expect(!text.isEmpty && conversions != nil
                             && conversions == TestFormat.parse(english)?.conversions,
                             "\(name) \(field) keeps the placeholders of English")
            }
            let values = all.map(\.1)
            suite.expect(!values.contains { $0.contains("'") || $0.contains("...") || $0.contains("\u{2014}") },
                         "\(name): typographic apostrophes, the ellipsis character and no em dash")
            suite.expect([panel.quitting, history.showHistory, history.clearHistory].allSatisfy { $0.hasSuffix("…") },
                         "\(name): labels that wait or open a window end with an ellipsis")
            let angled = values.contains { $0.contains("«") || $0.contains("»") }
            suite.expect(!angled || [.fr, .ru, .uk].contains(language),
                         "\(name): only French, Russian and Ukrainian quote with angled marks")
            suite.expect(!values.contains { $0.contains("„") } || [.de, .sk].contains(language),
                         "\(name): only German and Slovak open a quote with the low mark")
            let windowTexts = texts(history).map(\.1)
            let states = PMState.allCases.map { panel.name(of: $0) }
            suite.expect(Set(windowTexts).count == windowTexts.count && Set(states).count == states.count,
                         "\(name): the window texts and the state names are distinct")
        }
    }

    private static func preferences(_ suite: TestSuite) {
        suite.expect(Defaults.registeredDefaults[DefaultsKey.powerManagementEnabled] as? Bool == false,
                     "Power Management records nothing until it is installed")
        suite.expect(SettingsBackupSupport.exportKeys().contains(DefaultsKey.powerManagementEnabled),
                     "the Power Management switch travels with backups")
    }

    // MARK: Live blockers (M1)

    private static let now = Date(timeIntervalSince1970: 1_796_000_000)

    /// Shaped like `IOPMCopyAssertionsByProcess` on macOS 27.2 (plan §3.1).
    private static var byProcess: [AnyHashable: Any] {
        [
            NSNumber(value: 118): [[
                "AssertPID": NSNumber(value: 118), "Process Name": "powerd", "AssertLevel": NSNumber(value: 255),
                "AssertType": "PreventUserIdleSystemSleep", "AssertionTrueType": "PreventUserIdleSystemSleep",
                "AssertName": "Powerd - Prevent sleep while display is on",
                "AssertStartWhen": now.addingTimeInterval(-300),
            ] as [String: Any]],
            NSNumber(value: 849): [[
                "AssertPID": NSNumber(value: 849), "Process Name": "Siri AI", "AssertLevel": NSNumber(value: 255),
                "AssertType": "PreventUserIdleSystemSleep", "AssertionTrueType": "PreventUserIdleSystemSleep",
                "AssertName": "UIIntelligenceSupport", "AssertStartWhen": now.addingTimeInterval(-231 * 3600),
            ] as [String: Any]],
            NSNumber(value: 95484): [[
                "AssertPID": NSNumber(value: 95484), "Process Name": "Claude", "AssertLevel": NSNumber(value: 255),
                "AssertType": "NoIdleSleepAssertion", "AssertionTrueType": "PreventUserIdleSystemSleep",
                "AssertName": "Electron", "AssertStartWhen": now.addingTimeInterval(-33 * 3600),
            ] as [String: Any]],
            NSNumber(value: 307): [[
                "AssertPID": NSNumber(value: 307), "Process Name": "coreaudiod", "AssertLevel": NSNumber(value: 255),
                "AssertType": "PreventUserIdleSystemSleep", "AssertionTrueType": "PreventUserIdleSystemSleep",
                "AssertName": "com.apple.audio.context.preventuseridlesleep",
                "AssertionOnBehalfOfPID": NSNumber(value: 30301), "ResourcesUsed": ["audio-out"],
                "AssertStartWhen": now.addingTimeInterval(-2),
            ] as [String: Any]],
            NSNumber(value: 176): [[
                "AssertPID": NSNumber(value: 176), "Process Name": "WindowServer", "AssertLevel": NSNumber(value: 255),
                "AssertType": "UserIsActive", "AssertName": "com.apple.iohideventsystem.queue.tickle",
                "AssertTimeoutTimeLeft": NSNumber(value: 577), "AssertStartWhen": now.addingTimeInterval(-23),
            ] as [String: Any], [
                "AssertPID": NSNumber(value: 176), "Process Name": "WindowServer", "AssertLevel": NSNumber(value: 0),
                "AssertType": "PreventSystemSleep", "AssertName": "released",
            ] as [String: Any]],
        ]
    }

    private static func assertions(_ suite: TestSuite) {
        let list = PMAssertion.list(from: byProcess)
        suite.expect(list.count == 5, "released assertions (level 0) are left out")
        let claude = list.first { $0.pid == 95484 }
        suite.expect(claude?.type == "PreventUserIdleSystemSleep" && claude?.declaredType == "NoIdleSleepAssertion",
                     "the effective type wins over the declared one")
        let audio = list.first { $0.pid == 307 }
        suite.expect(audio?.onBehalfOfPID == 30301 && audio?.responsiblePID == 30301
                     && audio?.resources == ["audio-out"],
                     "an assertion coreaudiod holds for an app belongs to that app")
        suite.expect(list.first { $0.pid == 176 }?.timeoutLeft == 577, "the timeout left is read")
        let selfBehalf = PMAssertion(dictionary: ["AssertType": "PreventSystemSleep",
                                                  "AssertionOnBehalfOfPID": NSNumber(value: 42)], pid: 42)
        suite.expect(selfBehalf?.onBehalfOfPID == nil && selfBehalf?.pid == 42,
                     "on behalf of itself is no daemon, and the listed PID fills a missing AssertPID")
        suite.expect(PMAssertion(dictionary: ["AssertName": "x"], pid: 1) == nil, "an assertion needs a type")
        suite.expect(PMAssertion.list(from: [42: [["AssertType": "UserIsActive"]]]).first?.pid == 42,
                     "plain Int keys work too")
    }

    private static func kernel(_ suite: TestSuite) {
        let usb = PMKernelAssertion(dictionary: ["ID": NSNumber(value: 4858), "Level": NSNumber(value: 255),
                                                 "Assertions": NSNumber(value: 4),
                                                 "Owner": "com.apple.usb.externaldevice.00100000",
                                                 "RegistryEntryID": NSNumber(value: UInt64(4296137391))])
        suite.expect(usb?.bits == .usbExternalDevice && usb?.registryEntryID == 4296137391,
                     "a USB kernel assertion is read with its registry entry")
        suite.expect(PMKernelAssertion(dictionary: ["ID": NSNumber(value: 500), "Level": NSNumber(value: 0),
                                                    "Assertions": NSNumber(value: 1), "Owner": "x"]) == nil,
                     "a kernel assertion at level 0 is not active")
        suite.expect(PMBlockerClassifier.impact(of: .usbExternalDevice) == .normal
                     && PMBlockerClassifier.impact(of: .thunderbolt) == .normal
                     && PMBlockerClassifier.impact(of: [.magicPacketWake, .networkKeepAlive]) == .normal,
                     "USB, Thunderbolt and network wake do not keep the Mac from sleeping")
        suite.expect(PMBlockerClassifier.impact(of: .cpu) == .preventsSleep
                     && PMBlockerClassifier.impact(of: .externalMediaMounted) == .preventsSleep
                     && PMBlockerClassifier.impact(of: .preventDisplaySleep) == .keepsDisplayOn,
                     "CPU, idle sleep and mounted media block sleep; display bits keep only the display on")
        suite.expect(PMBlockerClassifier.kind(of: [.usbExternalDevice, .cpu]) == .cpu
                     && PMBlockerClassifier.kind(of: .networkKeepAlive) == .networkKeepAlive
                     && PMBlockerClassifier.kind(of: []) == .other,
                     "the most serious bit names the device kind")
    }

    private static func pmset(_ suite: TestSuite) {
        let output = """
        System-wide power settings:
         SleepDisabled\t\t0
        Currently in use:
         standby              1
         Sleep On Power Button 1
         hibernatefile        /var/vm/sleepimage
         powernap             1
         sleep                1 (sleep prevented by powerd, Siri AI, Claude)
         ttyskeepawake        1
         displaysleep         10
        """
        let settings = PMPmsetSettings.parse(output)
        suite.expect(!settings.sleepDisabled && settings.sleepMinutes == 1 && settings.displaySleepMinutes == 10
                     && settings.ttysKeepAwake && settings.powerNap,
                     "pmset -g settings are read, \"Sleep On Power Button\" is not taken for sleep")
        suite.expect(settings.sleepPreventedBy == ["powerd", "Siri AI", "Claude"],
                     "the names after \"sleep prevented by\" are listed")
        let off = PMPmsetSettings.parse("System-wide power settings:\n SleepDisabled\t\t1\nCurrently in use:\n sleep 0\n")
        suite.expect(off.sleepDisabled && off.sleepMinutes == 0 && off.sleepPreventedBy.isEmpty,
                     "disabled sleep and a never-sleep timer are recognized")
        suite.expect(PMPmsetSettings.parse(" sleep 5\n sleep 0\n").sleepMinutes == 5,
                     "only the first value of a key counts")
        suite.expect(PMPmsetSettings.parse("garbage\n\n") == PMPmsetSettings(), "unknown output yields defaults")
    }

    private static func classifier(_ suite: TestSuite) {
        let apps: [Int32: PMAppInfo] = [
            849: PMAppInfo(name: "Siri AI", bundlePath: "/System/Library/PrivateFrameworks/Siri AI.app",
                           isRegularApp: false),
            95484: PMAppInfo(name: "Claude", bundlePath: "/Applications/Claude.app", isRegularApp: true),
            30301: PMAppInfo(name: "Music", bundlePath: "/System/Applications/Music.app", isRegularApp: true),
            4242: PMAppInfo(name: "Barforge", bundlePath: "/Applications/Barforge.app", isRegularApp: false),
        ]
        var input = PMBlockerInput(assertions: PMAssertion.list(from: byProcess), apps: apps, ownPID: 4242)
        input.kernel = [PMKernelAssertion(id: 4858, owner: "com.apple.usb.externaldevice.00100000",
                                          bits: .usbExternalDevice, registryEntryID: 7)]
        input.deviceNames = [7: "USB2.0 Hub"]
        var rows = PMBlockerClassifier.blockers(input)
        func row(_ id: String) -> PMBlocker? { rows.first { $0.id == id } }

        suite.expect(rows.map(\.impact) == rows.map(\.impact).sorted(), "rows are sorted most serious first")
        suite.expect(rows.prefix(3).map(\.title) == ["Siri AI", "Claude", "Music"],
                     "among the blockers, the one held longest comes first")
        suite.expect(row("process-118")?.impact == .normal, "powerd's display-on assertion is normal behavior")
        suite.expect(row("process-176")?.impact == .transient, "user activity is a short system task")
        suite.expect(row("process-307") == nil && row("process-30301")?.via == "coreaudiod"
                     && row("process-30301")?.impact == .preventsSleep,
                     "audio playback is listed under the playing app, via coreaudiod")
        suite.expect(row("process-95484")?.canQuit == true && row("process-95484")?.details == ["Electron"]
                     && row("process-95484")?.since == now.addingTimeInterval(-33 * 3600),
                     "a regular app can be quit and shows its assertion name and start")
        suite.expect(row("process-849")?.canQuit == false, "a system process is never offered to quit")
        suite.expect(row("process-30301")?.canQuit == false, "an app inside /System is never offered to quit")
        suite.expect(row("kernel-4858")?.title == "USB2.0 Hub" && row("kernel-4858")?.impact == .normal
                     && row("kernel-4858")?.details == ["com.apple.usb.externaldevice.00100000"],
                     "a kernel assertion shows the device name and keeps the owner as detail")
        suite.expect(PMBlockerClassifier.summary(rows) == PMBlockerSummary(preventingSleep: 3, keepingDisplayOn: 0),
                     "the summary counts what keeps the Mac from sleeping")

        input.assertions.append(PMAssertion(pid: 4242, processName: "Barforge", type: "PreventUserIdleSystemSleep",
                                            name: "Keep Awake", since: now))
        input.settings = PMPmsetSettings(sleepDisabled: true, sleepMinutes: 0, ttysKeepAwake: true)
        input.remoteSessions = 2
        input.ownSleepDisabled = true
        rows = PMBlockerClassifier.blockers(input)
        suite.expect(row("process-4242")?.isOwn == true && row("process-4242")?.canQuit == false,
                     "Barforge's own Keep Awake is marked and never offered to quit")
        suite.expect(row("setting-sleepDisabled")?.isOwn == true
                     && row("setting-neverSleeps")?.source == .setting(.neverSleeps)
                     && row("setting-remoteSessions")?.source == .setting(.remoteSessions(2)),
                     "settings that keep the Mac awake are listed")
        input.remoteSessions = 0
        input.ownSleepDisabled = false
        rows = PMBlockerClassifier.blockers(input)
        suite.expect(row("setting-remoteSessions") == nil && row("setting-sleepDisabled")?.isOwn == false,
                     "ttyskeepawake alone does not block, and disablesleep is only Barforge's when it set it")

        let display = PMBlockerClassifier.blockers(PMBlockerInput(assertions: [
            PMAssertion(pid: 9, processName: "Keynote", type: "PreventUserIdleDisplaySleep", name: "Slideshow"),
        ]))
        suite.expect(PMBlockerClassifier.summary(display) == PMBlockerSummary(preventingSleep: 0, keepingDisplayOn: 1)
                     && PMBlockerClassifier.summary(display).canSleep,
                     "a display assertion alone leaves the Mac able to sleep")
        suite.expect(display.first?.title == "Keynote", "without app info the process name is the title")
        suite.expect(PMBlockerClassifier.impact(ofType: "SomethingNew") == .transient,
                     "an unknown assertion type is hidden as a short task, not raised as a blocker")
    }

    private static func format(_ suite: TestSuite) {
        let s = PowerManagementPanelStrings.enUS
        suite.expect(PMFormat.duration(20, s) == "<1 min" && PMFormat.duration(12 * 60, s) == "12 min"
                     && PMFormat.duration(3 * 3600 + 5 * 60, s) == "3 h 05 min"
                     && PMFormat.duration(231 * 3600 + 40 * 60, s) == "9 d 15 h"
                     && PMFormat.duration(-5, s) == "<1 min",
                     "durations read as minutes, hours or days")
        suite.expect(PMFormat.duration(2 * 86_400, .de) == "2 T 0 h", "German uses its own day unit")
        let german = PowerManagementPanelStrings.de
        suite.expect(german.canSleep != PowerManagementPanelStrings.enUS.canSleep
                     && FeatureStrings.powerManagementPanel(.de).quit == german.quit
                     && FeatureStrings.powerManagementPanel(.fr).quit == PowerManagementPanelStrings.fr.quit
                     && PowerManagementPanelStrings.fr.quit != PowerManagementPanelStrings.enUS.quit,
                     "every language has its own panel texts")
    }
}

