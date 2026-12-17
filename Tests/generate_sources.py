#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Vorssaint

"""Compile selected production methods against test doubles, without an app.

Bodies are read verbatim on every build, never copied into a maintained fixture.
The narrow declaration/indentation contract fails closed if a method moves or
changes shape; the Swift compiler then checks the generated source normally.
"""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "build/generated-tests"


def declaration(path, prefix, scope=None, *, closing="}", overloads=None):
    lines = (ROOT / path).read_text().splitlines(keepends=True)
    lower, upper = 0, len(lines)
    if scope is not None:
        scopes = [i for i, line in enumerate(lines) if line.startswith(scope)]
        if len(scopes) != 1:
            raise ValueError(f"Expected one scope {scope!r} in {path}")
        lower = scopes[0] + 1
        upper = next(i for i in range(lower, len(lines)) if lines[i].rstrip() == "}")
    starts = [i for i in range(lower, upper) if lines[i].startswith(prefix)]
    # Overloads can share their first line. Name how many there are, and
    # every one of them is returned in source order.
    if overloads is not None:
        if len(starts) != overloads:
            raise ValueError(f"Expected {overloads} declarations {prefix!r} in {path}")
        return "".join(_declaration_at(path, lines, start, prefix, closing) for start in starts)
    if len(starts) != 1:
        raise ValueError(f"Expected one declaration {prefix!r} in {path}")
    return _declaration_at(path, lines, starts[0], prefix, closing)


def _declaration_at(path, lines, start, prefix, closing):
    indent = prefix[:len(prefix) - len(prefix.lstrip())]
    end = next(i for i in range(start + 1, len(lines)) if lines[i].rstrip() == indent + closing)
    body = "".join(lines[start:end + 1])
    return f'#sourceLocation(file: {json.dumps(path)}, line: {start + 1})\n{body}\n#sourceLocation()\n'


def write(name, text):
    path = OUTPUT / name
    if not path.exists() or path.read_text() != text:
        path.write_text(text)


def availability_declaration(path, prefix):
    return declaration(path, prefix).replace(".feature.isAvailable", ".feature.isAvailable(in: ReviewDefaults.current)")


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    shortcut_row = "Sources/Vorssaint/UI/ShortcutRecorderButton.swift"
    # Keep the registrars, takeover ownership and recording lifecycle intact.
    # Only the existing preference-reader arguments point at the isolated suite;
    # Carbon, WindowServer, windows and unrelated features are boundary doubles.
    def shortcut_preferences(body):
        if body.count(".assignedShortcut()") != 1:
            raise ValueError("Expected one shortcut preference reader in the registrar")
        return (body.replace(".assignedShortcut()",
                             ".assignedShortcut(storedValue: { UserDefaults.standard.string(forKey: $0) })")
                .replace("AppFeature.keepAwake.isAvailable",
                         "AppFeature.keepAwake.isAvailable(in: UserDefaults.standard)")
                .replace("AppFeature.textSnippets.isAvailable",
                         "AppFeature.textSnippets.isAvailable(in: UserDefaults.standard)"))

    row_actions = "".join(declaration(shortcut_row, prefix).replace("private func", "func", 1)
                          for prefix in ["    private func clear()", "    private func reset()",
                                         "    private func save(_ shortcut:"])
    if row_actions.count("excluding: role,") != 1 or row_actions.count("includeInactive: includeInactiveConflicts)") != 1:
        raise ValueError("Expected one injectable role-conflict lookup in the shortcut row")
    row_actions = row_actions.replace(
        "excluding: role,",
        "excluding: role, isOn: { UserDefaults.standard.bool(forKey: $0) }, "
        "isAvailable: { $0.isAvailable(in: UserDefaults.standard) },")
    row_actions = row_actions.replace(
        "includeInactive: includeInactiveConflicts)",
        "includeInactive: includeInactiveConflicts, "
        "radialMenuShortcuts: { [] }, "
        "storedValue: { UserDefaults.standard.string(forKey: $0) })")
    write("ShortcutClearing.swift", "import AppKit\nimport Carbon.HIToolbox\nimport Combine\n"
          + "extension ShortcutClearingTests {\n"
          + shortcut_preferences(declaration("Sources/Vorssaint/Services/HotkeyManager.swift",
                                              "final class HotkeyManager:"))
          + declaration("Sources/Vorssaint/Services/QuickTools/QuickToolHotkey.swift", "final class QuickToolHotkey {")
          + declaration("Sources/Vorssaint/Services/SystemShortcutTakeover.swift", "enum SystemShortcutTakeover {")
          + declaration("Sources/Vorssaint/Services/ShortcutCapture.swift", "enum ShortcutCapture {")
          + declaration(shortcut_row, "final class RecorderButton:")
          + "final class Library: LibraryState {\nstatic let shared = Library()\n"
          + shortcut_preferences(declaration("Sources/Vorssaint/Services/Snippets/SnippetLibraryService.swift",
                                              "    func syncWithPreferences()"))
          + "}\nfinal class Row: RowState {\n" + row_actions
          + "}\nenum Backup {\n"
          + declaration("Sources/Vorssaint/Services/SettingsBackup.swift", "    static func apply(settings:")
          + "}\n}\n")
    write("SettingsCommandDispatch.swift", "import Foundation\n"
          + "extension SettingsFeatureTests.CommandDispatchHost {\nstatic func run() {\n"
          # Both app entry points are named main.swift. Keep diagnostics in
          # this generated file to avoid ambiguous #fileID source locations.
          + "\n".join(line for line in declaration(
              "Sources/Vorssaint/main.swift", "if let command = SettingsBackupSupport.command(")
              .splitlines() if not line.startswith("#sourceLocation")) + "\n"
          + "}\n}\n")
    backup = "Sources/Vorssaint/Services/SettingsBackup.swift"
    write("SettingsFileContract.swift", "import AppKit\nimport Darwin\n"
          + "extension SettingsFileTests {\nenum Backup {\n"
          + "".join(declaration(backup, prefix) for prefix in [
              "    static func write(to ", "    static func readSettings(at ",
              "    static func apply(settings:", "    static var configFileURL:", "    static func writeConfigFile(",
              "    static func applyConfigFileAtLaunch(", "    static func anotherInstanceIsRunning("])
          + "}\n}\n")
    recent_captures = "Sources/Vorssaint/Services/QuickTools/RecentCaptureService.swift"
    write("RecentCapturePanel.swift", "import Foundation\nimport Carbon.HIToolbox\n"
          + "extension RecentCapturePanelTests {\nfinal class Service: Fixture {\n"
          + "".join(declaration(recent_captures, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func installPanelMonitors(",
                                   "    private func removePanelMonitors()", "    func hideHistoryWindow()"])
          + "}\n}\n")
    resolver = "Sources/Vorssaint/Services/Switcher/AXWindowResolver.swift"
    resolver_lines = (ROOT / resolver).read_text().splitlines()
    resolver_constants = "".join(
        next(line for line in resolver_lines if line.startswith(prefix))
        .replace("private static", "static", 1) + "\n"
        for prefix in ["    static let remoteElementIDLimit:",
                       "    static let remoteLookupBudget:",
                       "    static let chosenWindowIDLimit:",
                       "    static let chosenWindowBudget:"])
    write("AXHiddenSpaceLookup.swift", "import ApplicationServices\nimport CoreGraphics\nimport Foundation\n"
          + "extension AXHiddenSpaceLookupTests.Resolver {\n"
          + resolver_constants
          + "".join(declaration(resolver, prefix).replace("private static", "static", 1)
                    for prefix in ["    static func elementsOnHiddenSpace(",
                                   "    static func prepareForRequest("])
          + "}\n")
    recorder = "Sources/Vorssaint/Services/Recorder/ScreenRecorderService.swift"
    write("RecorderPreparation.swift", "import AppKit\nimport CoreFoundation\nextension RecorderPreparationTests {\n"
          + "final class Service: Fixture {\n"
          + "".join(declaration(recorder, prefix).replace("private func", "func", 1)
                    .replace("DispatchQueue.main.asyncAfter", "ScreenshotCountdownTests.Clock.main.asyncAfter")
                    for prefix in ["    func recordAudio(", "    private func beginRecording(", "    private func pendingStartIsAuthorized(",
                                   "    private func invalidatePendingStart()", "    var hasActiveCapture:",
                                   "    func stopOrCancelActiveCapture()", "    func prepareForSelection()",
                                   "    var countdownIsPending:", "    func record(_ region:", "    private func prepareCountdown(",
                                   "    private func startCountdown(", "    private func tickCountdown(",
                                   "    func beginTermination()", "    func finishAudioBeforeTermination(",
                                   "    func cancelTermination()", "    private func updateAudioFile("])
          + "}\n}\nextension RecorderPreparationTests.RecorderWriter {\n"
          + declaration("Sources/Vorssaint/Services/Recorder/RecorderWriter.swift", "    static func onMainRunLoop(")
          + "}\n")
    write("SwitcherFullscreenScope.swift", "import AppKit\nimport ApplicationServices\nimport CoreGraphics\n"
          + "extension SwitcherFullscreenScopeTests.Enumerator {\n"
          + "".join(declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift", prefix)
                    .replace("private ", "", 1) for prefix in [
                        "    struct DisplayScope:", "    struct WindowList {", "    struct AppSnapshot:",
                        "    struct Snapshot:", "    static func enumerateSwitcherWindows(",
                        "    static func rememberSwitcherWindows(",
                        "    static func beginSourcePrefetch(",
                        "    private struct WalkApps {",
                        "    private static func regularBundlePaths(",
                        "    static func appPID(forWindowOwner",
                        "    private static func walkApps(",
                        "    static func listWindowsForCommandBar(",
                        "    static func listWindowsForDockPreview(",
                        "    private static func listWindows(appRules:",
                        "    private static func listWindows(filterPID:",
                        "    static func selectWindows(",
                        "    private static func orderByUse(",
                        "    private struct AccessibilityWindowSnapshot {",
                        "    private struct AccessibilityWindowSnapshotList {",
                        "    private static func appendAccessibilityOnlyWindows(",
                        "    private static func appendWindowlessApps(",
                        "    private static func switchableFrame(", "    private static func frameIsSwitchable(",
                        "    private static func frameLooksFullscreen("])
          + declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift",
                        "    static func listWindows(for pid: pid_t, maximumCount: Int = 12,", overloads=2)
          + declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift",
                        "final class WindowServerWindowList {")
              .replace("SpaceWindowBridge.windowIDList()",
                       "SwitcherFullscreenScopeTests.Bridge.windowIDList()")
              .replace("CGWindowListCreateDescriptionFromArray(",
                       "SwitcherFullscreenScopeTests.Enumerator.CGWindowListCreateDescriptionFromArray(")
              .replace("CGWindowListCopyWindowInfo(",
                       "SwitcherFullscreenScopeTests.Enumerator.CGWindowListCopyWindowInfo(")
          + "}\nextension SwitcherFullscreenScopeTests.Bridge {\n"
          + "".join(declaration("Sources/Vorssaint/Services/Switcher/SpaceWindowBridge.swift", prefix)
                    .replace("private ", "", 1) for prefix in [
                        "    private static func windowTags(of", "    static func isExcludedFromWindowCycle("])
          + "}\n")
    write("SwitcherHistoryReconcile.swift", "import Foundation\nimport CoreGraphics\n"
          + "extension SwitcherQuickCommitTests.HistoryFixture {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/WindowUseTracker.swift",
                        "    func reconcile(")
          + declaration("Sources/Vorssaint/Services/Switcher/WindowUseTracker.swift", "    func recordSwitch(")
              .replace("sourceRequest: sourceRequest)", "sourceRequest: sourceRequest, now: SwitcherHoverSelectionTests.Queue.time)", 1)
          + declaration("Sources/Vorssaint/Services/Switcher/WindowUseTracker.swift", "    func confirmSwitchSource(")
          + declaration("Sources/Vorssaint/Services/Switcher/WindowUseTracker.swift", "    func recordObservedFocus(")
          + declaration("Sources/Vorssaint/Services/Switcher/WindowUseTracker.swift", "    func recordDestroyedWindow(")
          + declaration("Sources/Vorssaint/Services/Switcher/WindowUseTracker.swift", "    private func readFocusedWindow(")
              .replace("private func", "func", 1).replace("WindowActivator.focusedWindowID(for: ", "readAXFocus(")
          + "}\n")
    (OUTPUT / "SwitcherWindowTitles.swift").unlink(missing_ok=True)
    write("SwitcherWindowTitlesContract.swift", "import AppKit\nimport ApplicationServices\n"
          + "extension SwitcherWindowTitleTests {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowTitles.swift",
                        "final class SwitcherWindowTitles {")
          + "}\n")
    write("SwitcherRememberedSelection.swift", "import AppKit\nimport ApplicationServices\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowInventory.swift",
                        "struct SwitcherInventorySpaces {")
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowEvents.swift",
                        "final class SwitcherNotificationLifetime {")
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowEvents.swift",
                        "struct SwitcherWindowWatch {")
          + "extension SwitcherRememberedSelectionTests.Selection {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowSelection.swift",
                        "    static func contains(")
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowSelection.swift",
                        "    static func excludesFrontmostApp(")
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowSelection.swift",
                        "    static func select(")
          + "}\nextension SwitcherRememberedSelectionTests.WindowEvents {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowEvents.swift",
                        "    static func matchesWindowNumber(")
          + "}\nextension SwitcherRememberedSelectionTests.Inventory.WindowEnumerator {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift",
                        "    static func ownWindowID(")
          + "}\nextension SwitcherRememberedSelectionTests.Inventory {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowInventory.swift",
                        "    private func observeScreenChanges(").replace("private func", "func", 1)
          + "}\nextension SwitcherRememberedSelectionTests.SessionOpening.Events {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowEvents.swift", "    enum Event {")
          + "}\nextension SwitcherRememberedSelectionTests.SessionOpening.WindowEnumerator {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift", "    static func readFrontAppSelection(")
          + declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift", "    private static func frontAppWindowStack(")
          + "}\nextension SwitcherRememberedSelectionTests.SessionOpening {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SwitcherWindowInventory.swift",
                        "final class SwitcherWindowInventory {")
              .replace("NSWorkspace.shared", "desktop").replace("NSApp.windows", "desktop.windows")
              .replace("private func remove(pid:", "func remove(pid:")
              .replace("CGWindowListCopyWindowInfo(", "SwitcherRememberedSelectionTests.SessionOpening.windowInfo(")
              .replace("screenObservers = observeScreenChanges()",
                       "screenObservers = observeScreenChanges(in: desktop.notificationCenter)")
              .replace("NotificationCenter.default.removeObserver", "desktop.notificationCenter.removeObserver")
          + "}\n")
    write("RecorderSystemAudioTapLifecycle.swift", "import CoreAudio\nimport Foundation\n"
          + "extension RecorderSystemAudioTapLifecycleTests {\n"
          + declaration("Sources/Vorssaint/Services/Recorder/RecorderCaptureEngine.swift",
                        "final class RecorderAudioDeviceWatch:")
              .replace("AudioObjectGetPropertyData(", "RouteHAL.read(")
              .replace("AudioObjectAddPropertyListenerBlock(", "RouteHAL.add(")
              .replace("AudioObjectRemovePropertyListenerBlock(", "RouteHAL.remove(")
          + "final class Tap: Fixture, @unchecked Sendable {\n"
          + declaration("Sources/Vorssaint/Services/Recorder/RecorderSystemAudioTap.swift", "    func stop() async")
          + declaration("Sources/Vorssaint/Services/Recorder/RecorderSystemAudioTap.swift", "    private func rebuildPipelineIfChanged()").replace("private func", "func", 1)
          + "}\n}\n")
    tap = "Sources/Vorssaint/Services/Recorder/RecorderSystemAudioTap.swift"
    write("RecorderSystemAudioTrust.swift", "import Accelerate\nimport AVFoundation\nimport Darwin\n"
          + "extension RecorderSystemAudioTrustTests {\n"
          + declaration(tap, "final class RecorderAudioFlag {")
          + declaration(tap, "final class RecorderAudioHostTime {")
          + declaration(tap, "enum RecorderAudioProbe {")
          + "final class Session: Fixture {\n"
          + declaration(recorder, "    private func streamHeardSound(against").replace("private func", "func", 1)
          # The first line alone tells it from the one-line didStopWith callback.
          + declaration(recorder, "    func captureEngine(_ engine: RecorderCaptureEngine,\n")
          + "}\n}\n")
    write("SwitcherAccessibilitySnapshot.swift", "import ApplicationServices\nimport CoreGraphics\nimport Foundation\n"
          + "extension SwitcherAccessibilitySnapshotTests.Reader {\n"
          + "".join(declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift", prefix)
                    .replace("private ", "", 1) for prefix in [
                        "    private struct AccessibilityWindowSnapshot {",
                        "    private struct AccessibilityWindowSnapshotList {",
                        "    private struct AccessibilityWindowAttributes {",
                        "    private enum WindowReading: Equatable {",
                        "    private static func accessibilityWindows(for pid: pid_t,",
                        "    private static func userFacingReading(",
                        "    private static func isWatermarkOverlay(",
                        "    private static func frameLooksFullscreen(",
                        "    private static func hasWorkingMinimizeButton(",
                        "    private static func accessibilityWindowAttribute(",
                        "    private static func boolAttribute(",
                        "    private static func appendUnique(", "    private static func contains("])
          + "}\n")
    write("TransientPasteRuntime.swift", "import AppKit\nimport Carbon.HIToolbox\nimport CoreGraphics\n"
          + "extension TransientPasteTests {\n"
          + declaration("Sources/Vorssaint/Services/TransientPaste.swift", "final class TransientPaste {")
              .replace("NSPasteboard.general", "TransientPasteTests.pasteboard")
              .replace("board.writeObjects([item])", "TransientPasteTests.writeTemporaryItem(item)")
              .replace("switch board.accessBehavior", "switch TransientPasteTests.accessBehavior")
          + "}\nextension TransientPasteTests.ClipboardHistoryService {\n"
          + declaration("Sources/Vorssaint/Services/Clipboard/ClipboardHistoryService.swift",
                        "    static func preparePasteShortcut(to")
          + "}\n")
    write("TextSnippetExpansion.swift", "import AppKit\nimport Carbon.HIToolbox\nimport CoreGraphics\n"
          + "extension TextSnippetExpansionTests {\n"
          + declaration("Sources/Vorssaint/Services/Snippets/TextSnippetService.swift",
                        "    static func postExpansion(")
          + "}\n")
    general = "Sources/Vorssaint/UI/Settings/GeneralSettings.swift"
    write("LaunchAtLoginSettings.swift", "import Foundation\n"
          + "extension LaunchAtLoginSettingsTests.View {\n"
          + "".join(declaration(general, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func refreshLaunchAtLogin()",
                                   "    private func setLaunchAtLogin("])
          + "}\n")
    cleaner_view = "Sources/Vorssaint/UI/Cleaner/CleanerView.swift"
    feature_hub = "Sources/Vorssaint/UI/Settings/FeatureHubSettings.swift"
    write("FeatureHubLayout.swift", "import AppKit\nimport SwiftUI\nextension FeatureHubLayoutTests.Page {\n"
          + "".join(declaration(feature_hub, prefix).replace("    private var", "    var", 1)
                    for prefix in ["    private var content:", "    private var restartCard:",
                                   "    private var isSearching:", "    private var featureSearchField:"])
          + declaration(feature_hub, "    private var searchResults:").replace("private var", "@ViewBuilder var", 1)
          + declaration(feature_hub, "    private func groupTitle(").replace("private func", "func", 1)
          + "}\nextension FeatureHubLayoutTests {\n"
          + declaration("Sources/Vorssaint/UI/Settings/SettingsCard.swift", "struct SettingsCard<")
          + "}\n"
          + declaration(feature_hub, "private struct FeatureHubScrollAnchor:"))
    write("CleanerLayout.swift", "import SwiftUI\nextension CleanerLayoutTests.Results {\n"
          + "".join(declaration(cleaner_view, prefix).replace("    private ", "    @ViewBuilder\n    ", 1)
                    for prefix in ["    private var resultsState:", "    private var resultsGroups:",
                                   "    private func section("])
          + "}\n")
    # The three state checkbox is only tested through its sources, so the row must draw them.
    if declaration(cleaner_view, "    private func groupRow(").count('Toggle("", sources: groupMarks(group), isOn: \\.self)') != 1:
        raise ValueError("Expected the Cleaner group row to draw its checkbox from groupMarks")
    write("CleanerRowPaging.swift", "import AppKit\nimport SwiftUI\nextension CleanerRowPagingTests.Rows {\n"
          + declaration(cleaner_view, "    private enum DisplayGroup:").replace("private enum", "enum", 1)
          + "".join(declaration(cleaner_view, "    private func " + name).replace("    private func", "    func", 1)
                    for name in ["items(for group:", "groupRow(", "showMoreRows(", "expansionBinding(",
                                 "itemRow(", "includeBinding(", "groupBinding(", "groupMarks("])
          + "}\nextension CleanerRowPagingTests.Cleaner {\n"
          + "".join(declaration("Sources/Vorssaint/Services/Cleaner/JunkCleaner.swift", prefix)
                    for prefix in ["    func setInclude(_ include: Bool, for id:",
                                   "    func setInclude(_ include: Bool, forItems"])
          + "}\n")
    scrolling = declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotScrollingCapture.swift",
                            "enum ScreenshotScrollingCapture {")
    # A virtual clock must replace both sides of the sampling interval.
    # Mixing real sleeps with a frozen clock would hang the capture loop.
    if scrolling.count("ProcessInfo.processInfo.systemUptime") != 4 or scrolling.count("Task.sleep(nanoseconds:") != 1:
        raise ValueError("Expected the scrolling capture clock reads and sample delay")
    write("ScrollingCaptureLoop.swift", "import AppKit\nimport CoreGraphics\n"
          + "extension ScreenshotScrollingCaptureTests {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotAutomaticScroller.swift",
                        "final class ScreenshotAutomaticScroller:").replace("event.post(tap:", "Desktop.record(event, tap:")
          + scrolling.replace("    private static func stitch(", "    static func stitch(")
          .replace("ProcessInfo.processInfo.systemUptime", "source.clock.now")
          .replace("Task.sleep(nanoseconds:", "source.clock.sleep(nanoseconds:")
          + "}\n")
    write("ClipboardHistoryImageEditor.swift", "import AppKit\nimport UniformTypeIdentifiers\n"
          + "extension ClipboardHistoryImageEditorTests {\nfinal class Host: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/Clipboard/ClipboardHistoryService.swift",
                        "    func editImage(")
          + "}\n}\nextension ClipboardHistoryImageEditorTests.ScreenshotService {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift",
                        "    static func imageCapture(")
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift",
                        "    static func clipboardImage(")
          + "}\n")
    write("ScreenshotImageImportFlow.swift", "import AppKit\nextension ScreenshotImageImportTests.Flow {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift",
                        "    private enum ImageImportSource:").replace("private enum", "enum", 1)
          + "final class Host: State {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift",
                        "    private func importImage(").replace("private func importImage", "func importImage", 1)
          + "}\n}\n")
    editor = "Sources/Vorssaint/Services/QuickTools/ScreenshotEditorController.swift"
    write("ScreenshotImageFileOutput.swift", "import AppKit\nextension ScreenshotImageFileTests.Service {\n"
          + "".join(declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift", prefix)
                    for prefix in ["    static func dragItemProvider(", "    static func temporaryExportFile(",
                                   "    static func saveDestination(",
                                   "    private static func fileName("])
          + "}\n")
    write("ScreenshotClipboard.swift", "import AppKit\nextension ScreenshotClipboardTests {\n"
          + "final class Editor: State {\n"
          + "".join(declaration(editor, prefix).replace(
              "ScreenshotSupport.copiedFilesDirectory()", "ScreenshotClipboardTests.copyDirectory")
              for prefix in [
              "    func copyToClipboard()", "    static func copyImage(", "    static func copyFile(",
              "    struct ClipboardPayload:",
              "    static func clipboardPayload(from export: ScreenshotRenderer.Export) ->",
              "    static func clipboardPayload(from export: ScreenshotRenderer.Export,",
              "    static func copyClipboardPayload("])
          + "}\n}\n")
    write("RecentCaptureCopy.swift", "import AppKit\nimport CryptoKit\nimport ImageIO\nextension ScreenshotClipboardTests {\n"
          + "enum ScreenshotSelectionController {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotSelectionController.swift",
                        "    struct Capture {")
          + "}\nenum CaptureRenderer {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift",
                        "    static func flatten(")
          + "}\nfinal class History: HistoryState {\n"
          + "private var pendingCopy: CopyRequest?\nvar isCopying: Bool { pendingCopy != nil }\n"
          + "var staged: URL? { pendingCopy?.output?.file }\n"
          + "".join(declaration(recent_captures, prefix).replace(
              "ScreenshotSupport.copiedFilesDirectory()", "ScreenshotClipboardTests.copyDirectory")
              for prefix in [
                  "    func showHistoryWindow()", "    func prepareForCopy()",
                  "    private final class CopyRequest {",
                  "    private final class CopyOutput {", "    func copy(", "    private func publishCopy(",
                  "    private func finishCopy(", "    private func loadScreenshot(",
                  "    private static func isSafeName(", "    func recordScreenshot(",
                  "    private static func thumbnail(", "    private func prepend(",
                  "    private func publish()", "    private func cappedIDs(", "    func clear()",
                  "    func remove(", "    func reload()", "    private func pruneMissingEntries()",
                  "    private func entryExists("])
          + "}\n}\n")
    write("ScreenshotCanvasModel.swift",
          "import AppKit\nextension ScreenshotCanvasModelTests {\nfinal class Host: Fixture {\n"
          + declaration(editor, "    @Published var editingTextID:").replace("@Published ", "", 1)
          + "".join(declaration(editor, prefix) for prefix in [
              "    func pasteImage(", "    func commitCanvasExpansion(",
              "    private var trimmedEditingText:", "    var hasPendingTextChanges:", "    func commitText(",
              "    func markExported()", "    private func recordCleanState()", "    private func refreshDirtyState()",
              "    private func registerUndo(", "    private func trimHistory(",
              "    func applyCrop()", "    func undo()", "    func redo()",
              "    private func restore(", "    var canUndo:", "    var canRedo:",
              "    func cancelCanvasExpansion()", "    func leaveCanvasExpansion()", "    func hitTest(",
              "    func beginDrag(", "    func continueDrag(", "    func endDrag(",
              "    private func finishDrawing(", "    private func updateDraft(",
              "    func selectedAnnotationOwns(", "    private func selectExistingAnnotation(",
              "    private func beginSelectDrag(", "    private func finishSelectDrag(",
              "    private func syncControls(", "    func wordIndex("])
          + declaration(editor, "    private func continueSelectDrag(").replace("private func", "func", 1)
          + "}\n}\nextension ScreenshotCanvasModelTests.CloseController {\n"
          + declaration(editor, "    func windowShouldClose(")
          + "}\n")
    write("ScreenshotEditorPaste.swift",
          "import AppKit\nextension ScreenshotCanvasModelTests.Paste {\nfinal class Host: Fixture {\n"
          + declaration(editor, "    private func pasteImageFromClipboard()").replace("private func", "func", 1)
          + "}\n}\n")
    expansion_preview = "Sources/Vorssaint/UI/Screenshot/ScreenshotCanvasExpansionPreview.swift"
    write("ScreenshotExpansionPreviewChrome.swift", "import SwiftUI\n"
          + "extension ScreenshotCanvasSupportTests {\nenum ExpansionPreview {\n"
          + declaration(expansion_preview, "    struct Layout {")
          + declaration(expansion_preview, "    static func cardHole(")
          + "}\n}\n")
    panel = "Sources/Vorssaint/App/AppDelegate.swift"
    write("UpdateIntroFlow.swift", "import AppKit\nimport Foundation\n"
          + "extension UpdateIntroFlowTests {\nfinal class Host: Fixture {\n"
          + "".join(declaration(panel, prefix).replace("    private ", "    ", 1) for prefix in [
              "    private func presentUpdateIntros()", "    private func showSupportUpdateIntroIfNeeded()",
              "    func windowShouldClose(", "    func windowWillClose(", "    private func markOnboardingComplete()",
              "    private func markSupportUpdateIntroSeenIfCurrentUpdate()", "    private func markSupportUpdateIntroSeen()",
              "    private func queueWhatsNewIfNeeded(", "    private func showWhatsNewIfNeeded()",
              "    private func markWhatsNewSeen()", "    private func keepUpdateWindowReachable(",
              "    private func restoreSettingsLevelAfterWhatsNew()"])
          + "}\n}\n")
    write("PostUpdateStatusItemRecovery.swift", "import AppKit\nimport Foundation\n"
          + "extension PostUpdateStatusItemRecoveryTests {\nfinal class Host: Fixture {\n"
          + "".join(declaration(panel, prefix).replace("private ", "") for prefix in [
              "    private func recoverStatusItemAfterUpdate(",
              "    private func verifyPostUpdateStatusItem(",
              "    private func iconIsOnScreen("])
          + "}\n}\n")
    write("MenuPanelRecovery.swift", "import AppKit\nimport Foundation\n"
          + "extension MenuPanelRecoveryTests {\nfinal class Host: Fixture {\n"
          + "".join(declaration(panel, prefix).replace("private ", "") for prefix in [
              "    private struct PanelAnchor", "    private func statusButtonMidX(",
              "    private func statusScreen(", "    private func positionSettingsWindow(",
              "    private var freshStatusClick:", "    private func captureStatusClick(",
              "    private func correctedPopoverMidX(", "    private func resolvePanelAnchor(",
              "    private func frameStillDescribesMenuBar(", "    private func statusFrameNeedsAnchorOverride(",
              "    private func anchorVisibleFrame(", "    private func applyPopoverDriftFrame(",
              "    private func beginPopoverDriftCorrection(window: NSWindow, anchor: PanelAnchor) {",
              "    private func armPopoverDriftCorrection(", "    private func endPopoverDriftCorrection(",
              "    private func showPopover(", "    func popoverWillClose(", "    func popoverDidClose(",
              "    private func finishPopoverClose(",
              "    private func releasePanelResources(", "    private func anchorAfterForeignClose(",
              "    private func reopenPanelAfterForeignClose(", "    private func shouldDismissPopover(",
              "    private var popoverIsOpen:", "    private func showMetricPanel(",
              "    private func reanchorMetricPopover(", "    private func switchMetricPopover(",
              "    private func beginPanelActivationTracking(", "    private func updatePanelActivationSource(",
              "    private func endPanelActivationTracking(", "    private func returnActivation(",
              "    private func runPopoverCloseCompletions(",
              "    private struct PanelPresentation", "    private func beginPanelPresentationWatch(",
              "    private func logPanelPresentation(", "    private func endPanelPresentationWatch(",
              "    private static func milliseconds(",
              "    private func closePopoverNow(", "    private func fadeOutPopover(",
              "    private func finishPopoverFadeOut(", "    private func closePopoverWithoutAnimation("])
          .replace(", privacy: .public", "")
          .replace("func endPanelActivationTracking()", "@discardableResult func endPanelActivationTracking()")
          + "func closePopover(animated: Bool = true, reason: PanelCloseReason) { closePopoverNow(animated: animated, reason: reason, completion: nil) }\n"
          + "var popoverAnchor: PanelAnchor?\nvar lastGoodPanelAnchor: PanelAnchor?\n"
          + "var panelPresentation: PanelPresentation?\nvar panelPresentationSerial = 0\nvar panelPresentationObservers: [NSObjectProtocol] = []\n"
          + "}\n}\n")
    write("MenuPanelKey.swift", "import Foundation\nimport Carbon.HIToolbox\n"
          + "extension MenuPanelKeyTests {\nfinal class Host: Fixture {\n"
          + "".join(declaration(panel, prefix).replace("private ", "", 1) for prefix in [
              "    private func handlePopoverKeyDown(", "    private func isPlainPopoverHoldKey(",
              "    private func isTextEditingActive("])
          + "}\n}\n")
    brightness = "Sources/Vorssaint/Services/Display/BrightnessService.swift"
    write("DisplayRestoration.swift", "import CoreGraphics\nimport Foundation\n"
          + "extension DisplayRestorationTests {\nfinal class BrightnessService: Fixture {\n"
          + declaration(brightness, "    enum DisplayControlFailure:")
          + "".join(declaration(brightness, prefix).replace("private ", "", 1) for prefix in [
              "    private static func restorationDisplayFingerprint(",
              "    private static func rememberDisplaySwitchedOff(",
              "    private static func forgetDisplaySwitchedOff(",
              "    private static func configureDisplay(", "    private func restoreDisplay(",
              "    private func canRestoreDisplay(",
              "    private func syncLidObserver(", "    private func restoreDeferredDisplays(",
              "    private func restoreManagedDisplays(", "    func restoreDisplaysLeftOff(",
              "    private func commitDisplayToggle(", "    private func finishDisplayToggle(",
              "    private func restoreManagedDisplayIfHeadless(",
              "    private func performHeadlessDisplayRestoration(",
              "    private func recordDiscoveredTopology(", "    private func discardReplacedDisplay(",
              "    private func displaysWillSleep(", "    private func displaysWokeUp(",
              "    private func reapplyManagedDisplayDisables(", "    private func observeScreenUnlock(",
              "    private func screensChanged("])
          + "}\n}\n")
    write("BrightnessStep.swift", "import CoreGraphics\nimport Foundation\nimport os\n"
          + "extension BrightnessStepTests {\n"
          + "".join(declaration(brightness, prefix).replace("private ", "", 1) for prefix in [
              "    private struct Route", "    private enum DDCProbe"])
          + "final class Service: Fixture {\n"
          + declaration(brightness, "    private func step(").replace("private ", "", 1)
          + declaration(brightness, "    private func commitStep(").replace("private ", "", 1)
          + declaration(brightness, "    private func forcedSoftwarePaths(")
          + declaration(brightness, "    func setSoftwareDimmingPreferred(")
          + declaration(brightness, "    func setExtendedDimmingPreferred(")
          + declaration(brightness, "    private func writeDDCLuminance(").replace("private ", "", 1)
          + declaration(brightness, "    private func writeExtendedBrightness(").replace("private ", "", 1)
          + declaration(brightness, "    private static func writeSystemBrightness(").replace("private ", "", 1)
          + "}\n}\n")
    write("BrightnessReconnect.swift", "import CoreGraphics\nimport Foundation\nimport os\n"
          + "extension BrightnessReconnectTests {\n"
          + declaration(brightness, "struct BrightnessDisplay:")
          + "".join(declaration(brightness, prefix).replace("private ", "", 1) for prefix in [
              "    private struct Route", "    private struct PendingWrite", "    private struct ExternalService",
              "    private struct GammaTable", "    private enum DDCProbe", "    private struct AudioRoute"])
          + "final class Service: Fixture {\n"
          + "".join(declaration(brightness, prefix).replace("private ", "", 1) for prefix in [
              "    private static func restorationDisplayFingerprint(",
              "    private func recordDiscoveredTopology(", "    private func retryIncompleteScan(",
              "    private func rebuild(",
              "    private func displaysWillSleep(", "    private func step(", "    private func commitStep(",
              "    func setBrightness(_ value: Double,", "    private func drainPendingLevels(",
              "    private func writeExtendedBrightness(", "    private func writeDDCLuminance(",
              "    private func applySoftwareDim(", "    private func captureGammaBaselineIfNeeded(",
              "    private func readGammaTable("])
          .replace("CGGetDisplayTransferByTable(", "readGamma(")
          .replace("CGSetDisplayTransferByTable(", "writeGamma(")
          .replace("CGGetOnlineDisplayList(", "readDock(")
          .replace("CGDisplayIsBuiltin(", "isPanel(")
          .replace("CGDisplayIsAsleep(", "isAsleep(")
          + "}\n}\n")
    speaker_panel = "Sources/Vorssaint/UI/MenuPanel/BrightnessSection.swift"
    write("DisplaySpeakerService.swift", "import CoreAudio\nimport CoreGraphics\nimport Darwin\nimport Foundation\nimport SwiftUI\n"
          + "extension DisplaySpeakerVolumeTests {\n"
          + "typealias BrightnessService = Service\n"
          + declaration(speaker_panel, "struct MonitorSpeakerVolumeRow:")
          + declaration(speaker_panel, "private struct SpeakerRowVisibility:")
          + "".join(declaration(brightness, prefix).replace("private ", "", 1) for prefix in [
              "    private struct AudioRoute", "    private struct PendingAudio", "    private enum DDCProbe"])
          + "final class Service: Fixture {\nstatic var shared = Service()\n"
          + "".join(declaration(brightness, prefix).replace("private func", "func", 1) for prefix in [
              "    func syncWithPreferences(", "    func stop(",
              "    private func acceptRebuildForPublication(", "    private func invalidateSpeakerRoutes(",
              "    private func cancelPendingAudio(", "    func isDisplayPending(",
              "    func speakerRowEditing(", "    func hideSpeakerRow(", "    func refreshSpeakerVolume(",
              "    func requestSpeakers(", "    private func acceptsSpeakerTarget(", "    private func drainPendingAudio(",
              "    private func isCurrentSpeakerChange(", "    private func confirmSliderWrite(",
              "    private func writeSpeakers(", "    var sliderFeedbackOutput:",
              "    private func readSelectedAudioOutput(", "    private func invalidateSelectedAudioOutput(",
              "    func confirmDefaultOutputUID(", "    private func confirmOutputUID(",
              "    func monitorSpeakerOutput(", "    private func confirmsZeroUnmute(", "    private func probeAudio("])
          + "}\n}\n"
          + "extension DisplaySpeakerVolumeTests.DDCWriter {\n"
          + declaration(brightness, "    private func ddcSend(").replace("private func", "func", 1)
          + "}\nextension DisplaySpeakerVolumeTests.PreciseVolumeRollerService {\n"
          + declaration("Sources/Vorssaint/Services/Audio/PreciseVolumeRollerService.swift", "    static var volumeFeedbackEnabled:")
          + declaration("Sources/Vorssaint/Services/Audio/PreciseVolumeRollerService.swift", "    static func playVolumeFeedback(")
          + declaration("Sources/Vorssaint/Services/Audio/PreciseVolumeRollerService.swift", "    private static func playVolumeClick(")
          + "}\n")
    write("BrightnessKeyRouting.swift", "import AppKit\nimport os\n"
          + "extension BrightnessKeyRoutingTests {\nfinal class Service: Fixture {\n"
          + "".join(declaration(brightness, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func handleKeyEvent(",
                                   "    private func routeFunctionKey("])
          + "}\n}\n")
    activator = "Sources/Vorssaint/Services/Switcher/WindowActivator.swift"
    resolver = "Sources/Vorssaint/Services/Switcher/AXWindowResolver.swift"
    (OUTPUT / "AXWindowResolver.swift").unlink(missing_ok=True)
    write("AXWindowResolverContract.swift", "import ApplicationServices\nimport CoreGraphics\nimport Foundation\n"
          + "extension AXWindowResolverTests.Resolver {\n"
          + resolver_constants
          + "".join(declaration(resolver, prefix).replace("private static", "static", 1)
                    for prefix in ["    static func windowID(", "    static func element(",
                                   "    private static func actionElement(",
                                   "    private static func resolveRemoteElement(",
                                   "    static func elementsOnHiddenSpace(",
                                   "    static func prepareForRequest(", "    private static func isWindow(",
                                   "    private static func isMinimized("])
          + "}\n")
    write("SwitcherActivationBodies.swift", "import AppKit\nimport ApplicationServices\n"
          + declaration(activator, "final class SwitcherActivationWriteGuard {")
              .replace("NSEvent", "SwitcherActivationTests.InputEvent")
          + "extension SwitcherActivationTests.Activator {\n"
          + "".join(declaration(activator, prefix).replace("private static", "static", 1)
                    for prefix in ["    private static func activateApp(",
                                   "    static func activateAppCooperatively(",
                                   "    private static func activateSource(",
                                   "    static func activationMinimizedState(",
                                   "    static func windowMinimizedState(target:"])
          + "}\nextension SwitcherActivationTests.HiddenSpaceActivator {\n"
          + "".join(declaration(activator, prefix).replace("private static", "static", 1)
                    for prefix in ["    static func raiseWindowOnHiddenSpace(",
                                   "    private static func scheduleSourceStaging(",
                                   "    private static func prepareWindowForActivation(",
                                   "    private static func restoreWindowBeforeFocus(",
                                   "    static func focusWindow(",
                                   "    private static func stageSourceBehindTargetIfNeeded("])
          + "}\nextension SwitcherActivationTests.Bridge {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SpaceWindowBridge.swift", "    private enum FocusAttempt")
          .replace("private enum", "enum", 1)
          + "".join(declaration("Sources/Vorssaint/Services/Switcher/SpaceWindowBridge.swift", prefix)
                    .replace("private static", "static", 1) for prefix in [
                        "    static func frontWindow(", "    static func focusWithoutRaise(",
                        "    private static func makeKeyWithoutRaise(",
                        "    private static func finishFocusHandoff(",
                        "    private static func makeKeyWithPress(",
                        "    private static func postKeyPress("])
          + declaration("Sources/Vorssaint/Services/Switcher/SpaceWindowBridge.swift",
                        "    private static func postFocusRecord(")
          .replace("private static", "@discardableResult static", 1)
          + "}\n")
    write("SwitcherWindowClose.swift", "import AppKit\nimport ApplicationServices\n"
          + "extension SwitcherWindowCloseTests.Activator {\n"
          + "".join(declaration(activator, prefix)
                    .replace("fileprivate static", "static", 1)
                    .replace("private static", "static", 1)
                    .replace("    static func finishPendingWindowClose(",
                             "    @discardableResult\n    static func finishPendingWindowClose(", 1)
                    for prefix in ["    static func closeWindow(", "    private static func closableElement(",
                                   "    private static func leaveFullscreenToClose(",
                                   "    static func closeWindowIncludingHiddenState(",
                                   "    fileprivate static func finishPendingWindowClose(",
                                   "    fileprivate static func windowExistsForClose("])
          + "}\nextension SwitcherWindowCloseTests {\n"
          + declaration(activator, "fileprivate final class SwitcherPendingWindowClose")
              .replace("fileprivate final class", "final class", 1)
          + "}\n")
    preview_provider = "Sources/Vorssaint/Services/Switcher/WindowPreviewProvider.swift"
    write("WindowServerCapture.swift", "import CoreGraphics\nimport CoreImage\nimport Foundation\nimport ScreenCaptureKit\n"
          + "extension WindowServerCaptureContract.Provider {\n"
          + "".join(declaration(preview_provider, prefix) for prefix in [
              "    func refreshPreviews(", "    static func captureViaWindowServer(", "    func cachedPreview(",
              "    private func store(", "    private static func rectifiedStripCapture(",
              "    private struct PreviewTarget {",
              "    private static func bestWindowMatch(", "    private static func titlesMatch(",
              "    private static func frameDistance("])
          + "}\n")
    write("ScreenshotAttachedCapture.swift", "import AppKit\nimport ScreenCaptureKit\n"
          + "extension ScreenshotAttachedCaptureTests {\nenum Engine {\n"
          + "".join(declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotCaptureEngine.swift", prefix)
                    .replace("private static", "static", 1)
                    for prefix in ["    private static func captureAttached(", "    private static func alphaCoverage(",
                                   "    private static func composeAttached(", "    static func captureIndependentWindow("])
          + "}\n}\n")
    write("ScratchpadExport.swift", "import AppKit\nimport Foundation\n"
          + "extension ScratchpadExportContract {\nfinal class Service: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScratchpadService.swift",
                        "    func exportText(")
          + "}\n}\n")
    write("ScratchpadEditor.swift", "import AppKit\nimport Carbon.HIToolbox\nimport Combine\nimport SwiftUI\n"
          + "extension ScratchpadEditorContract {\nfinal class Service: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScratchpadService.swift", "    func toggleTask(")
          + "}\n"
          + declaration("Sources/Vorssaint/UI/PlainTextEditor.swift", "struct PlainTextEditor:")
          + "}\n")
    write("ScratchpadSave.swift", "import Foundation\n"
          + "extension ScratchpadSaveContract {\nfinal class Service: Fixture {\n"
          + "".join(declaration("Sources/Vorssaint/Services/QuickTools/ScratchpadService.swift", prefix)
                    .replace("private func", "func", 1) for prefix in [
                        "    func commitEdits(", "    private func flushSave(", "    private func save(",
                        "    func createPad("])
          + "}\n}\n")
    write("WallpaperPicker.swift", "import AppKit\nimport Foundation\nimport UniformTypeIdentifiers\n"
          + "extension WallpaperPickerContract {\nfinal class Service: Fixture {\n"
          + "".join(declaration("Sources/Vorssaint/Services/Wallpaper/WallpaperService.swift", prefix)
                    .replace("private func", "func", 1) for prefix in [
                        "    func addImages(", "    func addFolder(", "    private func present(",
                        "    private func bringForward("])
          + "}\n}\n")
    write("MusicLaunchBlockerLifecycle.swift", "import AppKit\nimport Foundation\n"
          + "extension MusicLaunchBlockerContract {\nfinal class Service: Fixture {\n"
          + "".join(declaration("Sources/Vorssaint/Services/Audio/MusicLaunchBlocker.swift", prefix)
                    .replace("private ", "", 1) for prefix in [
                        "    func syncWithPreferences(", "    private func start(", "    func stop(",
                        "    private func handleLaunch(", "    private func handleMediaKeyEvent("])
          + "}\n}\n")
    middle_click_lifecycle = "".join(
        declaration("Sources/Vorssaint/Services/MiddleClick/MiddleClickService.swift", prefix)
        .replace("private ", "", 1) for prefix in [
            "    private func startMultitouch(", "    private func stopMultitouch(",
            "    private func restartMultitouch(", "    private func installHotplugObserver(",
            "    private func removeObservers(", "    private func stop("])
    for function in ["IONotificationPortCreate", "IONotificationPortSetDispatchQueue",
                     "IOServiceAddMatchingNotification", "IOServiceMatching", "IOIteratorNext",
                     "IOObjectRelease", "IONotificationPortDestroy"]:
        middle_click_lifecycle = middle_click_lifecycle.replace(function + "(", "IO." + function + "(")
    write("MiddleClickTrackpad.swift", "import CoreGraphics\nimport Foundation\nimport IOKit\n"
          + "extension MiddleClickTrackpadContract {\nfinal class Service: Fixture {\n"
          + middle_click_lifecycle
          + "}\n}\n")
    menu_panel = "Sources/Vorssaint/UI/MenuPanel/MenuPanelView.swift"
    write("MiddleClickPanelCaption.swift", "import Foundation\n"
          + "extension MiddleClickTrackpadContract {\nfinal class Panel: PanelFixture {\n"
          + "".join(declaration(menu_panel, prefix).replace("private ", "", 1) for prefix in [
                "    private var middleClickCaption:", "    private func missingPermission("])
          + "}\n}\n")
    write("RadialMenuProfileDeletion.swift", "import Foundation\n"
          + "extension RadialMenuProfileDeletionContract {\nfinal class Settings: Fixture {\n"
          + declaration("Sources/Vorssaint/UI/Settings/RadialMenuSettings.swift",
                        "    private func deleteProfile(").replace("private ", "", 1)
          + "}\n}\n")
    write("RadialFilePicker.swift", "import Foundation\n"
          + "extension RadialFilePickerTests {\nstruct Editor {\n"
          + "let state: ItemState\nvar item: RadialMenuItem {\n"
          + "get { state.item }\nnonmutating set { state.item = newValue }\n}\n"
          + "".join(declaration("Sources/Vorssaint/UI/Settings/RadialMenuSettings.swift", prefix)
                    .replace("private func", "func", 1) for prefix in [
                        "    private func choose(applications:", "    private func applyChosen("])
          + "}\n}\n")
    clipboard = "Sources/Vorssaint/Services/Clipboard/ClipboardHistoryService.swift"
    clipboard_lines = (ROOT / clipboard).read_text().splitlines(keepends=True)
    pending_restore = [line for line in clipboard_lines if line.startswith("    private var pendingRestore:")]
    if len(pending_restore) != 1:
        raise ValueError("Expected one pending clipboard restore declaration")
    capture_limits = [line for line in clipboard_lines if line.startswith((
        "    private static let maxCopiedFiles =", "    private static let maxImageBytes =",
        "    private static let maxRawImageBytes ="))]
    if len(capture_limits) != 3:
        raise ValueError("Expected three clipboard capture limits")
    write("ClipboardCaptureRestore.swift", "import AppKit\nimport Foundation\nimport Combine\n"
          + "extension ClipboardCaptureRestoreTests {\nfinal class Service: Fixture {\n"
          + pending_restore[0].replace("private ", "", 1)
          + "".join(capture_limits)
          + "".join(declaration(clipboard, prefix).replace("from pasteboard: NSPasteboard)",
                                                           "from pasteboard: AppKit.NSPasteboard)")
                    for prefix in ["    private static func copiedFilePaths(", "    private static func copiedPNGImage(",
                                   "    private static func webURLString(", "    private static func isWebURL("])
          + declaration(clipboard, "    @Published private(set) var entries:")
          + "".join(declaration(clipboard, prefix).replace("private ", "", 1) for prefix in [
              "    private enum CapturedContent", "    private func captureIfChanged(",
              "    private static func readPasteboard(", "    private func matchingEntry(",
              "    private func stop()", "    private func invalidatePlainPaste(",
              "    private func promote(", "    private func touch(",
              "    private var firstRecentIndex:", "    private func normalizeEntryOrder(",
              "    private func insertPromoted("])
          + "func setEntries(_ values: [ClipboardHistoryEntry]) { entries = values }\n"
          + "}\n}\n")
    write("ClipboardCommandBarUpdates.swift", "import Combine\nimport Foundation\nextension ClipboardPreviewContract {\n"
          + "final class CommandSearch: CommandSearchFixture {\n"
          + "".join(declaration("Sources/Vorssaint/Services/CommandBar/CommandBarService.swift", prefix)
                    .replace("private func", "func", 1) for prefix in [
                        "    private func observeClipboardSearch(", "    private func refreshClipboardSearch(",
                        "    private func stopClipboardSearch("])
          + "}\n}\n")
    write("ClipboardPreview.swift", "import Foundation\nimport Combine\n"
          + "extension ClipboardPreviewContract {\nfinal class Service: Fixture {\n"
          + declaration(clipboard, "    @Published private(set) var entries:")
          + declaration(clipboard, "    func updateText(")
          + declaration(clipboard, "    func setNote(")
          + "".join(declaration(clipboard, prefix).replace("private ", "", 1) for prefix in [
              "    private func keepEdit(",
              "    func togglePin(", "    func clearRecent(", "    var recentEntries:", "    var recentEntriesSnapshot:",
              "    func copy(_ entry:", "    func copy(_ selectedEntries:", "    private func copyRecordingChangeCount(",
              "    private func touch(",
              "    private var firstRecentIndex:", "    private func normalizeEntryOrder(",
              "    func cancelSearch(", "    func filteredEntries(", "    var filteredQuickEntries:", "    var selectedQuickEntry:",
              "    private func scheduleDeferredSearch(",
              "    func moveQuickSelection(", "    func removeSelectedQuickEntries(",
              "    private var quickBatchEntries:", "    private func quickEntriesForPrimaryAction(",
              "    private func selectedQuickIndex(", "    private func promote(",
              "    private func promoteImage(", "    private func promoteFiles(",
              "    private func insertPromoted("])
          + "static func sha256Hex(_ data: Data) -> String { data.base64EncodedString() }\n"
          + "enum ClipboardImageStore { static func store(_ data: Data) -> String? { \"stored.png\" } }\n"
          + "func setEntries(_ values: [ClipboardHistoryEntry]) { entries = values }\n"
          + "}\n}\n")
    bar = "Sources/Vorssaint/Services/CommandBar/CommandBarService.swift"
    write("CommandBarInputSource.swift", "import Foundation\n"
          + "extension CommandBarInputSourceContract {\n"
          + declaration(bar, "enum InputSourceBorrow {")
          + "final class Service: Fixture {\n"
          + "".join(declaration(bar, prefix).replace("private func", "func", 1) for prefix in [
                        "    private func adoptASCIIInputSource(",
                        "    private func restoreSuspendedInputSource("])
          + "}\n}\n")
    write("CommandBarKillProcessOrder.swift", "import Foundation\n"
          + "extension CommandBarKillProcessOrderContract {\nfinal class Service: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarService.swift",
                        "    private func loadKillProcessEntries(").replace("private func", "func", 1)
          + "}\n}\nextension CommandBarKillProcessOrderContract.Processes {\n"
          + declaration("Sources/Vorssaint/Services/KillProcess/KillProcessService.swift",
                        "    var sortedEntries:")
          + "}\n")
    write("CommandBarTermination.swift", "import AppKit\nimport Foundation\n"
          + "extension CommandBarTerminationContract {\nfinal class Host: Fixture {\n"
          + declaration("Sources/Vorssaint/App/AppDelegate.swift", "    func applicationShouldTerminate(")
          + "}\n}\n")
    feature_runtime = "Sources/Vorssaint/App/FeatureRuntime.swift"
    write("FinderRelaunch.swift", "import Foundation\n"
          + "extension CommandBarTerminationContract {\nfinal class RelaunchHost: RelaunchFixture {\n"
          + declaration(feature_runtime, "    func relaunchApp(")
          + declaration(feature_runtime, "    func prepareRelaunchIfRequested(")
          + "}\n}\n")
    ports = "Sources/Vorssaint/Services/PortManager/PortManagerService.swift"
    write("PortManagerRefresh.swift", "import Darwin\nimport Foundation\n"
          + "extension PortManagerRefreshTests {\nfinal class Service: Fixture {\n"
          + declaration(ports, "    func refresh(")
          + declaration(ports, "    private static func snapshot(").replace("private static", "static", 1)
          + declaration(ports, "    private static func startTimes(").replace("private static", "static", 1)
          + "}\n}\n")
    write("URLCleanerPoll.swift", "import Foundation\n"
          + "extension RepositoryFeatureTests.URLCleanerPollHost {\n"
          + declaration("Sources/Vorssaint/Services/URLCleanerService.swift",
                        "    private static func pollPasteboard(").replace("private static", "static", 1)
          + "}\n")
    write("ProcessName.swift", "import Foundation\n"
          + "extension ProcessNameContract {\nfinal class Lookup: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/ResponsibleProcess.swift", "    static func displayName(")
          + "}\n}\n")
    disk_sampler = "Sources/Vorssaint/Services/Metrics/DiskSampler.swift"
    disk_alerts = "Sources/Vorssaint/Services/SystemMonitor/MonitorAlertService.swift"
    evaluate_disk = declaration(disk_alerts, "    private func evaluateDisk(").replace("private func", "func", 1)
    if evaluate_disk.count("now: Date()") != 2:
        raise ValueError("Expected clocks for disk evaluation and notification completion")
    write("DiskCapacity.swift", "import Foundation\nextension DiskCapacityTests {\n"
          + "final class Sampler: Fixture {\n"
          + "".join(declaration(disk_sampler, prefix).replace("    private ", "    ", 1)
                    for prefix in ["    private struct DiskMetadata {", "    private struct MountedVolume {",
                                   "    func sample(", "    private static func bestCounter(",
                                   "    private func metadata(", "    private func sortVolumes(",
                                   "    private static func mountedVolumes(", "    private static func importantFree(",
                                   "    private static func positiveUInt(_ value: Int?)",
                                   "    private static func positiveUInt(_ value: Int64?)"])
          + "}\n}\n"
          + declaration(disk_alerts, "struct DiskAlertGate")
          + "extension DiskCapacityTests.Delivery {\n"
          + evaluate_disk.replace("now: Date()", "now: Self.now") + "}\n")
    write("SystemMonitorCPU.swift", "import Darwin\nimport Foundation\n"
          + "extension SystemMonitorCPUTests {\nfinal class Monitor: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/SystemMonitor/SystemMonitor.swift",
                        "    private func readCPUUsage(").replace("private func", "func", 1)
          + "}\n}\n")
    monitor = "Sources/Vorssaint/Services/SystemMonitor/SystemMonitor.swift"
    write("SystemMonitorPlan.swift", "import Foundation\n"
          + "extension SystemMonitorPlanTests {\n"
          + declaration(monitor, "struct SystemMonitorPanelNeeds")
          + "final class Monitor: Fixture {\n"
          + declaration(monitor, "    private struct SamplingPlan").replace("private struct", "struct", 1)
          + declaration(monitor, "    private func currentPlan(").replace("private func", "func", 1)
          + "}\n"
          # What the panel and its details ask the monitor for, as shipped.
          + "enum MetricDetailKind {\n"
          + "\n".join(line for line in declaration("Sources/Vorssaint/UI/MenuPanel/MetricDetailView.swift",
                                                   "enum MetricDetailKind:").splitlines()
                      if line.startswith("    case "))
          + "\n" + declaration("Sources/Vorssaint/UI/MenuPanel/MetricDetailView.swift", "    var monitorNeeds:",
                               scope="enum MetricDetailKind:")
          + "}\nfinal class Panel: PanelFixture {\n"
          + declaration("Sources/Vorssaint/UI/MenuPanel/MenuPanelView.swift",
                        "    private var monitorNeeds:").replace("private var", "var", 1)
          + "}\n}\n")
    write("SystemSectionBreakdown.swift", "import Foundation\n"
          + "extension SystemSectionBreakdownTests {\nfinal class Section: Fixture {\n"
          + declaration("Sources/Vorssaint/UI/MenuPanel/SystemSection.swift",
                        "    private func refreshBreakdown(").replace("private func", "func", 1)
          + declaration("Sources/Vorssaint/UI/MenuPanel/SystemSection.swift",
                        "    private func toggleCPUApps(").replace("private func", "func", 1)
          + "}\n}\n")
    uninstall = "Sources/Vorssaint/Services/Uninstall/AppUninstaller.swift"
    for host, path in [("Settings", "Sources/Vorssaint/UI/Settings/URLCleanerSettings.swift"),
                       ("Panel", "Sources/Vorssaint/UI/MenuPanel/PanelURLCleanerView.swift")]:
        write(f"URLCleanerManual{host}.swift", "import Foundation\n"
              + f"extension RepositoryFeatureTests.URLCleanerManual{host} {{\n"
              + "".join(declaration(path, prefix).replace("private ", "", 1)
                        for prefix in ["    private var result:", "    private func copy("])
              + "}\n")
    write("QuickPaste.swift", "import Foundation\nimport CoreGraphics\n"
          + "extension ClipboardFeatureTests.QuickPasteHost {\n"
          + "".join(declaration(clipboard, prefix) for prefix in [
              "    func activateQuickCard(", "    private func selectQuickEntry(",
              "    func copyQuickEntry(_ entry:", "    func copyQuickEntries(",
              "    func canPastePlainText(", "    func pasteQuickEntryAsPlainText(",
              "    private func invalidatePlainPaste("]).replace("private func invalidatePlainPaste", "func invalidatePlainPaste")
          + declaration(clipboard, "    private var plainPasteSessionIsActive:")
          + declaration(clipboard, "    private var historySessionIsActive:")
          + declaration(clipboard, "    var canCopyFromCommandBar:")
          + declaration(clipboard, "    private var anotherWindowHasKeys:").replace("private var", "var", 1)
          + declaration("Sources/Vorssaint/Services/Clipboard/ClipboardHistoryService.swift",
                        "    private func pasteIntoPreviousApp(").replace("private func", "func", 1)
          + "".join(declaration("Sources/Vorssaint/Services/Clipboard/ClipboardHistoryService.swift", prefix)
                    .replace("private func", "func", 1)
                    for prefix in ["    private func afterShelfLeaves(", "    private func shelfDidLeave(",
                                   "    private func pasteStillLands("])
          + "}\n")
    write("ClipboardEntryMenu.swift", "import Foundation\nextension ClipboardPlainPasteTests.Menu {\n"
          + declaration("Sources/Vorssaint/UI/MenuPanel/ClipboardQuickPanelView.swift",
                        "    private func entryActions(")
              .replace("private func", "@ClipboardPlainPasteTests.MenuBuilder func", 1)
              .replace("some View", "[ClipboardPlainPasteTests.Item]")
          + "}\n")
    write("ClipboardPanelPlacement.swift", "import AppKit\n"
          + declaration(clipboard, "private final class ClipboardShelfPanel:").replace(
              "private final class", "class", 1)
          + "extension ClipboardFeatureTests.PanelPlacementHost {\n"
          + declaration(clipboard, "    private static func window(").replace("private static", "static", 1)
          + "".join(declaration(clipboard, prefix).replace("private func", "func", 1) for prefix in [
              "    func showHistoryWindow(", "    private func slideShelf(", "    private func shelfDidLeave(",
              "    private func observePanelGeometry(", "    private func savePanelPosition(",
              "    private func refreshQuickLayout(", "    private func panelMinimumContentSize(",
              "    private func preferredPanelSize(", "    private func savePanelSize(",
              "    private func position(", "    private func resize("])
          + "}\nextension ClipboardFeatureTests {\n"
          + declaration(clipboard, "private final class ClipboardPanelSizeLimit").replace(
              "private final class", "final class", 1)
          + "}\n")
    paste_plain = "Sources/Vorssaint/Services/QuickTools/PastePlainService.swift"
    write("PastePlain.swift", "import AppKit\nimport UniformTypeIdentifiers\n"
          + "extension PastePlainTests {\nfinal class Service: Fixture {\n"
          + "".join(declaration(paste_plain, prefix).replace("private func", "func", 1)
                    for prefix in ["    func performPastePlain()", "    private func pastePlain(",
                                   "    func releaseForStandardPaste()",
                                   "    static func plainText("])
          + "}\n}\nextension PastePlainTests.OriginalPasteHost {\n"
          + declaration("Sources/Vorssaint/Services/TransientPaste.swift", "    func pasteCurrentContents(")
          + "}\n")
    write("URLCleanerSiteSwitch.swift", "import Foundation\n"
          + "extension RepositoryFeatureTests.URLCleanerSiteSwitchHost {\n"
          + "".join(declaration("Sources/Vorssaint/UI/Settings/URLCleanerSettings.swift",
                                prefix).replace("private ", "", 1)
                    for prefix in ["    private func addSite(", "    private func setSite(", "    private func remove("])
          + "}\n")
    write("ClipboardSource.swift", "import Foundation\n"
          + "extension ClipboardFeatureTests.SourceHost {\n"
          + declaration("Sources/Vorssaint/Services/Clipboard/ClipboardIgnoredApps.swift",
                        "    func sourceSinceLastCheck(")
          + "}\n")
    disk_image = "Sources/Vorssaint/Services/DiskImageInstaller/DiskImageInstallerService.swift"
    write("DiskImageHomebrew.swift", "import Foundation\nimport Darwin\nextension DiskImageHomebrewTests {\n"
          + "".join(declaration(disk_image, prefix).replace("private struct", "struct", 1)
                    for prefix in ["    private struct FileIdentity:", "    private struct Candidate {",
                                   "    private struct CommandResult {"])
          + "final class Service: Fixture {\n"
          + "".join(declaration(disk_image, prefix).replace("private ", "", 1)
                    for prefix in ["    private func inspect(", "    private func candidate(",
                                   "    private static func isHomebrewImage(",
                                   "    private static func fileIdentity(", "    private static func validBundle("])
          + "}\n}\n")
    cleaner = "Sources/Vorssaint/Services/URLCleanerService.swift"
    write("URLCleanerRewrite.swift", "import AppKit\n"
          + "extension ClipboardFeatureTests.URLCleanerHost {\n"
          + "".join(declaration(cleaner, prefix).replace("private static", "static", 1) for prefix in [
              "    private static func pollPasteboard(", "    private static func writeToPasteboard("])
          + "}\n")
    write("CommandBarFeatureNames.swift", "import Foundation\nextension AppFeature {\n"
          + declaration(feature_hub, "    func hubTitle(")
          + declaration(feature_hub, "    func hubDescription(")
          + "}\n")
    write("CommandBarCatalogBuild.swift", "import Foundation\n"
          + "extension CommandBarFeatureTests.CatalogBuildHost {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    static func build(")
          + "}\n")
    catalog_source = "Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift"
    write("CommandBarMicrophone.swift", "import Foundation\nimport Combine\n"
          + "extension CommandBarMicMuteTests.CommandBarCatalog {\n"
          + "static func build(automationDenied: Bool) -> [CommandBarEntry] {\n"
          + "let s = Strings.enUS\nvar entries: [CommandBarEntry] = []\n"
          + declaration(catalog_source, "        if AppFeature.micMute.isAvailable {")
          + "return entries\n}\n}\nextension CommandBarMicMuteTests.Bar {\n"
          + "".join(declaration(bar, prefix).replace("private ", "", 1) for prefix in [
              "    private func rebuildCatalog(", "    private func scheduleAnswerRefresh(",
              "    private func browseGroup("])
          + declaration("Sources/Vorssaint/UI/CommandBar/CommandBarView.swift", "    private func accessibilityLabel(")
              .replace("private ", "", 1)
          + "}\n")
    write("CommandBarCatalogSearch.swift", "import AppKit\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "struct CommandBarEntry:")
          + "enum CommandBarCatalogSearch {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    static func includingEnglishNames(")
          + "}\n")
    write("CommandBarCopyAnswer.swift", "import AppKit\n"
          + "extension CommandBarFeatureTests.CopyAnswerHost {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    static func answerEntry(")
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    private static func copyAnswer(").replace("private static", "static", 1)
          + "}\nextension CommandBarFeatureTests.CopyAnswerHost.Completion {\n"
          + declaration(bar, "    func completeSelection(")
          + "}\n")
    write("CommandBarRunScript.swift", "import Foundation\n"
          + "extension CommandBarFeatureTests.ScriptRunHost {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    private static func runScript(").replace("private static", "static", 1)
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarScriptRunner.swift",
                        "final class CommandBarScriptRunner {")
          + "}\n")
    write("CommandBarSelection.swift", "import Foundation\nextension CommandBarSelectionTests {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarSupport.swift", "enum CommandBarText {")
          + "final class Catalog: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    static func selectionEntries(")
          + "}\n}\n")
    write("CommandBarBrightness.swift", "import AppKit\n"
          + "extension CommandBarFeatureTests.BrightnessHost {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    private static func applyBrightness(").replace("private static", "static", 1)
          + "}\n")
    write("PointerScreen.swift", "import AppKit\n"
          + "extension PointerScreenContract.Screen {\n"
          + declaration("Sources/Vorssaint/Core/AppKitExtensions.swift", "    static var withMouse:")
          + "}\n")
    write("CommandBarEmojiBodies.swift", "import Foundation\n"
          + "extension CommandBarEmojiContract.Catalog {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift",
                        "    static func emojiEntries(")
          + "}\nextension CommandBarEmojiContract.Service {\n"
          + "".join(declaration(bar, prefix).replace("private func", "func", 1)
                    for prefix in ["    struct RowAction:", "    private func skinToneActions(",
                                   "    private func recordUsage(", "    private func finish("])
          + "}\n")
    write("MixedStateCheckbox.swift", "import AppKit\nimport SwiftUI\n"
          + declaration("Sources/Vorssaint/UI/SharedUI.swift", "struct MixedStateCheckbox:"))
    write("UninstallerFlow.swift", "import AppKit\nimport Carbon.HIToolbox\nimport Combine\n"
          + "extension UninstallerFlowTests {\n"
          + declaration(uninstall, "    enum Phase:")
          + declaration(uninstall, "    enum Category:")
          + declaration(bar, "    enum Mode:")
          + "final class Uninstaller: UninstallerState {\nstatic let shared = Uninstaller()\n"
          + "".join(line + "\n" for line in (ROOT / uninstall).read_text().splitlines()
                    if line.startswith(("    var selectedSize:", "    var totalSize:")))
          + "".join(declaration(uninstall, prefix) for prefix in [
              "    var selectedHomebrewPackage:", "    var isRemovingWithHomebrew:",
              "    var isRemoving: Bool", "    var canRemoveSelected: Bool", "    func select(appURL:",
              "    func retryHomebrewCheck()", "    func retryHomebrewCheck(host:", "    func cancelHostedScan(",
              "    func reset()", "    func endHostedSession()", "    func setInclude(", "    func setAllIncluded(",
              "    var bulkSelection:", "    struct HomebrewRemovalConfirmation",
              "    var homebrewRemovalConfirmation:", "    func removeSelectedWithHomebrew("])
          + "}\nfinal class Service: ServiceState {\nstatic let shared = Service()\n"
          + "".join(declaration(bar, prefix).replace("private func", "func", 1) for prefix in [
              "    @Published var query", "    private func stopClipboardSearch(", "    private func beginUninstallReview(",
              "    private func handleUninstallKey(", "    func stepBack()",
              "    private func confirmUninstallReview(",
              "    private func finishUninstallReview()"])
          + "}\n}\nextension UninstallerFlowTests.Finder {\n"
          + declaration("Sources/Vorssaint/Services/Finder/FinderCutPaste.swift", "    static func selectionURLs(")
          + "}\n")
    # Run the whole selection and removal model. Only the platform inputs and
    # the final Trash destination are redirected into the disposable home.
    trash_model = declaration(uninstall, "final class AppUninstaller:")
    for system, fixture in [
        ("FileManager.default.homeDirectoryForCurrentUser", "fixtureHome"),
        ("fm.homeDirectoryForCurrentUser", "fixtureHome"),
        ("NSHomeDirectory()", "fixtureHome.path"),
        ("UninstallerSupport.searchFolders(", "fixtureFolders("),
        ("roots: spotlightRoots(home: home)", "roots: []"),
        ("!codeSignatureIsValid(at: appURL)", "fixtureGroups[appURL] == nil"),
        ("= codeSigningIdentity(at:", "= fixtureSigningIdentity(at:"),
        ("fm.trashItem(at: item.url, resultingItemURL: nil)", "moveToFixtureTrash(item.url)"),
    ]:
        if system not in trash_model:
            raise ValueError(f"Uninstaller Trash fixture no longer redirects {system}")
        trash_model = trash_model.replace(system, fixture)
    write("UninstallerTrash.swift", "import AppKit\nimport Combine\nimport CoreServices\nimport Security\n"
          + "extension UninstallerTrashTests {\n" + trash_model
          + "enum Watcher {\n" + declaration("Sources/Vorssaint/Services/Uninstall/TrashAppWatcher.swift",
                                            "    private func offer(").replace("private func offer(", "static func offer(")
          + "}\nfinal class Delegate: WindowHost {\n"
          + declaration("Sources/Vorssaint/App/AppDelegate.swift", "    func openUninstaller(for ")
          + "}\n}\n")
    homebrew = "Sources/Vorssaint/Services/Homebrew/HomebrewManager.swift"
    write("AppUpdatesOperationLog.swift", "extension HomebrewOperationLogRetentionTests.Updates {\n"
          + declaration("Sources/Vorssaint/UI/AppUpdates/AppUpdatesListView.swift",
                        "    private var operationLog:").replace("private var", "var", 1)
          + "}\n")
    write("HomebrewOwnership.swift", "import Foundation\n"
          + "extension HomebrewOwnershipTests.Manager {\n"
          + declaration(homebrew, "    func packageManagingApplication(")
          + declaration(homebrew, "    private func finishOwnershipLoad(")
          + "}\n")
    write("UninstallerCommandBarCleanup.swift", "import Foundation\n"
          + "extension UninstallerCommandBarCleanupTests {\n"
          + declaration(uninstall, "    enum Phase:")
          + "final class Uninstaller: UninstallerState {\n"
          + "".join(declaration(uninstall, prefix).replace("private func", "func", 1)
                    .replace("private static func", "static func", 1) for prefix in [
                        "    var selectedHomebrewPackage:", "    var isRemovingWithHomebrew:",
                        "    var isRemoving: Bool",
                        "    func setInclude(", "    private func finishRemovalAfterHomebrew(",
                        "    private static func removeCommandBarState("])
          + "}\nfinal class Service: ServiceState {\nstatic let shared = Service()\n"
          + "".join(declaration(bar, prefix).replace("private var", "var", 1)
                    .replace("private func", "func", 1) for prefix in [
                        "    var rowShortcuts:", "    private var storedAliases:",
                        "    private var storedPins:", "    private var storedHiddenKeys:",
                        "    private func syncRowHotkeys(", "    private var needsPreparedPanel:",
                        "    func hasStoredApplicationState(",
                        "    func removeApplicationState("])
          + "}\n}\n")
    dock = "Sources/Vorssaint/Services/DockPreview/DockPreviewService.swift"
    write("DockPreviewScroll.swift", "import AppKit\nimport SwiftUI\n"
          + "extension DockPreviewScrollTests {\n"
          + declaration("Sources/Vorssaint/UI/Switcher/DockPreviewPanelView.swift",
                        "private struct DockPreviewPanelContent:").replace("private struct", "struct", 1)
          + "}\n")
    write("DockPreviewPosition.swift", "import AppKit\nimport Combine\nimport Foundation\n"
          + declaration(dock, "private func requestDockPreviewApplicationQuit(")
              .replace("NSRunningApplication", "DockPreviewPositionTests.App")
          + declaration(dock, "private extension CGRect {")
          + "extension DockPreviewPositionTests {\n"
          + declaration(dock, "private final class DockPreviewHoverPanel:").replace("private final", "final", 1)
          + declaration(dock, "fileprivate final class DockPreviewTarget")
              .replace("fileprivate final", "final")
              .replace("NSRunningApplication(processIdentifier: pid)", "App.lookup(pid)")
              .replace("NSRunningApplication", "App")
          + declaration(dock, "private struct PendingHover").replace("private struct", "struct", 1)
          + declaration(dock, "private enum DockPreviewMinimizeConfirmation")
          + declaration(dock, "final class DockPreviewPinnedPanel:")
              .replace("UserDefaults.standard.bool(forKey: DefaultsKey.dockPreviewQuitAppOnClose)",
                       "DockPreviewPositionTests.quitAppOnClose")
              .replace("private var refreshTimer:", "var refreshTimer:")
              .replace("private func refreshWindows()", "func refreshWindows()")
          + "}\n"
          + "extension DockPreviewPositionTests.Service {\n"
          + declaration(dock, "    func syncWithPreferences()", scope="final class DockPreviewService:")
              .replace("UserDefaults.standard", "defaults")
              .replace("DockPreviewAppFilter()", "DockPreviewAppFilter(defaults: defaults)")
              .replace("AppFeature.dockPreview.isAvailable", "featureAvailable")
              .replace("Permissions.shared.", "permissions.")
          + "".join(declaration(dock, prefix, scope="final class DockPreviewService:")
                    .replace("private func", "func", 1)
                    .replace("NotificationCenter.default", "menuCenter")
                    .replace("NSApp.currentEvent?.window", "self.eventWindow")
                    .replace("NSApp.windows", "self.applicationWindows")
                    .replace("NSApp.mainMenu", "self.mainMenu")
                    .replace("NSEvent.mouseLocation", "self.mouseLocation")
                    .replace("WindowActivator.closeWindowIncludingHiddenState", "closeWindowIncludingHiddenState")
                    .replace("UserDefaults.standard.bool(forKey: DefaultsKey.dockPreviewQuitAppOnClose)",
                             "DockPreviewPositionTests.quitAppOnClose")
                    .replace("UserDefaults.standard.bool(forKey: DefaultsKey.dockPreviewKeepDockVisible)",
                             "keepDockVisible")
                    for prefix in ["    private func updateAppFilter(",
                                   "    private func observePanelMenu()",
                                   "    private func stopMenuObservation()",
                                   "    func stop()",
                                   "    func sessionOwner()",
                                   "    func togglePinned()",
                                   "    private func createPinnedPanel(",
                                   "    private func closePinnedPanel(",
                                   "    private func closeAllPinnedPanels()",
                                   "    private static func previewableWindows(",
                                   "    private func finishClosing(",
                                   "    private func applyClosedWindowRemoval(",
                                   "    func beginWindowDrag(",
                                   "    func endWindowDrag(",
                                   "    func dockClickWasHandled()",
                                   "    func closeWindow(",
                                   "    func close(_ item:",
                                   "    private func close(_ item:",
                                   "    private func handle(type:",
                                   "    private func discardFarMouseMove(",
                                   "    private func admitMouseMove(",
                                   "    private func cancelPendingMove()",
                                   "    private func handleOnMain(",
                                   "    private func handleMouseDown(",
                                   "    func panelCovers(",
                                   "    private func handleMouseMoved(",
                                   "    private func scheduleHideIfStillOutside()",
                                   "    private func scheduleHover(",
                                   "    private func schedulePrefetch(",
                                   "    private func beginHoverIfStillValid(",
                                   "    private func beginSession(",
                                   "    private func endSession()",
                                   "    private func tearDownVisuals()",
                                   "    private func cancelPendingHover()",
                                   "    private func cancelPendingHide()",
                                   "    private func cancelPendingMinimizeConfirmations()",
                                   "    private func currentZone(",
                                   "    private func showPanel(",
                                   "    private func resizePanelForCurrentWindows()",
                                   "    private func clampedPanelFrame("])
          + "}\n")
    write("DockPreviewFrameRetry.swift", "import Foundation\nextension DockPreviewFrameRestorationTests {\n"
          + declaration("Sources/Vorssaint/Services/DockPreview/DockPreviewFrameRestoration.swift",
                        "    private static func restore(").replace("private static func", "static func", 1)
          + "}\n")
    write("DockPreviewScope.swift", "import Foundation\nextension DockPreviewScopeTests.Service {\n"
          + "".join(declaration(dock, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func syncSpaceObservation()",
                                   "    private func stopSpaceObservation()"])
          + "}\nextension DockPreviewScopeTests.WindowEnumerator {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/WindowEnumerator.swift",
                        "    static func dockPreviewMayActivate(")
          + "}\n")
    write("PreviewCapturePause.swift", "import Foundation\n"
          + "extension SwitcherModelFeatureTests.PreviewProvider {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/WindowPreviewProvider.swift",
                        "    private static func captureIsPaused(").replace("private static", "static", 1)
          + "}\n")
    write("DockAutohideInput.swift", "import CoreGraphics\nimport Foundation\nextension DockAutohideHoldTests.Service {\n"
          + "".join(declaration(dock, prefix, scope="final class DockPreviewService:")
                    .replace("private func", "func", 1)
                    for prefix in ["    private func beginDockAutohideHold()",
                                   "    private func releaseDockAutohideHold()",
                                   "    private func handleDockHoldInput(type:",
                                   "    private func handle(type:",
                                   "    func commit("])
          + "}\n")
    # The raw wheel tap runs as shipped: linear scrolling's cap, carry and
    # write-back, then the direction change. Only the services it asks and
    # the defaults it reads are fixtures.
    directory = "Sources/Vorssaint/UI/Settings/SettingsDirectory.swift"
    write("ZoomSettingsDirectory.swift", "import Foundation\n"
          + declaration(directory, "struct SettingsSearchState:")
          + declaration(directory, "struct SettingsDirectoryItem:")
          + "enum SettingsDirectory {\n"
          + declaration(directory, "    static func sections(").replace("SuperKeyService.shared.source", ".capsLock")
          + declaration(directory, "    static func searchItems(").replace("SuperKeyService.shared.source", ".capsLock")
              .replace("state: SettingsSearchState = .current", "state: SettingsSearchState")
          + "}\nextension SettingsFeatureTests.SearchCommands {\n"
          + declaration("Sources/Vorssaint/Services/CommandBar/CommandBarCatalog.swift", "    private static func settingsEntries(")
              .replace("private static func", "static func", 1)
          + "}\n")
    wheel_tap = declaration("Sources/Vorssaint/Services/ScrollInverter.swift", "    private func handle(type:",
                            scope="final class ScrollInverter:")
    if wheel_tap.count("AppFeature.linearScroll.isAvailable") != 1:
        raise ValueError("Expected one linear scrolling availability read in ScrollInverter.handle")
    wheel = "Sources/Vorssaint/Services/ScrollInverter.swift"
    wheel_lifecycle = declaration(wheel, "    func syncWithPreferences()").replace(
        "ScrollDirectionPreferences()", "ScrollDirectionPreferences(defaults: UserDefaults.standard)")
    for setting in ["linearScrollWanted", "scrollSpeedWanted"]:
        wheel_lifecycle += declaration(wheel, f"    private static var {setting}:").replace(
            ".isAvailable\n", ".isAvailable(in: UserDefaults.standard)\n")
    write("LinearScrollTap.swift", "import CoreGraphics\nimport Foundation\nextension LinearScrollTapTests.Inverter {\n"
          + wheel_lifecycle + wheel_tap.replace("private func", "func", 1)
                     .replace("AppFeature.linearScroll.isAvailable", "AppFeature.linearScroll.isAvailable(in: defaults)")
          + declaration("Sources/Vorssaint/Services/ScrollInverter.swift", "    func consumeZoom(")
          + "".join(declaration("Sources/Vorssaint/Services/ScrollInverter.swift", prefix)
                    .replace("private func", "func", 1) for prefix in [
                        "    private func postPinchZoomLocked(", "    private func endPinchZoomLocked()"])
          + declaration("Sources/Vorssaint/Services/ScrollInverter.swift", "    static func directionApplied(to event:",
                        scope="final class ScrollInverter:")
          + "}\nextension LinearScrollTapTests.SideWheel {\n"
          + declaration("Sources/Vorssaint/Services/MouseButtons/MouseButtonShortcutService.swift",
                        "    private func sideWheelInput(for event:").replace("private func", "func", 1)
          + "}\n")
    mouse_buttons = "Sources/Vorssaint/Services/MouseButtons/MouseButtonShortcutService.swift"
    spaces_replay = declaration(mouse_buttons, "    private func replaySpacesPress(").replace("private func", "func", 1)
    write("MouseSpacesGestureTap.swift", "import AppKit\nimport ApplicationServices\nimport CoreGraphics\n"
          + "extension MouseSpacesGestureTapTests.Service {\n"
          + "".join(declaration(mouse_buttons, prefix).replace("private ", "", 1)
                    .replace("AppFeature.mouseButtonShortcuts.isAvailable",
                             "AppFeature.mouseButtonShortcuts.isAvailable(in: UserDefaults.standard)")
                    for prefix in ["    private struct SpacesGesturePress {", "    func setCapturing(",
                                   "    private func handle(proxy:", "    private func armSpacesGesture(",
                                   "    private func advanceSpacesGesture("])
          + spaces_replay.replace("if MainHandledTap.post(down, through: proxy) { return }",
                                  "if postThroughProxy(down) { return }")
                         .replace("pressedButtons: NSEvent.pressedMouseButtons", "pressedButtons: pressedButtons")
                         .replace("down.post(tap: .cgSessionEventTap)", "recordReplay(down)")
          + "}\n")
    smooth = "Sources/Vorssaint/Services/SmoothScrollService.swift"
    selection = "Sources/Vorssaint/Services/QuickTools/ScreenshotSelectionController.swift"
    write("ScrollZoomFocus.swift", "import AppKit\nimport ApplicationServices\n"
          + "extension ScrollZoomFocusTests {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/WindowActivator.swift", "    static func focusWindow(")
          + "}\n")
    smooth_handler = declaration(smooth, "    private func handle(type:").replace("private func", "func", 1)
    smooth_handler = smooth_handler.replace("AppFeature.smoothScroll.isAvailable", "AppFeature.smoothScroll.isAvailable(in: UserDefaults.standard)")
    smooth_handler = smooth_handler.replace("AppFeature.linearScroll.isAvailable", "AppFeature.linearScroll.isAvailable(in: defaults)")
    smooth_post = declaration(smooth, "    private func post(vertical:").replace("private func", "func", 1)
    if smooth_post.count("event.postToPid(target.processID)") != 1:
        raise ValueError("Expected one targeted smooth-scroll post")
    write("SmoothScrollRouting.swift", "import AppKit\nimport ApplicationServices\nimport CoreGraphics\n"
          + "extension SmoothScrollRoutingTests.Capture {\n"
          + declaration(selection, "    static func steppedLoupeNeedsRawWheel(")
          + declaration(selection, "    static func isActiveLoupeWindow(")
          + "}\nextension SmoothScrollRoutingTests.Service {\n"
          + smooth_handler
          + declaration(smooth, "    private func stopGlide()").replace("private func", "func", 1)
          + declaration(smooth, "    private func emitFrame(at timestamp:").replace("private func", "func", 1)
          + declaration(smooth, "    private static func pixelField(").replace("private static", "static", 1)
          + smooth_post.replace("event.postToPid(target.processID)", "SmoothScrollRoutingTests.record(event, to: target.processID)")
          + "}\n")
    write("KeyboardDebounceTap.swift", "import ApplicationServices\nimport CoreGraphics\nimport Foundation\n"
          + "extension KeyboardDebounceTapTests.Service {\n"
          + declaration("Sources/Vorssaint/Services/KeyboardDebounce/KeyboardDebounceService.swift",
                        "    private func handle(type:").replace("private func", "func", 1)
          + "}\n")
    # Entire input/mute services retain their production control flow. Only
    # visibility, scheduling, defaults and HAL transport are replaced by fixtures.
    input_source = "Sources/Vorssaint/Services/Audio/AudioInputDeviceManager.swift"
    mute_source = "Sources/Vorssaint/Services/QuickTools/MicMuteService.swift"
    input_bodies = (declaration(input_source, "struct MixerInputDevice:")
                    + declaration(input_source, "final class AudioInputDeviceManager:")
                    + declaration(mute_source, "final class MicMuteService:"))
    input_bodies = (input_bodies.replace("fileprivate ", "")
                   .replace("private(set) ", "").replace("private ", "")
                   .replace("static let shared =", "static var shared ="))
    for operation in ("HasProperty", "IsPropertySettable", "GetPropertyDataSize",
                      "GetPropertyData", "SetPropertyData", "AddPropertyListener",
                      "RemovePropertyListener"):
        input_bodies = input_bodies.replace("AudioObject" + operation + "(", "HAL." + operation + "(")
    write("MixerInputVolume.swift", "import Foundation\nimport Combine\nimport CoreAudio\nimport AudioToolbox\n"
          + "extension MixerInputVolumeContract {\n" + input_bodies + "}\n")
    mixer = "Sources/Vorssaint/Services/Audio/AppVolumeMixer.swift"
    tap_scope = "private final class TapGainEngine:"
    tap_init = declaration(mixer, "    init?(objects:", scope=tap_scope)
    callback_start = "guard AudioDeviceCreateIOProcIDWithBlock(&ioProc, aggregateID, nil, { now, input, _, output, _ in\n"
    _, callback_found, callback_tail = tap_init.partition(callback_start)
    callback, callback_end, _ = callback_tail.partition("        }) == noErr else {")
    if not callback_found or not callback_end:
        raise ValueError("Expected the device mixer's audio callback")
    write("MixerRenderContinuity.swift", "import CoreAudio\nimport Foundation\n"
          + "extension MixerRenderContinuityTests.Renderer {\n"
          + declaration(mixer, "    private final class LimiterBox", scope=tap_scope)
            .replace("private final class", "final class", 1)
          + "func process(now: UnsafePointer<AudioTimeStamp>, input: UnsafePointer<AudioBufferList>, "
            "output: UnsafeMutablePointer<AudioBufferList>) {\n" + callback + "}\n}\n")
    write("MixerUniversalRouting.swift", "import CoreAudio\nimport Foundation\n"
          + "extension MixerUniversalRoutingContract {\n"
          + declaration(mixer, "struct MixerApp:") + declaration(mixer, "struct MixerHiddenApp:") + "}\n"
          + "extension MixerUniversalRoutingContract.Mixer {\n"
          + "".join(declaration(mixer, prefix).replace("private ", "", 1) for prefix in [
              "    private var universalOutputDeviceUID:",
              "    private static func processRows(", "    func setVolume(", "    func resetVolume(",
              "    private func persistVolume(",
              "    private static func applyingUniversalOutputRoute(",
              "    private static func coalescingAppsWithDuplicateIDs(",
              "    private static func runningAddress(",
              "    private static func storedVolume(", "    private static func storedRoute(",
              "    private func storedVolume(", "    private func storedRoute(",
              "    private func applyingCurrentVolumes(",
              "    private func savedCallAppVolumeEnabled(", "    func setCallAppVolumeControl(",
              "    private func appNeedsEngine(", "    private func rowMayBeTapped(",
              "    private func applyOutputRoute(", "    func setOutputDeviceUID(",
              "    func switchToNextSoundOutput(", "    func setUniversalOutputDeviceUID(",
              "    private func setDefaultOutputDeviceUID("])
          + "}\n")
    level_watch = declaration(mixer, "final class LevelCompensationWatch {").replace("private ", "")
    for operation in ("AddPropertyListener", "RemovePropertyListener"):
        level_watch = level_watch.replace("AudioObject" + operation + "(", "HAL." + operation + "(")
    write("MixerLevelCompensation.swift", "import CoreAudio\nimport Foundation\n"
          + "extension MixerLevelCompensationContract {\n" + level_watch + "}\n")
    configuration = declaration(mixer, "private final class MixerTapConfiguration {").replace("private ", "")
    for operation in ("AddPropertyListener", "RemovePropertyListener"):
        configuration = configuration.replace("AudioObject" + operation + "(", "HAL." + operation + "(")
    write("MixerTapConfiguration.swift", "import CoreAudio\nimport Foundation\n"
          + "extension MixerTapConfigurationTests {\n" + configuration + "}\n"
          + "extension MixerTapConfigurationTests.Recovery {\n"
          + declaration(mixer, "    private func retryInvalidatedEngine(for id:")
            .replace("private func", "func", 1)
          + declaration(mixer, "    private func configurationRepairDelay(for id:")
            .replace("private func", "func", 1)
          + "}\n")
    write("SoundOutputSwitch.swift", "import Foundation\n"
          + "extension SoundOutputSwitchContract {\nfinal class Mixer {\n"
          + "var outputDevices: [Device] = []\nvar currentOutputDeviceUID: String?\nvar switchedTo: [String] = []\n"
          + "func setUniversalOutputDeviceUID(_ uid: String) -> Bool { switchedTo.append(uid); return true }\n"
          + declaration(mixer, "    func switchToNextSoundOutput(") + "}\n}\n")
    write("MixerOutputAdjustment.swift", "import AudioToolbox\nimport Combine\nimport CoreAudio\nimport Foundation\n"
          + "extension MixerOutputAdjustmentContract {\nfinal class Mixer {\n"
          + declaration(mixer, "    enum OutputKeyResult:")
          + declaration(mixer, "    private struct OutputKeyWrite {")
          + declaration(mixer, "    private struct OutputAdjustment {")
          + declaration(mixer, "    private struct OutputStep {")
          + "private var queuedOutputSteps: [OutputStep] = []\nvar outputStepReadInFlight = false\nvar outputStepReadGeneration = 0\n"
          + "static func hasSettableOutputVolume(for device: AudioObjectID) -> Bool { true }\n"
          + "static func outputVolume(for device: AudioObjectID) -> Float32? {\n"
          + "Hardware.volumeReads += 1; if let read = Hardware.readVolume { return read() }; return Hardware.volume\n}\n"
          + "static func outputMuted(for device: AudioObjectID) -> Bool? {\n"
          + "Hardware.muteReads += 1; if let read = Hardware.readMute { return read() }; return Hardware.muted\n}\n"
          + "static func requiresQuantizedOutputKeys(for device: AudioObjectID, ifTransportUnknown: Bool = true) -> Bool { Hardware.requiresQuantizedKeys }\n"
          + "static func hasSettableMainOutputScalar(for device: AudioObjectID) -> Bool { Hardware.supportsScalarConversion }\n"
          + "static func hasSettableScalarOutput(for device: AudioObjectID, matching volume: Double) -> Bool { Hardware.supportsScalarConversion }\n"
          + "static func quantizedOutputVolume(_ volume: Double, for device: AudioObjectID) -> Double? {\n"
          + "let value = Float32(volume); Hardware.queries.append(value)\n"
          + "if let quantizes = Hardware.quantizes { return quantizes(value).map(Double.init) }; return Double(value)\n}\n"
          + "var systemOutputVolume: Double?\nvar systemOutputMuted: Bool?\n@Published var canToggleOutputMute = false\n"
          + declaration(mixer, "    @Published private(set) var currentOutputDeviceUID:")
            .replace("@Published private(set) var", "var", 1)
          + "private var volumeStepsNeedNativeKeys = false\n"
          + "private var coreAudioOutputVolume: Double? = nil { didSet { republishSystemOutput() } }\n"
          + "private var coreAudioOutputMuted: Bool? = nil { didSet { republishSystemOutput() } }\n"
          + "var monitorOutput: BrightnessSupport.MonitorSpeakerOutput? = nil { didSet { republishSystemOutput() } }\n"
          + "var outputIsMonitorSpeakers: Bool { monitorOutput != nil }\n"
          + "typealias BrightnessService = DisplaySpeakerVolumeTests.Service\n"
          + "private var outputControlDeviceID: AudioObjectID?\n"
          + declaration(mixer, "    private var outputControlListenerDevice:").replace("private var", "var", 1)
          + "var outputControlListenerAddresses: [AudioObjectPropertyAddress] = []\n"
          + "var outputControlRefreshGeneration = 0\nprivate var nativeKeyReadGeneration: Int?\n"
          + "var listenerInstalled = false\nvar acceptsControlListener: (AudioObjectPropertySelector) -> Bool = { _ in true }\n"
          + declaration(mixer, "    private static let outputVolumeSelectors:", closing="]")
          + "func addControlListener(_ device: AudioObjectID, _ address: UnsafePointer<AudioObjectPropertyAddress>,\n"
          + "                        _ callback: AudioObjectPropertyListenerProc, _ client: UnsafeMutableRawPointer?) -> OSStatus {\n"
          + "    acceptsControlListener(address.pointee.mSelector) ? noErr : -1\n}\n"
          + "func removeControlListener(_ device: AudioObjectID, _ address: UnsafePointer<AudioObjectPropertyAddress>,\n"
          + "                           _ callback: AudioObjectPropertyListenerProc, _ client: UnsafeMutableRawPointer?) {}\n"
          + "private var pendingOutputAdjustment: OutputAdjustment?\nprivate var outputWriteInFlight: OutputAdjustment?\n"
          + "let outputControlLock = NSLock()\nvar outputControlLifetime = UUID()\nvar outputKeyGeneration = 0\nvar nativeOutputKeyLifetime: UUID?\nlet halQueue = Queue()\n"
          + "var controlRefreshes: [AudioObjectID] = []\nvar listenerRefreshes = 0\n"
          + "static let outputControlListenerCallback: AudioObjectPropertyListenerProc = { _, _, _, _ in noErr }\n"
          + "var listenerClient: UnsafeMutableRawPointer? { nil }\n"
          + "static func defaultOutputDeviceID() -> AudioObjectID? { Hardware.device }\n"
          + "static func setOutputVolume(_ value: Float, for device: AudioObjectID, permitsFallback: Bool = true) -> Bool {\n"
          + "Hardware.writes.append(.init(device: device, volume: value, muted: nil))\n"
          + "if Hardware.succeeds { Hardware.volume = Hardware.accepts?(value) ?? value }\n"
          + "let after = Hardware.afterVolumeWrite; Hardware.afterVolumeWrite = nil; after?()\nreturn Hardware.succeeds\n}\n"
          + "static func setOutputScalarVolume(_ volume: Double, for device: AudioObjectID) -> Bool { Hardware.scalarWrites += 1; return setOutputVolume(Float32(volume), for: device) }\n"
          + "@discardableResult static func setOutputMuted(_ value: Bool, for device: AudioObjectID) -> Bool {\n"
          + "guard Hardware.muted != nil else { return false }\n"
          + "Hardware.writes.append(.init(device: device, volume: nil, muted: value)); if Hardware.succeeds { Hardware.muted = value }; return Hardware.succeeds\n}\n"
          + "func scheduleListenerRefresh() { listenerRefreshes += 1 }\n"
          + declaration(mixer, "    private func scheduleOutputControlRefresh(")
            .replace("guard listenerInstalled,", "controlRefreshes.append(device)\n        guard listenerInstalled,", 1)
          + declaration(mixer, "    private func subscribeToOutputControls(")
            .replace("guard AudioObjectHasProperty(device, &address) else { continue }", "")
            .replace("AudioObjectAddPropertyListener(", "addControlListener(")
          + declaration(mixer, "    private func removeOutputControlListeners(")
            .replace("AudioObjectRemovePropertyListener(", "removeControlListener(")
          + "func selectOutput(_ device: AudioObjectID?, volume: Double?, muted: Bool?, uid: String = UUID().uuidString) {\n"
          + "currentOutputDeviceUID = device == nil ? nil : uid\n"
          + "applyOutputControlSnapshot(device: device, nativeVolumeSteps: Self.volumeStepsNeedNativeKeys(for: device),\n"
          + "                           volume: volume, muted: muted)\n}\n"
          + "func readSnapshot(volume: Double?, muted: Bool?) { applyOutputControls(volume: volume, muted: muted) }\n"
          + "".join(declaration(mixer, prefix) for prefix in [
              "    func requestOutputAdjustment(", "    private func enqueueOutputAdjustment(",
              "    private func republishSystemOutput(", "    private func applyOutputControlSnapshot(",
              "    func requestOutputStep(", "    func requestOutputMuteToggle(",
              "    private func enqueueOutputKey(", "    private func readOutputForQueuedKeys(",
              "    private func settleQueuedOutputSteps(",
              "    private func applyQueuedOutputSteps(",
              "    private func isCurrentOutputKey(", "    private func finishOutputAdjustment(",
              "    private func confirmDirectOutputAdjustment(", "    private static func outputAdjustmentIsConfirmed(",
              "    private func beginOutputKeyAdjustment(", "    private func confirmOutputKeyAdjustment(",
              "    private func scheduleOutputKeyConfirmation(", "    private static func outputKeyVolumeTarget(",
              "    private static func volumeStepsNeedNativeKeys(", "    func prefersNativeOutputKey(",
              "    var currentOutputControlLifetime:", "    var currentOutputKeyGeneration:",
              "    func refreshNativeKeyLevelIfUnobserved(", "    private func cancelUnobservedNativeKeyRead(",
              "    private func readOutputControls(",
              "    private func isCurrentOutputAdjustment(", "    private var hasCurrentOutputAdjustment:",
              "    private func applyOutputControls(", "    private func drainOutputAdjustment(",
              "    static func setSystemOutputVolume("])
          + "}\n}\n"
          + "extension MixerOutputAdjustmentContract.Panel {\n"
          + declaration("Sources/Vorssaint/UI/MenuPanel/MixerSection.swift", "    private func setSystemOutputVolume(")
            .replace("private func", "func", 1)
          + "}\n")
    write("MixerHeadphonesDisconnect.swift", "import CoreAudio\nimport Foundation\n"
          + "extension MixerHeadphonesDisconnectContract.Mixer {\n"
          + "".join(declaration(mixer, prefix).replace("private ", "", 1) for prefix in [
              "    private struct LoweredOutput {", "    private struct LoweredOutputState {",
              "    private static func loweringOutputVolumeIfHeadphonesDisconnected(",
              "    private static func restoringLoweredOutputVolume("])
          + "}\n")
    write("MonitorVolumeRouting.swift", "import Foundation\nimport CoreGraphics\n"
          + "extension MonitorVolumeRoutingTests {\nfinal class Service: State {\n"
          + "".join(declaration("Sources/Vorssaint/Services/Audio/PreciseVolumeRollerService.swift", prefix)
                    .replace("private func", "func", 1) for prefix in [
                        "    private func routeMonitorVolume(", "    private func applyMonitorVolumeKey("])
          + "}\n}\n")
    mixer_section = "Sources/Vorssaint/UI/MenuPanel/MixerSection.swift"
    write("MixerPercentKey.swift", "import AppKit\nimport SwiftUI\nextension MixerPercentKeyTests {\nfinal class Coordinator: Fixture {\n"
          + "".join(declaration(mixer_section, prefix).replace("private func", "func", 1) for prefix in [
              "        private func startMonitoringEscape()", "        private func finish(",
              "        func controlTextDidEndEditing(", "        func control(_ control: NSControl,"])
          + "}\nfinal class Editor: EditorFixture {\n"
          + "".join(declaration(mixer_section, prefix).replace("private func", "func", 1) for prefix in [
              "    private func beginEditing()", "    private func commit() -> Bool"])
          + "}\n}\n")
    cleaner = "Sources/Vorssaint/Services/Cleaner/JunkCleaner.swift"
    write("CleanerEligibilityBodies.swift", "import Foundation\nextension CleanerEligibilityTests {\n"
          + declaration(cleaner, "    struct Item:")
          + declaration(cleaner, "    private static let leftoverRoots:", closing="]")
          + declaration(cleaner, "    private static func isDirectLeftoverRootChild(")
          + declaration(cleaner, "    private static func usesAppOwnersForLeftovers(")
          + declaration(cleaner, "    private static func hasLivingOwner(")
          + declaration(cleaner, "    private static func hasLivingLeftoverOwner(")
          + declaration(cleaner, "    private static func isXcodeRunning(")
          + declaration(cleaner, "    private static func orphanedLaunchPlistDetail(")
          + "".join(declaration(cleaner, "    private static func " + name)
                    .replace("private static func", "static func", 1)
                    for name in ["scanLeftovers(", "appendLeftovers(", "scanCaches(", "scanLogs(",
                                 "scanOrphanedLaunchPlists(", "scanDeveloperJunk(",
                                 "directorySize(", "fileSize(", "sorted(",
                                 "scanScreenshots(", "isScreenCapture(", "extendedAttribute(",
                                 "installedAudioPluginBundleIDs(", "cachedAppLookup("])
          + declaration(cleaner, "    private static func leftoverOwner(")
          + declaration(cleaner, "    private static func containerOwner(")
          + declaration(cleaner, "    private static func mayRemove(")
          + "static func owner(_ url: URL, metadata: Bool = false) -> String? {\n"
          + "leftoverOwner(entry: url.lastPathComponent, url: url, usesContainerMetadata: metadata)\n}\n"
          + "static func canRemove(_ item: Item, installed: @autoclosure () -> Set<String> = [], audioPluginIDs: Set<String> = []) -> Bool {\n"
          + "mayRemove(item, installedApps: installed, audioPluginIDs: audioPluginIDs)\n}\n}\n")
    write("CleanerScanFlow.swift", "import Foundation\nextension CleanerScanFlowTests {\n"
          + declaration(cleaner, "    enum Phase:")
          + "final class Scanner: ScannerState {\ntypealias FileManager = FixtureTrash\nstatic let shared = Scanner()\n"
          + declaration(cleaner, "    private static func cachedAppLookup(")
          + declaration(cleaner, "    private static func removalCheck(")
          + "".join(declaration(cleaner, prefix) for prefix in [
              "    func reset()", "    func endHostedSession()", "    func cancelHostedScan(",
              "    func scan(", "    func cleanSelected(",
              "    func setInclude(_ include: Bool, for id:"])
          + "}\nfinal class Schedule: ScheduleState {\ntypealias JunkCleaner = Scanner\n"
          + declaration("Sources/Vorssaint/Services/Cleaner/CleanerScheduler.swift",
                        "    private func runAutomaticCleanup()")
            .replace("private func", "func", 1)
            .replace(".receive(on: DispatchQueue.main)\n            .sink {", ".sinkOnQueue {", 1)
          + "}\n}\n")

    super_key = "Sources/Vorssaint/Services/SuperKey/SuperKeyService.swift"
    write("SuperKeyTap.swift", "import AppKit\nimport Carbon.HIToolbox\nimport CoreGraphics\nimport Foundation\n"
          + declaration(super_key, "enum SuperKeyMappingResult:")
          + "extension SuperKeyTapContract.State {\n"
          + declaration(super_key, "    var keyboardTapForRecording:")
            .replace("CGEvent.tapIsEnabled(tap: keyboard)", "CFMachPortIsValid(keyboard)")
          + "}\nextension SuperKeyTapContract {\nfinal class SuperKeyService: State {\n"
          + declaration(super_key, "    private func stop(synchronously:")
            .replace("private func", "func", 1).replace("CGEvent.tapEnable(", "Tap.enable(")
          + declaration(super_key, "    private func applyMapping(")
            .replace("private func", "func", 1).replace("UserDefaults.standard", "self.defaults")
          + declaration(super_key, "    private func performMapping(")
            .replace("private func", "func", 1).replace("Shell.run(", "runHidutil(")
            .replace("UserDefaults.standard", "defaults").replace("SuperKeyMappingGuard.start(", "MappingGuard.start(")
          + "".join(declaration(super_key, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func runEventTap()", "    private func tapDidStart(",
                                   "    private func setMappingFailure(",
                                   "    private func confirmMapping(", "    private func mappingDidFinish(",
                                   "    private func waitForKeyboard(", "    private func cancelKeyboardWait()",
                                   "    private func handle(", "    private static func classify(",
                                   "    private func repairMappingIfStale(", "    private func clearUnmappedCapsLock(",
                                   "    private func performSoloAction(", "    private func toggleCapsLock(",
                                   "    private func finishStart()",
                                   "    private func stopSystemAndDeviceObservation()",
                                   "    private func handleSystemWakeOrUnlock()",
                                   "    private func ensureTapsEnabledAfterIdle()",
                                   "    private func scheduleMappingReapply(",
                                   "    private func scheduleMappingReapplyStep(",
                                   "    private func cancelMappingReapply()"])
            .replace("CGEvent.tapCreate(", "Tap.create(")
            .replace("CGEvent.tapIsEnabled(", "Tap.isEnabled(").replace("CGEvent.tapEnable(", "Tap.enable(")
          + "}\nfinal class ShortcutRecordingTap: RecordingState {\n"
          + "".join(declaration("Sources/Vorssaint/Services/ShortcutRecordingTap.swift", prefix)
                    .replace("private static func", "static func", 1)
                    for prefix in ["    static func begin(", "    static func resetSuperKey()", "    private static func handle("])
            .replace("MainHandledTap.create(", "Tap.create(")
          + "}\n}\n")

    # The recording tap's drain, verbatim, against a stub state: no tap, no
    # keyboard and no run loop. Only the environment the bodies touch changes;
    # the drain logic itself — held-key routing, generation guards, settling — is read
    # from production on every build.
    tap = "Sources/Vorssaint/Services/ShortcutRecordingTap.swift"
    # Avoid a #fileID collision with the production path in #sourceLocation.
    (OUTPUT / "ShortcutRecordingTap.swift").unlink(missing_ok=True)
    write("ShortcutRecordingTapContract.swift", "import ApplicationServices\nimport Carbon.HIToolbox\n"
          + "import CoreGraphics\nimport Foundation\n"
          + "enum ShortcutRecordingTapContract {\n"
          + "final class SuperKeyStub {\n"
          + "    static var isEngaged = false\n"
          + "    static let shared = SuperKeyStub()\n"
          + "    var modifiers = GlobalShortcutModifiers()\n"
          + "    var keyboardTapForRecording: CFMachPort? { nil }\n"
          + "}\n"
          + "final class Host {\n"
          + "    var tapIsAlive = true\n"
          + "    var sessionIsActive = true\n"
          + "    var heldKeyCode: Int64?\n"
          + "    var drainingKeyCode: Int64?\n"
          + "    var drainGeneration = 0\n"
          + "    var drainWatchdog: DispatchWorkItem?\n"
          + "    var tap: CFMachPort?\n"
          + "    var runLoopSource: CFRunLoopSource?\n"
          + "    var handler: ((Int64, GlobalShortcutModifiers, CGEventFlags) -> Void)?\n"
          + "    var superState = SuperKeySupport.State()\n"
          + "    var superKeyTap: CFMachPort?\n"
          + "    var watchdogArms = 0\n"
          + "    var tearDownCalls = 0\n"
          + "    var captureEndCalls = 0\n"
          + "    func armDrainWatchdog() { watchdogArms += 1 }\n"
          + "    func captureEnd() { captureEndCalls += 1 }\n"
          + declaration(tap, "    private static var drainIsSettled: Bool {")
            .replace("    private static var", "    var", 1)
          + declaration(tap, "    private static func tearDown() {")
            .replace("    private static func", "    func", 1)
            .replace("        drainWatchdog = nil",
                     "        drainWatchdog = nil\n        tearDownCalls += 1", 1)
          + declaration(tap, "    static func end() {")
            .replace("    static func", "    func", 1)
            .replace("guard tap != nil else { return }", "guard tapIsAlive else { return }", 1)
          + declaration(tap, "    private static func applyKeyboardSnapshot(keyIsDown: [Int64: Bool],")
            .replace("    private static func", "    func", 1)
            .replace("guard tap != nil else { return }", "guard tapIsAlive else { return }", 1)
          + declaration(tap, "    private static func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {")
            .replace("    private static func", "    func", 1)
            .replace("SessionActivity.shared.isActive", "sessionIsActive", 1)
            .replace("ShortcutCapture.end()", "captureEnd()", 1)
            .replace("DispatchQueue.main.async { tearDown(); captureEnd() }",
                     "DispatchQueue.main.async { self.tearDown(); self.captureEnd() }", 1)
            .replace("SuperKeyService", "SuperKeyStub")
          + "}\n}\n")

    write("CleanerLastRun.swift", "import Foundation\nextension CleanerLastRunContract {\n"
          + "final class Scheduler: SchedulerState {\n"
          + declaration("Sources/Vorssaint/Services/Cleaner/CleanerScheduler.swift", "    private func finishRun(")
            .replace("private func", "func", 1)
          + "}\nfinal class Card: CardState {\n"
          + declaration("Sources/Vorssaint/UI/Cleaner/CleanerView.swift", "    private var lastRunLine:")
            .replace("private var", "var", 1)
          + "}\n}\n")

    updates = "Sources/Vorssaint/Services/AppUpdates/AppUpdatesService.swift"
    write("AppUpdateHandoff.swift", "import Foundation\nextension AppUpdateHandoffTests {\n"
          + "final class Service: State {\n"
          + "".join(declaration(updates, prefix).replace("private func", "func", 1)
                    for prefix in ["    var updateHandoffPending:", "    private func handOff(",
                                   "    func applicationBecameActive()", "    func consumeUpdateHandoffReturn()"])
          + "}\n}\n")
    loader = "Sources/Vorssaint/Services/AppUpdates/AppUpdateFeedLoader.swift"
    # Only the network configuration, clock and declaration visibility change.
    # The loader, batch loop, catalog matching and fallback resolution stay verbatim.
    write("AppUpdates.swift", "import Foundation\nimport Darwin\nextension AppUpdatesContract {\n"
          + declaration(loader, "final class AppUpdateFeedLoader:")
          + "final class Service {\nlet workQueue = DispatchQueue(label: \"app-updates.contract\")\n"
          + "let clock = Clock()\nstatic let ownPackageTokens: Set<String> = [\"vorssaint\", \"vorssaint@beta\", \"vorssaint-beta\"]\n"
          + "static let onlineCatalogCacheLifetime: TimeInterval = 60 * 60\n"
          + "var onlineCatalogCache: (loadedAt: Foundation.Date, entries: [AppUpdatesSupport.CatalogEntry])?\n"
          + "lazy var catalogSession = URLSession(configuration: URLSessionConfiguration.ephemeral)\n"
          + declaration(updates, "    private struct SourceResult {").replace("private struct", "struct", 1)
          + declaration(updates, "    private func publisherFindings(").replace("private func", "func", 1).replace("Date()", "self.clock.now()")
          + declaration(updates, "    private func onlineCatalogFindings(").replace("private func", "func", 1).replace("Date()", "self.clock.now()")
          + declaration(updates, "    private func onlineResult(").replace("private func", "func", 1)
          + "}\n}\n")
    # Rule mutations and completion stay verbatim; only declaration visibility changes.
    write("AppUpdateRules.swift", "import CoreServices\nimport Foundation\nextension AppUpdateRulesContract {\n"
          + "final class Service: State {\n"
          + "".join(declaration(updates, prefix).replace("private func", "func", 1)
                    .replace("private static func scannedApp(", "static func scannedApp(", 1)
                    for prefix in ["    func skipVersion(", "    func excludeApp(", "    func addExclusion(",
                                   "    private func setRule(", "    private func storeRule(",
                                   "    func removeRule(",
                                   "    private func saveRules(", "    private func reloadRules(",
                                   "    private func applyRules(", "    private func finishCheck(",
                                   "    private static func announcedIDs(", "    private static func saveAnnouncedIDs(",
                                   "    private static func scannedApp(", "    private static func isOwnBundle("])
          + "}\n}\n")
    usage = "Sources/Vorssaint/Services/SystemMonitor/ProcessUsageService.swift"
    write("ProcessForceQuit.swift", "import Darwin\nimport Foundation\n"
          + "extension ProcessForceQuitTests {\n"
          + declaration(usage, "struct ProcessUsage:")
          + "final class Service {\nprivate let maximumCachedRows = 60\n"
          + declaration(usage, "    func canForceQuit(")
          + declaration(usage, "    private static func executableName(")
          + declaration(usage, "    private func withForceQuitIdentity(").replace("private func", "func", 1)
          + declaration(usage, "    private static func processExisted(")
          + declaration(usage, "    private func groupedByApp(").replace("private func", "func", 1)
          + declaration(usage, "    private func groupedNetworkByApp(").replace("private func", "func", 1)
          + "}\n}\n")
    write("QuickTogglesAlert.swift", "import AppKit\nextension QuickTogglesAlertTests {\nfinal class Host: Fixture {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/QuickTogglesService.swift", "    func emptyTrash()")
          + "}\n}\n")
    quit_panel = "Sources/Vorssaint/Services/QuickTools/QuitAppsPanelController.swift"
    quit_service = "Sources/Vorssaint/Services/QuickTools/QuickTogglesService.swift"
    write("QuitAppsRuntime.swift", "import AppKit\nimport Carbon.HIToolbox\nimport Combine\nimport SwiftUI\n"
          + "extension QuitAppsRuntimeTests {\n"
          + declaration(quit_panel, "final class QuitAppsPanelController {")
              .replace("private ", "")
          + declaration(quit_panel, "final class QuitAppsModel:")
          + declaration(quit_panel, "private struct QuitAppsView:").replace("private struct", "struct", 1)
          + declaration(quit_panel, "private struct QuitAppsRowView:").replace("private struct", "struct", 1)
          + "final class QuickTogglesService: ServiceState {\nstatic let shared = QuickTogglesService()\n"
          + "".join(declaration(quit_service, prefix)
                    for prefix in ["    func showQuitApps(", "    func quitAllApps(", "    func quitApp(",
                                   "    private static func candidate(", "    func frontmostAppPID()"])
          + "}\nfinal class AppDelegate {\nvar panelActivationSource: NSRunningApplication?\n"
          + declaration("Sources/Vorssaint/App/AppDelegate.swift", "    var panelActivationSourcePID:")
          + "}\nstruct Editor {\n"
          + availability_declaration("Sources/Vorssaint/UI/Settings/RadialMenuSettings.swift",
                                     "    private var availableQuickToggles:").replace("private var", "var", 1)
          + "}\n}\n")
    write("OverlayPanelDeclaration.swift", "import AppKit\n"
          + declaration("Sources/Vorssaint/UI/OverlayPanel.swift", "class OverlayPanel:"))
    shelf = "Sources/Vorssaint/Services/Shelf/ShelfService.swift"
    shelf_tiles = "Sources/Vorssaint/UI/Shelf/ShelfTilesView.swift"
    write("ShelfDragCompletion.swift", "import AppKit\n\nextension ShelfDragCompletionContract {\n"
          + "final class Service {\nstatic var shared = Service()\n"
          + declaration(shelf, "    struct Item:")
          + "var items: [Item] = []\nvar selection: Set<UUID> = []\n"
          + "var activeInternalDragIDs: [UUID] = []\nvar internalDragHoldsPackageContent = false\n"
          + "static let fileResolutionQueue = DispatchQueue(label: \"shelf-file-resolution-test\")\n"
          + "static let menuPreparationQueue = DispatchQueue(label: \"shelf-menu-preparation-test\")\n"
          + "var pendingFileActions = ShelfActionFlights<ShelfActionRequest>()\n"
          + "var firstFileClick: (file: ShelfFileResolution.Candidate, origin: ShelfActionOrigin)?\n"
          + "var menuRequests = ShelfContextMenuRequests<ShelfActionRequest, NSEvent>()\n"
          + "var menuResolution: ShelfFileResolution.Cancellation?\nvar menuApplications: DispatchWorkItem?\n"
          + "func noteInteraction() {}\n"
          + "weak var internalDragWindow: NSWindow?\nvar internalDragWasMerged = false\n"
          + "var panel: NSWindow?\nvar dockedPanel: NSWindow?\n"
          + "var isPinned = false\nvar isVisible = false\nvar dockedVisible = false\n"
          + "var removed: [UUID] = []\nvar protectedIDs: Set<UUID> = []\n"
          + "var floatingClosures = 0\nvar dockedClosures = 0\n"
          + "func beginInteraction() {}\nfunc endInteraction() {}\n"
          + "var selectionAnchor: UUID?\nvar expandedBatches: Set<UUID> = []\n"
          + "var visibleItems: [Item] { visibleItems(in: items) }\n"
          + "func removeItems(_ ids: [UUID]) { removed += ids }\n"
          + "var replacements: [Item] = []\nfunc replaceItem(_ item: Item) { replacements.append(item) }\n"
          + "func hide() { floatingClosures += 1; isVisible = false }\n"
          + "func collapseDocked() { dockedClosures += 1; dockedVisible = false }\n"
          + "".join(declaration(shelf, prefix) for prefix in [
              "    func toggleSelection(", "    func extendSelection(", "    private func visibleItems(in",
              "    func toggleBatchExpansion(", "    private func allIDs(in",
              "    func selectedItems()", "    private func selectedItems(in",
              "    func dragItems(for items:", "    private func appendDragLeaves(",
              "    private func item(withID id: UUID)", "    private func item(withID id: UUID,",
              "    func dragItemsForTile(", "    struct PreparedDrag", "    func prepareDrag(",
              "    private static func readDragFiles(", "    func finishPreparingDrag(",
              "    func resolveFileForOpening(", "    func resolveActionFiles(",
              "    private var selectionOrEverything:", "    private func retireMissing(",
              "    private static func actionLeaves(", "    func resolveTileMenu(", "    private func applyHealedFiles(",
              "    private static func resolvedBookmarkPath(",
              "    private static func resolutionCandidates(", "    private static func applying(",
              "    func pasteboardWriter(",
              "    func sourceOperationMask("])
          + declaration(shelf, "    private static func persistedItem(").replace("private static", "static", 1)
          + declaration(shelf, "    func beginInternalDrag(")
          + declaration(shelf, "    func finishInternalDrag(")
          + declaration(shelf, "    func completeInternalDrag(")
          + "}\nenum ShelfTilesView {\n"
          + "static let tileSize = NSSize(width: 78, height: 88), spacing: CGFloat = 10, inset: CGFloat = 4\n"
          + "final class FlippedView: NSView { var sideways = false }\n"
          + declaration(shelf_tiles, "    final class Coordinator")
          + declaration(shelf_tiles, "    private static func revealIfNeeded(")
          + declaration(shelf_tiles, "    static func rebuildTiles(")
          + "}\nfinal class Tile: TileState {\n"
          + declaration(shelf_tiles, "    fileprivate func updateContent(")
          + declaration(shelf_tiles, "    override func mouseDown(", scope="final class ShelfTileView:")
              .replace("override func", "func", 1)
          + declaration(shelf_tiles, "    override func mouseDragged(").replace("override func", "func", 1)
          + declaration(shelf_tiles, "    override func mouseUp(").replace("override func", "func", 1)
          + declaration(shelf_tiles, "    @objc private func openFiles()")
              .replace("@objc private func", "func", 1)
          + declaration(shelf_tiles, "    private func cancelDragPreparation(")
              .replace("private func", "func", 1)
          + declaration(shelf_tiles, "    private func beginItemDrag(")
              .replace("private func", "func", 1)
          + "}\n}\nextension ShelfDragCompletionContract.TileState {\n"
          + declaration(shelf_tiles, "    private func buildSubviews(").replace("private func", "func", 1)
          + declaration(shelf_tiles, "    private func updateIcon(").replace("private func", "func", 1)
          + declaration(shelf_tiles, "    private func addStackBackplates(")
          + "}\n")
    recorder = "Sources/Vorssaint/Services/Recorder/RecorderEditorController.swift"
    write("RecorderZoomAiming.swift", "import Foundation\nimport Combine\n"
          + "extension RecorderZoomAimingTests {\nfinal class Model: State {\n"
          + declaration(recorder, "    @Published var document:").replace("@Published var", "override var", 1)
          + declaration(recorder, "    @Published var selectedZoomID:")
          + "".join(declaration(recorder, prefix) for prefix in [
              "    private func documentDidChange(", "    func undo()", "    func redo()",
              "    private func apply(_ next:", "    func zoom(_ id:",
              "    func beginAiming(", "    func endAiming(", "    func aim(",
              "    func setSelectedZoomFocus(", "    private func applyDuringInteraction(",
              "    func beginPickingBlurArea(", "    func endPickingBlurArea("])
          + "}\n}\n")
    scratchpad_service = "Sources/Vorssaint/Services/QuickTools/ScratchpadService.swift"
    scratchpad_reading = "Sources/Vorssaint/UI/Scratchpad/ScratchpadView.swift"
    update = "Sources/Vorssaint/Services/Update/UpdateService.swift"
    write("UpdateAdminInstall.swift", "import Foundation\n\nextension UpdateAdminInstallContract {\n"
          + "final class Service: Fixture {\n"
          + declaration(update, "    private func launchAdminInstaller(").replace("private ", "", 1)
          + "}\n}\n")
    write("ShortcutsExpansion.swift", "import SwiftUI\n\nextension FeatureCatalogTests {\n"
          + "final class Expansion { var features: [FeatureGroup: Set<AppFeature>] = [:] }\n"
          + "struct ShortcutsPage {\nlet state: Expansion\n"
          + "var expandedFeatures: [FeatureGroup: Set<AppFeature>] { get { state.features } nonmutating set { state.features = newValue } }\n"
          + declaration("Sources/Vorssaint/UI/Settings/ShortcutsSettings.swift", "    private func expansionBinding(").replace("private func", "func", 1)
          + "}\n}\n")
    media_workspace = "Sources/Vorssaint/UI/Media/MediaWorkspaceView.swift"
    menu_panel = "Sources/Vorssaint/UI/MenuPanel/MenuPanelView.swift"
    write("MediaWorkspaceLayout.swift", "import AppKit\nimport SwiftUI\nimport UniformTypeIdentifiers\n"
          + declaration(menu_panel, "private struct OverlayScrollView<")
          + declaration(menu_panel, "private final class HeightReportingHostingView<")
          + "extension MediaWorkspaceLayoutTests {\n"
          + "struct Workspace: View {\nlet compact = true\n@ObservedObject var fixture: Fixture\n"
          + "var onContentHeightChange: ((CGFloat) -> Void)? = nil\n"
          + "var scrollsContent = true\n"
          + "var header: some View { Color.clear.frame(height: 22) }\n"
          + "var toolPicker: some View { Color.clear.frame(height: 24).background(PickerMarker(fixture: fixture)) }\n"
          + "var content: some View { Color.clear.frame(height: fixture.height) }\n"
          + "var body: some View { layout }\n"
          + declaration(media_workspace, "    @ViewBuilder private var layout:")
          + declaration(media_workspace, "    private var workspaceContent:")
          # Exercise the menu's real native scroll host, height reporting and
          # sizing rule together; only its controls and chrome are fixtures.
          + "}\nstruct FloatingPanel: View {\n@ObservedObject var fixture: Fixture\n"
          + "@ObservedObject var budget: PanelBudget\n@State private var navigableContentHeight: CGFloat = 0\n"
          + "let navigableChromeHeight: CGFloat = 180\nlet estimatedNavigableContentHeight: CGFloat = 500\n"
          + "var maxHeight: CGFloat { budget.height + navigableChromeHeight }\n"
          + "var body: some View {\nOverlayScrollView(measuredHeight: $navigableContentHeight) {\n"
          + "VStack(spacing: 8) {\nColor.clear.frame(height: 24)\n"
          + "Workspace(fixture: fixture, onContentHeightChange: nil, scrollsContent: false)\n"
          + "}.frame(width: 308)\n}.frame(width: 308, height: navigableScrollHeight)\n}\n"
          + declaration(menu_panel, "    private var navigableScrollHeight:")
          + "}\nstruct Input: View {\nlet acceptsDirectDrops: Bool\nvar fixture = DropFixture()\n@State var isDropTargeted = false\n"
          + "var inputSelector: some View { Color.clear.frame(width: 300, height: 70) }\n"
          + "var workspace: DropFixture { fixture }\nvar media: DropFixture { fixture }\n"
          + "var selectedTool: MediaTool { fixture.tool }\nvar isRunning: Bool { fixture.running }\n"
          + "var inputURLs: [URL] { fixture.inputs }\n"
          + "var inputURL: URL? { inputURLs.first }\nfunc applyMediaDefaults(for url: URL?, tool: MediaTool) {}\n"
          + "func applyInputs(_ urls: [URL], for tool: MediaTool) { fixture.tool = tool; fixture.inputs = urls }\n"
          + declaration(media_workspace, "    private func changeTool(").replace("private func", "func", 1)
          + declaration(media_workspace, "    private func setInputs(").replace("private func", "func", 1)
          + declaration(media_workspace, "    private func acceptDrop(").replace("private func", "func", 1)
          + "var body: some View { inputDropTarget }\n"
          + declaration(media_workspace, "    @ViewBuilder private var inputDropTarget:")
          + "}\nstruct ToolPicker {\nlet fixture: Selection\nvar onToolChange: (() -> Void)? = nil\n"
          + "var selectedTool: MediaTool { get { fixture.tool } nonmutating set { fixture.tool = newValue } }\n"
          + declaration(media_workspace, "    private var selectedToolBinding:").replace("private var", "var", 1)
          + "}\n}\n")
    write("MediaDialogHost.swift", "import AppKit\n\nextension MediaDialogHostContract {\nstruct Dialogs {\n"
          + "let workspace: DialogState\nvar selectedTool: MediaTool { workspace.tool }\n"
          + "var inputURLs: [URL] { workspace.inputs }\nvar isRunning: Bool { workspace.running }\n"
          + "static var panelModalActive = false\n"
          + declaration(media_workspace, "    private func pickFile(").replace("private func", "func", 1)
          + declaration(media_workspace, "    private static func runPanelModal(").replace("private static", "static", 1)
          + "}\n}\n")
    write("RecorderExportChip.swift", "import AppKit\nimport SwiftUI\n\nextension RecorderExportChipTests {\n"
          + "struct Chip: View {\n@ObservedObject var model: Model\nlet strings = Strings()\n"
          + "var exportProgressLabel: String { strings.exportingLabel }\n"
          + "var body: some View { exportProgressChip }\n"
          + declaration("Sources/Vorssaint/UI/Recorder/RecorderEditorView.swift", "    private var exportProgressChip:")
          + "}\n}\n")
    switcher = "Sources/Vorssaint/UI/Switcher/SwitcherView.swift"
    switcher_service = "Sources/Vorssaint/Services/Switcher/AppSwitcher.swift"
    # Exercise the input and close paths themselves, with only OS effects,
    # layout and scheduling supplied by the fixture. No app windows are shown.
    click_bodies = re.findall(
        r"(?:onCommit|onSelect): \{\n(\s+switcher\.select\(index: (?:index|entry\.offset)\)\n"
        r"\s+switcher\.commitSession\(\)\n)\s*\}", (ROOT / switcher).read_text())
    click_names = ["clickCard", "clickPreview", "clickTitle", "clickAppIcon", "clickWindowIcon"]
    if len(click_bodies) != len(click_names):
        raise ValueError("Expected all five switcher click callbacks")
    # Keep the real failure and publication paths on either side of port creation.
    worker = declaration(switcher_service, "    private func runEventTap()")
    registration = "userInfo: Unmanaged.passUnretained(self).toOpaque()\n            ) else {\n"
    source_created = "let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)\n"
    attach_source = "            CFRunLoopAddSource("
    if any(worker.count(anchor) != 1 for anchor in (registration, source_created, attach_source)):
        raise ValueError("Expected one switcher tap publication before the run loop starts")
    publish_tap = worker.split(registration)[1].split(attach_source)[0]
    write("SwitcherHoverSelection.swift", "import AppKit\nimport Combine\n"
          + "extension SwitcherHoverSelectionTests {\n"
          + declaration(switcher_service, "private struct SwitcherSourceContext").replace("private struct", "struct", 1)
          + declaration(switcher_service, "    private enum KeyCode {").replace("private enum", "enum", 1)
          + "final class Service: Fixture, ObservableObject {\n"
          + declaration(switcher_service, "    private struct SessionOrigin {")
          + "private var sessionOrigin: SessionOrigin?\n"
          + "override init() {\nsuper.init()\n"
          + declaration(switcher_service, "        windowInventory.onReady = {")
          + "}\n"
          + declaration(switcher_service, "    @Published private(set) var selectedIndex").replace("private(set) ", "", 1)
          + declaration(switcher_service, "    private func beginPendingSession(").replace("private func", "func", 1)
              .replace("CGEventSource.flagsState(.combinedSessionState)", "replayModifiers")
              .replace("AXIsProcessTrusted()", "true")
          + declaration(switcher_service, "    private func resumeWindowSelection(")
          + declaration(switcher_service, "    private func isPendingStart(")
          + declaration(switcher_service, "    private func usesIndividualWindows(")
              .replace("UserDefaults.standard", "SwitcherRememberedSelectionTests.Preferences.standard")
          + declaration(switcher_service, "    private func readFrontAppWindows(")
              .replace("WindowEnumerator.", "FrontAppEnumerator.")
              .replace("UserDefaults.standard.bool(forKey: DefaultsKey.switcherCurrentSpaceOnly)", "self.currentSpaceOnly")
              .replace("ProcessInfo.processInfo.systemUptime", "Queue.time")
          + declaration(switcher_service, "    private func finishPendingSession(").replace("private func", "func", 1)
              .replace("CGEventSource.flagsState(.combinedSessionState)", "replayModifiers")
          + declaration(switcher_service, "    private func routeSecureInputHotKey(").replace("private func", "func", 1)
              .replace("CFRunLoopPerformBlock(", "performCarbonBlock(").replace("CFRunLoopWakeUp(runLoop)", "")
          + declaration(switcher_service, "    private func route(type:").replace("private func", "func", 1)
              .replace("CGEvent.tapEnable(", "Tap.enable(")
              .replace("CFMachPortIsValid(", "Tap.isValid(")
              .replace("self.syncWithPreferences()", "self.recordTapRecoveryPreferenceSync()")
          + declaration(switcher_service, "    private func verdictFromMain(").replace("private func", "func", 1)
              .replace("MainThreadGate.mainQueue.run", "DispatchQueue.main.run")
          + declaration(switcher_service, "    private var isTapLive:").replace("private var", "var", 1)
              .replace("CFMachPortIsValid(", "Tap.isValid(").replace("CGEvent.tapIsEnabled(", "Tap.isEnabled(")
          + declaration(switcher_service, "    private func removeTap(").replace("private func", "func", 1)
              .replace("CGEvent.tapEnable(", "Tap.enable(")
          + "func runEventTap() {\nguard let tap = createPort() else {\n"
          + publish_tap.replace(source_created, "let source: CFRunLoopSource? = nil\n")
          + "tap.enabled = true\nstartedTaps += 1\n}\n"
          + "".join(declaration(switcher_service, prefix).replace("private ", "", 1)
                    for prefix in ["    private func handle(type:", "    private func handleKeyDown(",
                                   "    private func installTap(", "    private func finishEventTapThread(", "    func suspend(",
                                   "    private func claimPendingKey(", "    private func setYieldsToExclusiveFullscreen(",
                                   "    private func secureInputChanged(",
                                   "    private func initialSelectionIndex(", "    private func discardPendingSessionStart(",
                                   "    private func invalidateSecureInputReplays(", "    private func releaseSecureInputActionsIfIdle(",
                                   "    private func applyNativeHotkeySuppressionIfTapLive(",
                                   "    var keyboardInputOwnership:", "    var scrollNavigationActive:",
                                   "    func select(index:", "    func hoverSelect(index:",
                                   "    func hoverSelectEnded(", "    func hoverSelectIconRow(index:",
                                   "    func hoverSelectIconRowEnded(", "    private var selectedItemID:",
                                   "    private func handleShiftBackNavigation(", "    private func consumesShiftBackChordTab(",
                                   "    private func advanceSelection(", "    private func advanceAppSelection(",
                                   "    private func advanceWindowInSelectedApp(", "    private func moveSelection(",
                                   "    private func moveIconRowSelection(", "    private func printableSearchText(",
                                   "    private func sanitizedSearchInput(", "    private func appendSearchText(",
                                   "    private func removeLastSearchCharacter(", "    private func applySearchFilter(",
                                   "    private func updateSessionTitles(",
                                   "    private func pinSearch(", "    func closeWindow(",
                                   "    private func closeSelectedWindow(", "    private func finishClosingWindow(",
                                   "    private func applyClosedWindowRemoval(", "    private func finishTrackingClose(",
                                   "    func commitSession(", "    private func resumePendingCommitAfterClose(",
                                   "    private func cancelSession(", "    private func endSession(",
                                   "    private func refreshSessionPreviews(", "    private func enqueuePreviewUpdate(",
                                   "    private func cancelSessionPreviews(", "    func syncWithPreferences(",
                                   "    private static var allWindowsShortcut:",
                                   "    private func dismissForClickOutsidePanel(", "    private var iconRowItemCount:",
                                   "    private func iconRowIndex(", "    private func selectionIndex(forIconRowIndex",
                                   "    private func revealSelectedIconInVisibleRow(", "    private func beginIconRowEdgeHoverIfNeeded(",
                                   "    private func stepIconRowFromEdgeHover(", "    private func cancelIconRowEdgeHover("])
          + "".join("func " + name + "(index: Int) {\n"
                    + body.replace("switcher.", "self.").replace("entry.offset", "index") + "}\n"
                    for name, body in zip(click_names, click_bodies))
          + "}\n"
          + "".join("struct " + name + " {\nlet window: SwitcherItem\nvar minimalPreviews = false\nvar isHovering = false\n"
                    + declaration(switcher, "    private var showsCloseButton:", scope=scope).replace("private ", "", 1)
                    + "}\n" for name, scope in [
                        ("Card", "private struct WindowCard: View {"),
                        ("Preview", "private struct SwitcherWindowPreviewTile: View {")])
          + "}\n")
    write("SwitcherAllWindows.swift", "import AppKit\n"
          + "extension SwitcherAllWindowsTests.Model {\n"
          + "".join(declaration(switcher_service, prefix).replace("private ", "", 1)
                    for prefix in ["    private func initialSelectionIndex(",
                                   "    private func advanceSelection(",
                                   "    private func advanceAppSelection(",
                                   "    private func advanceWindowInSelectedApp("])
          + "}\n")
    write("SwitcherScroll.swift", "import AppKit\nimport SwiftUI\n"
          + "extension SwitcherScrollContract {\nstruct Strip: View {\n"
          + "@ObservedObject var switcher: Model\n"
          + "var instantSelection = false\n"
          + "var iconRowContentWidth: CGFloat { switcher.iconRowLayout.contentWidth(simpleMode: true, windowRow: false) }\n"
          + "var body: some View {\nif selectedWindow != nil {\nlet appWindows = selectedAppWindows\n"
          + "if switcher.simple {\nGroup {\n"
          + declaration(switcher, "                ScrollViewReader { proxy in")
          + "}\n.frame(width: iconRowContentWidth - 2 * SwitcherIconRowLayout.simpleTitlePanelPadding, "
          + "height: 25 * SwitcherIconRowLayout.scale)\n} else {\n"
          + declaration(switcher, "                    ScrollViewReader { proxy in")
          + "}\n}\n}\n"
          + declaration(switcher, "    private var selectedWindow:")
          + declaration(switcher, "    private var selectedAppWindows:")
          + declaration(switcher, "    private func revealSelection(")
          + "}\n}\nextension SwitcherScrollContract.Model {\n"
          + "func search(_ query: String) { searchQuery = query; applySearchFilter(preferredItemID: selectedItemID) }\n"
          + declaration(switcher_service, "    private var selectedItemID:")
          + declaration(switcher_service, "    private func applySearchFilter(")
          + "}\n")
    write("SwitcherSearchLayout.swift", "import AppKit\nimport SwiftUI\n"
          + "extension SwitcherSearchLayoutTests {\n"
          + declaration(switcher_service, "struct SwitcherGrid:")
          + declaration(switcher, "private enum SwitcherIconStyle {").replace("private enum", "enum", 1)
          + "}\nextension SwitcherSearchLayoutTests.Model {\n"
          + "typealias SwitcherGrid = SwitcherSearchLayoutTests.SwitcherGrid\n"
          + "".join(declaration(switcher_service, prefix).replace("private ", "", 1)
                    for prefix in ["    private var currentPanelSize:", "    var searchTopInset:",
                                   "    private func pinSearch()"])
          + "}\nextension SwitcherSearchLayoutTests.Host {\n"
          + "".join(f"typealias {name} = SwitcherSearchLayoutTests.{name}\n"
                    for name in ["SwitcherGrid", "HUDBackdrop", "SwitcherIconStyle", "SwitcherIconRowSurface"])
          + declaration(switcher, "    var body: some View {", scope="struct SwitcherView: View {")
              .replace("    var body:", "    @ViewBuilder var body:", 1)
          + "".join(declaration(switcher, prefix).replace("private ", "", 1)
                    for prefix in ["    private var standardPanel:", "    private var iconRowPanel:",
                                   "    private var iconRowPanelSize:"])
          + declaration(switcher, "    private var searchChip:").replace("    private var", "    @ViewBuilder var", 1)
          + declaration(switcher, "    private var searchChipLabel:").replace("private ", "", 1)
          + declaration(switcher, "    private var searchChipPlacement:").replace("private ", "", 1)
          + "}\n")
    service = "Sources/Vorssaint/Services/QuickTools/QuickLauncherService.swift"
    view = "Sources/Vorssaint/UI/QuickLauncher/QuickLauncherView.swift"
    panel_layout = (ROOT / "Sources/Vorssaint/UI/MenuPanel/PanelLayout.swift").read_text()
    protocol = next(line for line in panel_layout.splitlines() if line.startswith("protocol PanelOrderItem:"))
    write("QuickLauncherBodies.swift", "import Foundation\nimport Carbon.HIToolbox\n" + protocol + "\n\nextension QuickLauncherContract {\n"
          + declaration(service, "enum QuickLauncherItem:")
          + "final class Launcher {\nvar isEditing = false\nvar activeUtility: QuickLauncherItem?\n"
          + "var editingOptionsItem: QuickLauncherItem?\nvar selectedIndex: Int?\nvar presentationID = UUID()\n"
          + "var candidates: [QuickLauncherItem] = QuickLauncherItem.allCases\n"
          + "var visibleItems: [QuickLauncherItem] { candidates.filter { $0.feature.isAvailable(in: ReviewDefaults.current) } }\n"
          + 'func hide() { events.append("hide") }\n'
          + availability_declaration(service, "    func run(_ item: QuickLauncherItem)")
          + declaration(service, "    func prepareForPresentation()")
          + availability_declaration(service, "    func refreshAvailability()")
          + declaration(service, "    private func clampSelection()")
          + declaration(service, "    func activateSelection()")
          + declaration(service, "    func activate(at index:")
          + declaration(service, "    func moveSelection(")
          + declaration(service, "    func select(")
          + declaration(service, "    func handlePanelKey(")
          + declaration(service, "    private static func digitIndex(")
          + "}\nstruct Tile {\nvar keepAwake = State()\nvar micMute = State()\nvar recorder = State()\n"
          + declaration(view, "    private func icon(for item: QuickLauncherItem)")
          + declaration(view, "    private func isActive(_ item: QuickLauncherItem)")
          + "func display(_ item: QuickLauncherItem) -> (String, Bool) { (icon(for: item), isActive(item)) }\n}\n}\n"
          + "extension QuickLauncherContract.State {\n" + declaration(mute_source, "    var controlSymbol:") + "}\n")
    # The panel's tabs and the rows they hold, as shipped. PanelOrderItem is
    # declared once, in QuickLauncherBodies.swift above.
    menu_panel = "Sources/Vorssaint/UI/MenuPanel/MenuPanelView.swift"
    write("MenuPanelSectionGates.swift", "import Foundation\n\nextension MenuPanelSectionGateContract {\n"
          + declaration("Sources/Vorssaint/UI/MenuPanel/PanelLayout.swift", "enum PanelSectionID:")
          + "".join(declaration(menu_panel, prefix).replace("private enum", "enum", 1)
                    for prefix in ["private enum UtilityPanelItem:", "private enum ControlPanelItem:",
                                   "private enum ControlCategory:"])
          + declaration("Sources/Vorssaint/Services/QuickTools/QuickTogglesService.swift", "enum QuickToggleAction:")
          + "}\n")


    preview = "Sources/Vorssaint/Services/QuickTools/ScreenshotQuickPreviewController.swift"
    screen_text = "Sources/Vorssaint/Services/QuickTools/ScreenTextService.swift"
    write("ScreenTextCompletion.swift", "import Foundation\n"
          + "extension ScreenTextCompletionTests {\nfinal class ScreenTextService: State {\n"
          + "".join(declaration(screen_text, prefix).replace("private func", "func", 1)
                    for prefix in ["    func copyText(", "    func receiveUnifiedCapture(",
                                   "    func receiveDedicatedTextCapture(",
                                   "    static func copyRecognizedText(",
                                   "    func receiveQRCapture(",
                                   "    private func recognize(", "    private func recognizeQR(",
                                   "    func syncWithPreferences()",
                                   "    func suspend()", "    private func cancelSession()",
                                   "    enum Outcome:"])
          + declaration(screen_text, "    static func copyAndConfirm(")
              .replace("    static func", "    @discardableResult\n    static func", 1)
          + "}\nfinal class QRResultController: ResultPanelState {\nstatic let shared = QRResultController()\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/QRResultController.swift", "    private func copy(")
              .replace("private func", "func", 1)
          + "}\nfinal class Editor: EditorState {\n"
          + declaration(editor, "    func copySelectedText()")
          + "}\nfinal class ClipboardPreview: ClipboardPreviewState {\n"
          + declaration("Sources/Vorssaint/UI/MenuPanel/ClipboardEntryPreviewSidebar.swift", "    private func finishCopyText(")
              .replace("private func", "func", 1)
          + "}\n}\n")
    write("ScreenshotOCRControl.swift", "import AppKit\nimport SwiftUI\n"
          + "extension ScreenshotOCRControlTests {\n"
          + declaration(preview, "final class ScreenshotQuickPreviewModel:")
          + declaration(preview, "private struct ScreenshotQuickPreviewView:").replace("private struct", "struct", 1)
          + "enum ScreenshotQuickPreviewController {\n"
          + declaration(preview, "    enum Action {")
          + declaration(preview, "    fileprivate static func size(").replace("fileprivate", "", 1)
          + "}\n}\nextension View {\n"
          + declaration("Sources/Vorssaint/UI/Screenshot/ScreenshotEditorView.swift", "    func screenshotSafeHelp(")
              .replace("    func", "    @ViewBuilder\n    func", 1)
          + "}\n")
    write("ScreenshotShareCompletion.swift", "import Foundation\n"
          + "extension ScreenshotShareCompletionTests {\nfinal class Controller: State {\n"
          + "".join(declaration(preview, prefix).replace("private func", "func", 1)
                    for prefix in ["    func shareLink()", "    private func performShare(",
                                   "    private func copySharedLink()", "    private func scheduleAutoDismiss(",
                                   "    private func copyText()"])
          + "}\nfinal class Editor: EditorState {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotEditorController.swift",
                        "    func share(duration:")
          + "}\n@MainActor final class CreationGate: CreationState {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotShareService.swift",
                        "    func createLink(pngData:")
          + "}\n}\n")
    screenshot_service = "Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift"
    write("ScreenshotAutoCopy.swift", "import Foundation\nextension ScreenshotAutoCopyTests {\n"
          + "@MainActor final class Service: State {\n"
          + "".join(declaration(screenshot_service, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func cancelPendingAutoCopy()",
                                   "    private func autoCopy("])
          + "}\n}\n")
    write("ScreenshotShortcutCompletion.swift", "import Foundation\n"
          + "extension ScreenshotShareCompletionTests {\n@MainActor final class Uploader: UploadState {\n"
          + "".join(declaration(screenshot_service, prefix).replace("private func", "func", 1)
                    .replace("uploadShortcutEnabled()", "uploadShortcutEnabled(in: defaults)")
                    .replace("retainsLatestCapture()", "retainsLatestCapture(in: defaults)")
                    for prefix in ["    private func uploadLastCapture()", "    private func copyUploadedLink(",
                                   "    func openEditor(with", "    func editorDidClose(",
                                   "    private func invalidateLatestCaptureUploads()",
                                   "    private func beginLatestCapture(", "    private func discardLatestCapture(",
                                   "    private func withholdLatestCapture()", "    private func syncLatestCapture(",
                                   "    func afterAutoCopy("])
          + "}\n}\n")
    write("ScreenshotAutoShelf.swift", "import Foundation\n"
          + "extension ScreenshotAutoShelfTests {\n@MainActor final class Service: State {\n"
          + "".join(declaration(screenshot_service, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func autoShelve(", "    private func unshelve(",
                                   "    private func editFromPreview(",
                                   "    private func cancelAutoShelf()"])
          + "}\n}\n")
    write("ScreenshotPreviewHover.swift", "import Foundation\n"
          + "extension ScreenshotPreviewHoverTests {\nfinal class Controller: State {\n"
          + "".join(declaration(preview, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func hoverChanged(", "    private func scheduleAutoDismiss(",
                                   "    private func perform(", "    static func disabledActions("])
          + "}\n}\n")
    editor = "Sources/Vorssaint/Services/QuickTools/ScreenshotEditorController.swift"
    editor_view = "Sources/Vorssaint/UI/Screenshot/ScreenshotEditorView.swift"
    write("ScreenshotSpotlightEditing.swift", "import CoreGraphics\nimport Foundation\nimport SwiftUI\n"
          + "extension ScreenshotSpotlightEditingTests {\nfinal class Model: State {\n"
          + declaration(editor, "    @Published var spotlightDimStrength: CGFloat {")
          .replace("@Published var", "override var", 1)
          + "".join(declaration(editor, prefix).replace("private func", "func", 1)
                    for prefix in ["    func beginDrag(at point:", "    func selectedAnnotationOwns(",
                                   "    func hitTest(", "    private func refreshDirtyState()"])
          + "}\nstruct Bar {\nlet model: Model\n"
          + "".join(declaration(editor_view, prefix).replace("private var", "var", 1)
                    for prefix in ["    private var showsColorControls:",
                                   "    private var showsSpotlightControls:",
                                   "    private var spotlightDimValue:"])
          + declaration(editor_view, "    private func updateHoverCursor(").replace("private func", "func", 1)
          + "}\n}\n")
    capture_service = "Sources/Vorssaint/Services/QuickTools/ScreenCaptureService.swift"
    hud = "Sources/Vorssaint/Services/QuickTools/QuickToolHUD.swift"
    # Run the real button and panel on a simulated offscreen display.
    write("CountdownHUD.swift", "import AppKit\nimport SwiftUI\nextension ScreenshotCountdownTests {\n"
          + "enum LiveHUD {\nstatic var countdowns: [ScreenCaptureTool: CountdownHUD] = [:]\n"
          + "".join(declaration(hud, prefix) for prefix in [
              "    static var currentCountdownWindowNumbers:", "    static func showCountdown(",
              "    static func endCountdown(", "    private static func makePanel(",
              "    private static func configure("])
          + "}\n"
          + declaration(hud, "private final class CountdownHUD:")
            .replace("private final class CountdownHUD:", "final class CountdownHUD:")
            .replace("NSScreen.pointerVisibleFrame", "ScreenshotCountdownTests.screen")
          + declaration(hud, "private struct CountdownHUDView:")
          + declaration(hud, "private struct QuickToolCountdownView:")
          + declaration(hud, "private final class FirstMouseHostingView:")
          + "}\n")

    def countdown_method(path, prefix):
        return (declaration(path, prefix)
                .replace("UserDefaults.standard", "ScreenshotCountdownTests.defaults")
                .replace("fromShortcut: fromShortcut)", "fromShortcut: fromShortcut, defaults: ScreenshotCountdownTests.defaults)")
                .replace("ScreenCaptureTool.available()", "ScreenCaptureTool.available(isAvailable: { _ in true })")
                .replace("DispatchQueue.main.asyncAfter", "Clock.main.asyncAfter"))

    write("ScreenshotCountdown.swift", "import Foundation\nextension ScreenshotCountdownTests {\n"
          + "final class ScreenCaptureService: ChooserState {\nstatic let shared = ScreenCaptureService()\n"
          + "".join(countdown_method(capture_service, prefix) for prefix in [
              "    func capture(initial preferred:", "    func performAfterDelay(",
              "    private func tickCountdown(", "    func cancelCountdownIfActive()"])
          + "}\nfinal class ScreenshotService: ScreenshotState {\nstatic let shared = ScreenshotService()\n"
          + countdown_method(screenshot_service, "    func captureScrolling()")
          + countdown_method(screenshot_service, "    func captureFullScreen()") + "}\n}\n")
    refresh_methods = [
        "    private func screenCaptureToolDidChange()",
        "    private func toggleScrollingCapture()",
        "    private func adoptCapturePolicy(",
        "    private func applySource(",
        "    private func loadLiveLoupeImages()",
        "    private func markCapturePending()",
        "    private func confirmSelectionWithKeyboard()",
        "    private func captureFullDisplayUnderMouse()",
        "    fileprivate func captureFullScreenFromControl(",
        "    private func captureFullDisplay(",
        "    private func repeatLastRegion()",
        "    fileprivate func confirmWindow(",
        "    fileprivate func confirmRegion(",
        "    private func finishFrozenCrop(",
        "    fileprivate func confirmColor(",
    ]
    write("ScreenshotSelectionRefresh.swift", "import Foundation\nimport AppKit\nimport SwiftUI\n"
          + "extension ScreenshotSelectionRefreshContract.Chooser {\n"
          + declaration(selection, "    fileprivate func setSelectionInProgress(").replace("fileprivate func", "func", 1)
          + declaration(selection, "    private var activeMode:").replace("private var", "var", 1)
          + declaration(selection, "    fileprivate var acceptsCaptureInput:").replace("fileprivate var", "var", 1)
          + declaration(selection, "    fileprivate var offersScrollingCapture:").replace("fileprivate var", "var", 1)
          + declaration(selection, "    fileprivate var offersFullScreenCapture:").replace("fileprivate var", "var", 1)
          + declaration(selection, "    fileprivate var acceptsWindowClick:").replace("fileprivate var", "var", 1)
          + declaration(selection, "    private var repeatTargetPanel:").replace("private var", "var", 1)
          + declaration(selection, "    fileprivate var offersRepeatLastRegion:").replace("fileprivate var", "var", 1)
          + "".join(declaration(selection, prefix).replace("fileprivate func", "func", 1)
                    .replace("private func", "func", 1).replace("UserDefaults.standard", "ReviewDefaults.current")
                    for prefix in refresh_methods)
          + "}\nextension ScreenshotSelectionRefreshContract.View {\n"
          + declaration(selection, "    func captureToolDidChange()")
          + declaration(selection, "    func refreshFullScreenControlVisibility()")
          + declaration(selection, "    private func pointerIsOverFullScreenControl(").replace("private func", "func", 1)
          + declaration(selection, "    private func updatePointerHover(").replace("private func", "func", 1)
          + "}\n"
          + declaration(selection, "private final class PassThroughHostingView<")
              .replace("private final class", "final class", 1))
    hop = "Sources/Vorssaint/Services/Switcher/SpaceHop.swift"
    write("PointerOnDisplay.swift", "import AppKit\n"
          + "extension PointerOnDisplayContract.Bridge {\n"
          + declaration("Sources/Vorssaint/Services/Switcher/SpaceWindowBridge.swift", "    struct Topology {")
          + "}\nextension PointerOnDisplayContract.Hop {\n"
          + "".join(declaration(hop, prefix).replace("private ", "", 1)
                    for prefix in ["    private enum TravelOutcome {", "    private func start() {",
                                   "    private func stepWithSpaceShortcut()"])
          + "}\nextension PointerOnDisplayContract.Overlay {\n"
          + declaration(selection, "    func refreshGuideVisibility()")
          + "}\nextension PointerOnDisplayContract.Dock {\n"
          + declaration(dock, "    private func isNearDock(").replace("private func", "func", 1)
          + "}\n")




    brightness_row = "Sources/Vorssaint/UI/MenuPanel/BrightnessSection.swift"
    write("SoftwareDimmingRow.swift", "import CoreGraphics\nimport Foundation\n\n"
          + "extension SoftwareDimmingRouteContract {\n"
          + "final class Row {\nvar display = Display()\nvar chosen = false\nvar compact = false\n"
          + declaration(brightness_row, "    private var offered:").replace("private var", "var", 1)
          + declaration(brightness_row, "    private var pictureDimmingOffered:").replace("private var", "var", 1)
          + "}\n}\n")

    brightness = "Sources/Vorssaint/Services/Display/BrightnessService.swift"
    write("SoftwareDimmingRoute.swift", "import CoreGraphics\nimport Foundation\n\n"
          + "extension SoftwareDimmingRouteContract {\n"
          + "final class Service {\nlet stateLock = NSLock()\nlet workQueue = Queue()\n"
          + "static let log = Log()\n"
          + "var routes: [CGDirectDisplayID: Route] = [:]\n"
          + "var backlights: BrightnessSupport.BacklightMemory = {\n"
          + "var memory = BrightnessSupport.BacklightMemory()\n_ = memory.discover([7: \"display-7\"])\nreturn memory }()\n"
          + "var lastApplied: [CGDirectDisplayID: Double] = [:]\n"
          + "var levelKnownAt: [CGDirectDisplayID: Foundation.Date] = [:]\n"
          + "var pendingLevels: [CGDirectDisplayID: Double] = [:]\n"
          + "var ddcPendingSteps: [CGDirectDisplayID: (request: UUID, target: UUID, delta: Double)] = [:]\n"
          + "var softwareDims: [(id: CGDirectDisplayID, value: Double)] = []\n"
          + "struct GammaTable { var red: [CGGammaValue] = [1]; var green: [CGGammaValue] = [1]; "
          + "var blue: [CGGammaValue] = [1]; var count: UInt32 = 1; var fingerprint: String; var needsVerification = false }\n"
          + "var gammaBaselines: [CGDirectDisplayID: GammaTable] = [:]\n"
          + "var dimmedDisplays = Set<CGDirectDisplayID>()\n"
          + "var softwareSucceeds = true\nvar ddcSucceeds = true\nvar events: [String] = []\n"
          + "var forgottenWriteOnlyPaths: [String] = []\nvar refreshes = 0\n"
          + "static func displayFingerprint(_ id: CGDirectDisplayID) -> String { \"display-\\(id)\" }\n"
          + "func CGSetDisplayTransferByTable(_ id: CGDirectDisplayID, _ count: UInt32, "
          + "_ red: [CGGammaValue], _ green: [CGGammaValue], _ blue: [CGGammaValue]) { "
          + "events.append(\"restore:\\(id)\") }\n"
          + "func forgetWriteOnlyDDCPath(_ path: String?) { forgottenWriteOnlyPaths.append(path ?? \"\") }\n"
          + "@discardableResult func applySoftwareDim(_ id: CGDirectDisplayID, value: Double) -> Bool {\n"
          + "softwareDims.append((id, value)); events.append(\"picture:\\(value)\")\n"
          + "if softwareSucceeds { if value >= 0.999 { dimmedDisplays.remove(id) } else { dimmedDisplays.insert(id) } }\n"
          + "return softwareSucceeds\n}\n"
          + "func ddcSend(to id: CGDirectDisplayID, service: CFTypeRef, chip: UInt32, packet: [UInt8], "
          + "whileCurrent: () -> Bool) -> Bool {\n"
          + "guard whileCurrent() else { return false }\n"
          + "let value = UInt16(packet[3]) << 8 | UInt16(packet[4])\n"
          + "events.append(\"ddc:\\(value)\"); return ddcSucceeds\n}\n"
          + "func refresh(force: Bool = false) { refreshes += 1 }\n"
          + declaration(brightness, "    func setSoftwareDimmingPreferred(")
          + declaration(brightness, "    func setExtendedDimmingPreferred(")
          + declaration(brightness, "    private func restoreAllGamma(").replace("private func", "func", 1)
          + declaration(brightness, "    private func forcedSoftwarePaths(")
          + declaration(brightness, "    private func writeDDCLuminance(")
          + declaration(brightness, "    private func writeExtendedBrightness(").replace("private func", "func", 1)
          + "}\n}\n")

    keep_awake = "Sources/Vorssaint/Services/KeepAwakeManager.swift"
    keep_awake_methods = [
        "    func refreshPasswordlessStatus(",
        "    func toggle(",
        "    func syncWithFeatures(",
        "    func syncWithPreferences(",
        "    private func applyAssertions(",
        "    private func releaseAssertions(",
        "    func activate(minutes:",
        "    func activate(until date:",
        "    func startLastPick(",
        "    func activateOnLaunchIfNeeded(",
        "    private func saveManualSession(",
        "    private func restoreSessionIfNeeded(",
        "    func extend(minutes:",
        "    func resumeAfterSystemTeardown(",
        "    private func activate(end:",
        "    func deactivate(reason:",
        "    private func scheduleEnd(",
        "    private func continueAutomaticallyAfterTimerIfNeeded(",
        "    private func screenLockStateDidChange(",
        "    private func syncSessionWithScreenLock(",
        "    private func setPowerMonitoringEnabled(",
        "    private func scheduleAutomationEvaluation(",
        "    private func evaluateAutomation(",
        "    private var powerDisconnectDelay:",
        "    private func activeAutomationMatches(",
        "    private func clearPowerDisconnectGrace(",
        "    private func automationConditionsHold(",
        "    private var batteryLimit:",
        "    private func batteryProtectionPercent(for",
        "    private func startBatteryWatch(",
        "    private func stopBatteryWatch(",
        "    private func checkBattery(",
        "    func batteryProtectionPercent(",
        "    private func applyClamshellPreference(",
        "    private func prepareClamshellPreference(",
        "    private func finishClamshellSetup(",
        "    private func markClamshellSetupFailed(",
        "    private func enableClamshell(",
        "    private func disableClamshell(",
        "    private func sleepIfLidAlreadyClosed(",
        "    func recoverIfNeeded(",
        "    private func finishRecovery(",
        "    private var clamshellNeedsRestore:",
        "    private func finishClamshellRestore(",
        "    private func recoverDimmedDisplayIfNeeded(",
        "    private func syncLidDimmingObserver(",
        "    private func lidStateMayHaveChangedForDimming(",
        "    private func applyDimmingAction(",
        "    private func attemptDisplayRestore(",
    ]
    # Supply only the native samples. The production matcher still decides
    # whether an incomplete source description counts as connected power.
    keep_awake_matches = declaration(keep_awake, "    private func currentMatchingAutomationConditions(")
    keep_awake_matches = (keep_awake_matches.replace("private func", "func", 1)
                          .replace("Self.hasExternalDisplay()", "Optional(matchingConditions.contains(.externalDisplay))")
                          .replace(r"NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)",
                                   "matchingConditions.contains(.runningApps) ? runningAppBundleIDs : []"))
    write("KeepAwakeLidSleep.swift", "import Foundation\nimport os\n\nextension KeepAwakeLidSleepContract {\n"
          + declaration("Sources/Vorssaint/Services/SystemInfo.swift", "struct BatteryInfo:")
          # The extracted dimming bodies unwrap `Unmanaged<KeepAwakeManager>`
          # for the IOKit callback's context; this makes that name resolve to
          # the fixture's own class instead of leaving it undefined.
          + "typealias KeepAwakeManager = Service\n"
          + "final class Service {\n"
          + "static let log = Logger(subsystem: \"vorssaint.tests\", category: \"keep-awake\")\n"
          + "var isActive = false\nvar sessionPausedForScreenLock = false\n"
          + "var isTerminating = false\nvar clamshellEnablePending = false\nvar clamshellRestorePending = false\n"
          + "var clamshellOperationGeneration = 0\nvar clamshellSetupID: UUID?\n"
          + "var lidSleepGeneration = 0\nvar lidSleepAttemptsRemaining = 0\n"
          + "var clamshellSetupInProgress = false\nvar clamshellSetupFailed = false\n"
          + "var clamshellSetupRetried = false\nvar passwordlessClamshell = true\n"
          + "var recoveryCompleted = false\nvar launchActivationPending = true\nvar screenLocked = false\n"
          + "var hasSystemAssertion = false\nvar hasDisplayAssertion = false\n"
          + "var systemAssertion = IOPMAssertionID(0)\nvar displayAssertion = IOPMAssertionID(0)\n"
          + "let powerAssertions = PowerAssertions()\nvar automationSuppressedUntilConditionsClear = false\n"
          + "var sessionSawPower = false\nvar lastExternalPowerConnected = false\n"
          + "var powerDisconnectGrace = KeepAwakePowerDisconnectGrace()\n"
          + "var powerDisconnectEvaluation: (deadline: ContinuousClock.Instant, task: Task<Void, Never>)?\n"
          + "var endTimer: Timer?\nvar batteryTimer: Timer?\nvar endDate: Date?\nvar sessionTrigger: SessionTrigger?\nvar sessionMinutes: Int?\n"
          + "var activeAutomationConditions = Set<KeepAwakeAutomationCondition>()\n"
          + "var waitingForPower = false\nvar powerSourceRunLoopSource: PowerNotificationSource?\n"
          + "var automationEvaluationWorkItem: DispatchWorkItem?\nvar lastExternalDisplayConnected: Bool?\n"
          + "let runningAppBundleIDs = [\"com.example.selected\"]\n"
          + "var powerSample: (isOnBattery: Bool, isOnExternalPower: Bool)?\n"
          + "var powerSamples: [BatteryInfo?] = []\nvar powerReads = 0\n"
          + "var matchingConditions = Set<KeepAwakeAutomationCondition>() { didSet {\n"
          + "let powered = matchingConditions.contains(.power)\npowerSample = (!powered, powered)\n} }\n"
          + "var enabledConditions: Set<KeepAwakeAutomationCondition> = [.power]\nvar requireAll = false\n"
          + keep_awake_matches
          + declaration(keep_awake, "    private func batterySnapshot(")
            .replace("SystemInfo.batterySnapshot()", "readPowerSample()")
          + "func currentEnabledAutomationConditions() -> Set<KeepAwakeAutomationCondition> { enabledConditions }\n"
          + "func automationRequiresAllConditions() -> Bool { requireAll }\n"
          + "var onSessionEnded: ((EndReason) -> Void)?\n"
          + "var lidDimmingNotificationPort: IONotificationPortRef?\nvar lidDimmingNotification: io_object_t = 0\n"
          + "var lidClosedForDimming: Bool?\nvar savedDisplayBrightness: Double?\n"
          + declaration(keep_awake, "    @Published private(set) var clamshellActive = false {")
                .replace("@Published private(set) ", "", 1)
          + declaration(keep_awake, "    @Published var clamshellPreferred:").replace("@Published ", "", 1)
          + declaration(keep_awake, "    @Published var dimScreenOnLidClose: Bool {").replace("@Published ", "", 1)
          + "init() { clamshellPreferred = true; dimScreenOnLidClose = false }\n"
          + "func syncScreenLockMonitoring() {}\nfunc syncAutomationMonitoring() {}\n"
          + "func syncMouseJiggleTimer() {}\n"
          + "func stopMouseJiggleTimer() {}\nfunc stopAutomationMonitoring() {}\n"
          + "static func lidSleepIsAllowed() -> Bool { KeepAwakeAutomationSupport.lidSleepIsAllowed("
          + "systemAllowsSleep: policy, externalDisplayConnected: externalDisplay, "
          + "connectedToPower: connectedToPower, assertions: assertions) }\n"
          + "".join(declaration(keep_awake, prefix).replace("private ", "", 1) for prefix in keep_awake_methods)
          + "}\n}\n"
          + "extension KeepAwakeLidSleepContract.Sudoers {\n"
          + declaration("Sources/Vorssaint/Services/ShellSupport.swift", "    static func isConfigured()")
          + declaration("Sources/Vorssaint/Services/ShellSupport.swift", "    static func restoreSleepWithAuthorization(")
          + "}\n")
    write("KeepAwakeTimerHandoff.swift", "import Foundation\n\nextension KeepAwakeTimerHandoffContract {\n"
          + "final class Service {\nvar sessionTrigger = SessionTrigger.manual\n"
          + "var automationSuppressedUntilConditionsClear = false\n"
          + "var activeAutomationConditions: Set<KeepAwakeAutomationCondition> = []\n"
          + "var enabled: Set<KeepAwakeAutomationCondition> = []\n"
          + "var matching: Set<KeepAwakeAutomationCondition> = []\n"
          + "var requireAll = false\nvar batteryAllows = true\n"
          + "var activations: [(end: Date?, trigger: SessionTrigger)] = []\n"
          + "typealias BatteryInfo = KeepAwakeLidSleepContract.BatteryInfo\n"
          + "func batterySnapshot(powerEnabled: Bool) -> BatteryInfo? { nil }\n"
          + "func batteryProtectionPercent(for battery: BatteryInfo?) -> Int? { batteryAllows ? nil : 0 }\n"
          + "func currentMatchingAutomationConditions(enabled: Set<KeepAwakeAutomationCondition>, battery: BatteryInfo?) -> Set<KeepAwakeAutomationCondition> { matching }\n"
          + "func currentEnabledAutomationConditions() -> Set<KeepAwakeAutomationCondition> { enabled }\n"
          + "func automationRequiresAllConditions() -> Bool { requireAll }\n"
          + "func activate(end: Date?, trigger: SessionTrigger, assertionFailureReason: EndReason, battery: BatteryInfo?) { activations.append((end, trigger)) }\n"
          + declaration(keep_awake, "    private func continueAutomaticallyAfterTimerIfNeeded()")
            .replace("private func", "func", 1)
          + "}\n}\n")

    spaces_order = "Sources/Vorssaint/Services/SpacesOrder/SpacesOrderHold.swift"
    write("SpacesOrderRequests.swift", "import Foundation\nimport os\n"
          + "extension SpacesOrderRequestContract {\nfinal class Host: Fixture {\n"
          + "".join(declaration(spaces_order, prefix).replace("private ", "", 1)
                    .replace(", privacy: .public", "")
                    .replace("    func saveJournal(", "    @discardableResult\n    func saveJournal(", 1)
                    for prefix in [
              "    private func newRequest()", "    private func currentRequest()",
              "    private func awaitingLetGoPersistence()", "    private static func isOwed(",
              "    private var journal:", "    private func heldJournal(",
              "    func syncWithPreferences()", "    func letGoIfRearrangingReturned()",
              "    private func letGoIfRearrangingReturnedOnQueue(", "    func restoreForRemoval()",
              "    func reconcile(wanted:", "    private func reconcileOnQueue(",
              "    private func letGo(generation:", "    private func apply(",
              "    private func saveMarker(", "    private func clearMarker()",
              "    private func saveJournal("])
          + "}\n}\n")

    self_uninstall = "Sources/Vorssaint/Services/SelfUninstall.swift"
    write("SelfUninstallRemoval.swift", "import Foundation\n\nextension SelfUninstallContract {\nenum Host {\n"
          + "static let bundleID = \"test\"\n"
          + "static func suspendInputInterceptors() -> Bool { events.append(\"suspend\"); return suspensionAllowed }\n"
          + "static func restoreSleepBeforeRemoval() -> Bool { events.append(\"sleep\"); return sleepRestoreAllowed }\n"
          + "static func detachLoginItem() { events.append(\"login\") }\n"
          + "static func removePreferences() { events.append(\"preferences\") }\n"
          + "static func trashOwnBundleAndQuit() { events.append(\"trash\") }\n"
          + declaration(self_uninstall, "    static func clearPermissions(")
          + declaration(self_uninstall, "    static func uninstallCompletely(")
          + declaration(self_uninstall, "    private static func removeSudoersRuleIfPresent(")
          + declaration(self_uninstall, "    private static func resetTCC(")
            .replace("private static", "@discardableResult static", 1)
          + "}\n}\n")


    window_directional = "Sources/Vorssaint/Services/WindowLayout/WindowLayoutService.swift"
    window_maximizer = "Sources/Vorssaint/Services/WindowMaximizer.swift"
    write("WindowStageManagerMaximizer.swift", "import AppKit\nimport CoreGraphics\n"
          + "extension WindowStageManagerMaximizerTests {\n"
          + declaration(window_maximizer, "private struct AXFrame:").replace("private ", "", 1)
          + "final class Host: Fixture {\n"
          + declaration(window_maximizer, "    private func toggle(").replace("private ", "", 1)
          + declaration(window_maximizer, "    private func axFrame(")
          + "}\n}\n")
    window_gesture = "Sources/Vorssaint/Services/WindowLayout/WindowGestureSupport.swift"
    write("WindowEdgeSnapRuntime.swift", "import AppKit\nimport CoreGraphics\nimport Foundation\n"
          + "extension WindowEdgeSnapRuntimeTests {\n"
          + "".join(declaration(window_directional, prefix).replace("private ", "", 1)
                    for prefix in ["private enum WindowEdgeSnapPointerInput {",
                                   "private struct WindowEdgeSnapDrag {",
                                   "private struct WindowLayoutTarget {",
                                   "private struct WindowPointerGesture {",
                                   "private struct PendingWindowGesture {",
                                   "private struct WindowGestureTarget {"])
          + "final class Host: Fixture {\n"
          + "".join(declaration(window_directional, prefix).replace("private ", "", 1)
                    .replace("AXIsProcessTrusted()", "WindowEdgeSnapRuntimeTests.accessibilityGranted")
                    .replace("WindowLayoutProcessStartTime(",
                             "WindowEdgeSnapRuntimeTests.readProcessStartTime(")
                    for prefix in [
              "    private func observeEdgeSnapEvent(",
              "    private func handlePointerTapEvent(",
              "    private static func seconds(of event: CGEvent)",
              "    private func handleEdgeSnapInput(",
              "    private func applyDelayedEdgeSnapIfMoved(",
              "    private func finishEdgeSnapRelease(",
              "    private func edgeSnapWindowFollowed(",
              "    private func edgeSnapConflictsWithWindowGesture(",
              "    private func beginEdgeSnapResolve(",
              "    private func resolveEdgeSnapWindow(",
              "    private func makeEdgeSnapDrag(",
              "    private func updateEdgeSnapDrag(",
              "    private func restoreSnappedWindowIfNeeded(",
              "    private func canRestoreSnappedWindow(",
              "    private func edgeSnapWindowIsEligible(",
              "    private func finishSnappedWindowRestore(",
              "    private func isSnapped(",
              "    private func cancelSettle(",
              "    private func edgeSnapTarget(",
              "    private var edgeSnapLayout:",
              "    private func scheduleEdgeSnapStillCheck()",
              "    private func armEdgeSnapStillCheck(",
              "    private func resetEdgeSnapTrail()",
              "    private func applyEdgeSnap(",
              "    private func cancelEdgeSnapTracking()",
              "    private var edgeSnapCanTrack:",
              "    private func forwardToEdgeSnap(",
              "    private var gestureState:",
              "    private var trackedGestureButton:",
              "    private func handleGestureEvent(",
              "    private func gestureChord(",
              "    private func arm(",
              "    private func promote("])
          + "}\n}\n")
    write("WindowGestureTargetRuntime.swift", "import AppKit\nimport ApplicationServices\nimport CoreGraphics\nimport Foundation\n"
          + "extension WindowGestureTargetRuntimeTests {\n"
          + "".join(declaration(window_directional, prefix).replace("private ", "", 1)
                    for prefix in ["private struct WindowPointerGesture {",
                                   "private struct PendingWindowGesture {",
                                   "private struct WindowGestureTarget {"])
          + "final class Host: Fixture {\n"
          + "".join(declaration(window_directional, prefix).replace("private ", "", 1)
                    for prefix in ["    private func arm(", "    private func gestureTarget("])
          + "}\n}\nextension WindowGestureTargetRuntimeTests.AXWindowResolver {\n"
          + "".join(declaration(resolver, prefix)
                    for prefix in ["    static func publishedElement(", "    static func prepareForRequest("])
          + "}\n")
    write("WindowGestureApplyRuntime.swift", "import AppKit\nimport CoreGraphics\nimport Foundation\n"
          + "extension WindowGestureApplyRuntimeTests {\n"
          + declaration(window_directional, "private struct WindowPointerGesture {").replace("private ", "", 1)
          + "final class Host: Fixture {\n"
          + "".join(declaration(window_directional, prefix).replace("private ", "", 1)
                    for prefix in [
              "    private func enqueueGestureApply(",
              "    private func drainGestureApplies()",
              "    private func flushGestureApplies()"])
          + "}\n}\n")
    write("WindowDirectionalModifierRuntime.swift", "import AppKit\nimport CoreGraphics\nimport Foundation\n"
          + "extension WindowDirectionalModifierRuntimeTests {\n"
          + "".join(declaration(window_gesture, prefix) for prefix in [
              "struct WindowDirectionalModifierButtons {",
              "struct WindowDirectionalModifierPointerSnapshot:",
              "enum WindowDirectionalModifierStartupOutcome<Value> {",
              "enum WindowDirectionalModifierStartupGuard {"])
          + declaration(window_directional, "private struct WindowDirectionalSession {").replace("private ", "", 1)
          + "final class Host: Fixture {\n"
          + "".join(declaration(window_directional, prefix).replace("private ", "", 1)
                    .replace("AXIsProcessTrusted()", "WindowDirectionalModifierRuntimeTests.accessibilityGranted")
                    .replace("CGEvent.tapEnable(", "tapEnable(")
                    .replace("CGEvent.tapCreate(", "createTap(")
                    .replace("MainHandledTap.create(", "createTap(")
                    .replace("MainHandledTap.serve(", "serveTap(")
                    .replace("MainHandledTap.retire(", "retireTap(")
                    .replace("Unmanaged<WindowLayoutService>", "Unmanaged<Host>")
                    for prefix in [
              "    private func observeDirectionalModifierEvent(",
              "    private func beginDirectionalGesture(",
              "    private func syncPointerTap(for demand:",
              "    private func stopPointerTap()",
              "    private func startDirectionalTap()",
              "    private func stopDirectionalTap()",
              "    private func observeDirectionalEvent(",
              "    private func updateDirectionalGesture(",
              "    private func finishDirectionalGesture()",
              "    private func cancelDirectionalGesture("])
          + "}\n}\n")

    factories = []
    pattern = r"static\s+func\s+(\w+)\s*\(\s*_\s+\w+:\s*AppLanguage\s*\)\s*->"
    for path in sorted((ROOT / "Sources/Vorssaint/Core").glob("*Strings.swift")):
        source = path.read_text()
        if "extension FeatureStrings" in source or "enum FeatureStrings" in source:
            scopes = re.findall(r"(?:extension|enum) FeatureStrings \{(.*?)^\}", source, re.S | re.M)
            names = [name for scope in scopes for name in re.findall(pattern, scope)]
            if not names:
                raise ValueError(f"No language factory found in {path}")
            factories.extend(names)
    if not factories or len(factories) != len(set(factories)):
        raise ValueError("Missing or duplicate localization factories")
    write("LocalizationCatalog.swift", "extension LocalizationTests {\n"
          + "static let factories: [(String, (AppLanguage) -> Any)] = [\n"
          + "".join(f'("{name}", {{ FeatureStrings.{name}($0) }}),\n' for name in factories)
          + "]\n}\n")

    screens = "Sources/Vorssaint/Core/AppKitExtensions.swift"
    bridge = "Sources/Vorssaint/Services/Switcher/SpaceWindowBridge.swift"
    write("PointerDisplayLookups.swift", "import AppKit\nimport Carbon.HIToolbox\nimport QuartzCore\n"
          + "extension PointerDisplayLookupContract.Screen {\n"
          + declaration(screens, "    static var withMouse:")
          + declaration(screens, "    static var withMenuBar:")
          + "}\nextension PointerDisplayLookupContract.Capturer {\n"
          + declaration("Sources/Vorssaint/Services/QuickTools/ScreenshotService.swift",
                        "    private func beginFullScreenCapture()").replace("private func", "func", 1)
          + "}\nextension PointerDisplayLookupContract.Bridge {\n"
          + declaration(bridge, "    struct Topology {")
          + declaration(bridge, "    static func visibleSpace(near")
          + "}\nextension PointerDisplayLookupContract.Layout {\n"
          + declaration("Sources/Vorssaint/Services/WindowLayout/WindowLayoutService.swift",
                        "    private func showDirectionalIndicator(").replace("private func", "func", 1)
          + "}\nextension PointerDisplayLookupContract.HUD {\n"
          + declaration("Sources/Vorssaint/UI/QuitProtection/QuitProtectionHUD.swift",
                        "    private func positionPanel(").replace("private func", "func", 1)
          + "}\nextension PointerDisplayLookupContract.Chooser {\n"
          + "".join(declaration(selection, prefix).replace("private func", "func", 1)
                    for prefix in ["    private func nudgePointer(", "    private func panelUnderMouse()"])
          + "}\nextension PointerDisplayLookupContract.Dock {\n"
          + declaration(dock, "    func endWindowDrag(")
          + "}\n")


    write("ScrollingTitleMotion.swift", "import Foundation\n"
          + "extension ScrollingTitleMotionTests {\nfinal class Host: Fixture {\n"
          + declaration("Sources/Vorssaint/UI/Switcher/ScrollingTitle.swift",
                        "    private var shouldScroll:").replace("private var", "var", 1)
          + "}\n}\n")






    recorder = "Sources/Vorssaint/Services/Recorder/RecorderEditorController.swift"
    write("RecorderExportControls.swift", "import Foundation\nimport CoreGraphics\nimport UniformTypeIdentifiers\n"
          + declaration(recorder, "struct RecorderEditorExportSelection")
          + declaration(recorder, "final class RecorderClipboardPublication:")
          + "final class RecorderExportControlsFixture {\nvar document = RecorderEditDocument()\nvar isExporting = false\nvar sourceSize = CGSize(width: 1920, height: 1080)\n"
          + "".join(declaration(recorder, prefix) for prefix in [
              "    var exportSize:", "    var exportCanvasSize:", "    func exportSize(for",
              "    func setExportFormat(", "    func setGIFScalePercent(", "    func setGIFFrameRate(",
              "    func beginClipboardPublication()", "    func completeClipboardPublication(", "    func cancelExport()"])
          + "var clipboardPublication: RecorderClipboardPublication?\nvar exporter: RecorderExporter?\nvar shareTask: Task<Void, Never>?\n"
          + "var request: (RecorderExporter.Output, URL)?\nvar completion: ((RecorderExporter.Failure?) -> Void)?\n"
          + "func export(_ output: RecorderExporter.Output, to destination: URL, rememberDestination: Bool, completion: @escaping (RecorderExporter.Failure?) -> Void) { request = (output, destination); self.completion = completion }\n"
          + "}\nfinal class RecorderExportActionFixture {\n"
          + "let model = RecorderExportControlsFixture()\nvar exported = false\nvar confirmedClose = false\n"
          + "final class Window { var closes = 0; func close() { closes += 1 } }\nvar window: Window? = Window()\n"
          + "let strings = FeatureStrings.recorder(.enUS)\nvar saved: (RecorderExporter.Output, URL)? { model.request }\nvar copied: (RecorderSupport.ExportFormat, Bool)?\n"
          + "enum NSSound { static func beep() {} }\nenum QuickToolHUD { static func show(icon: String, message: String) {} }\n"
          + "enum ScreenRecorderService { static func saveDestination(strings: RecorderFeatureStrings, fileExtension: String) -> URL { URL(fileURLWithPath: \"/tmp/recording.\" + fileExtension) } }\n"
          + "struct RecentCaptureService { static let shared = RecentCaptureService(); func recordRecording(at url: URL) {} }\n"
          + "struct RecorderGIFClipboard { static var publications = 0; static func publish(fileURL: URL, shouldPublish: () -> Bool) -> Bool { guard shouldPublish() else { return false }; publications += 1; return true } }\n"
          + "final class GeneralPasteboardAccess { static let shared = GeneralPasteboardAccess(); var pending: [(work: () -> Bool, completion: (Bool) -> Void)] = []; func async(_ work: @escaping () -> Bool, then completion: @escaping (Bool) -> Void) { pending.append((work, completion)) } }\n"
          + "func copyDestination(fileExtension: String) -> URL? { URL(fileURLWithPath: \"/tmp/copy.\" + fileExtension) }\n"
          + declaration(recorder, "    private func copyGIFAndDelete(").replace("private func copyGIFAndDelete", "func startGIFCopy", 1)
          + "func copyVideoAndDelete(_ deletes: Bool) { copied = (.video, deletes) }\nfunc copyGIFAndDelete(_ deletes: Bool) { copied = (.gif, deletes) }\n"
          + "".join(declaration(recorder, prefix).replace("private var", "var", 1).replace("private func", "func", 1) for prefix in [
              "    private var selectedExport:", "    func save()", "    func copySelected()",
              "    private func copySelectedAndDelete(", "    func copyAndDelete()",
              "    private func finishClipboardPublication(", "    private func run(_ output:"])
          + "}\n")

    # Same-file extensions exercise private routing and AppKit content without
    # widening production interfaces or presenting an application window.
    service = "Sources/Vorssaint/Services/QuitProtection/QuitProtectionService.swift"
    checks = "Tests/Fixtures/QuitProtectionRoutingChecks.swift"
    write("QuitProtectionRouting.swift", "import AppKit\nimport ApplicationServices\nimport Combine\n"
          + "extension QuitProtectionRoutingContract {\n"
          # Model an active, trusted session; every fixture tap uses a local Mach port.
          + declaration(service, "final class QuitProtectionService:")
              .replace("tapCreation: EventTap.Creation = .live", "tapCreation: EventTap.Creation = EventTapInstallationTests.localCreation()")
              .replace("AXIsProcessTrusted()", "true")
          + "}\n" + f'#sourceLocation(file: {json.dumps(checks)}, line: 1)\n'
          + (ROOT / checks).read_text() + "\n#sourceLocation()\n")

    # The mouse-navigation tap answers the same refusal: its resync has to
    # replace a tap that ended before the deferred teardown ran, and the
    # refusal names the tap it released so a newer one is left alone.
    mouse = "Sources/Vorssaint/Services/MouseNavigation/MouseNavigationService.swift"
    mouse_start = declaration(mouse, "    private func start()")
    mouse_stop = declaration(mouse, "    private func stop()")
    mouse_sync = declaration(mouse, "    func syncWithPreferences()")
    mouse_refused = declaration(mouse, "    private func tapWasRefused(")
    if ("tapWasRefused($0)" not in mouse_start
            or "syncWithPreferences()" not in mouse_refused
            or "stop()" not in mouse_refused):
        raise ValueError("Expected the mouse-navigation tap to be released before it is synced again")
    checks = "Tests/Fixtures/MouseNavigationTapTransitionChecks.swift"
    write("MouseNavigationTapTransition.swift",
          "import AppKit\nimport Carbon.HIToolbox\nimport Combine\nimport CoreGraphics\n"
          + "enum MouseNavigationTapTransitionContract {\n"
          + "enum AppFeature {\ncase mouseNavigation\nvar isAvailable: Bool { true }\n}\n"
          + "enum UserDefaults {\n"
          + 'static let standard = Foundation.UserDefaults(suiteName: "vorss.tests.mouse-nav-transition")!\n}\n'
          + "final class SessionActivity {\nstatic let shared = SessionActivity()\nlet isActive = true\n}\n"
          + "}\nextension MouseNavigationTapTransitionContract {\n"
          + "final class MouseNavigationService {\n"
          + "let tapCreation: EventTap.Creation\n"
          + "init(tapCreation: EventTap.Creation) { self.tapCreation = tapCreation }\n"
          + "var isRunning = false\nvar eventTap: EventTap?\n"
          + "var passThroughButtons: Set<Int64> = []\nvar keyboardObserver: NSObjectProtocol?\n"
          + "var webURLHandlers: Set<String> = []\nvar webHandlerObservers: [NSObjectProtocol] = []\n"
          + "var webHandlerRefreshWork: DispatchWorkItem?\nvar webHandlerRefreshGeneration = 0\n"
          + "func observeWebHandlerChanges() {}\n"
          + "static func registeredWebURLHandlers() -> Set<String> { [] }\n"
          + "func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {\n"
          + "Unmanaged.passUnretained(event)\n}\n"
          + mouse_start.replace("private func start()", "func start()", 1)
              .replace("AXIsProcessTrusted()", "true")
          + mouse_stop.replace("private func stop()", "func stop()", 1)
          + mouse_sync.replace("AXIsProcessTrusted()", "true")
          + mouse_refused.replace("private func tapWasRefused(", "func tapWasRefused(", 1)
          + "}\n}\n" + f'#sourceLocation(file: {json.dumps(checks)}, line: 1)\n'
          + (ROOT / checks).read_text() + "\n#sourceLocation()\n")
    hud = "Sources/Vorssaint/UI/QuitProtection/QuitProtectionHUD.swift"
    checks = "Tests/Fixtures/QuitProtectionHUDChecks.swift"
    write("QuitProtectionHUDBodies.swift",
          f'#sourceLocation(file: {json.dumps(hud)}, line: 1)\n'
          + (ROOT / hud).read_text() + "\n"
          + f'#sourceLocation(file: {json.dumps(checks)}, line: 1)\n'
          + (ROOT / checks).read_text() + "\n#sourceLocation()\n")


if __name__ == "__main__":
    main()
