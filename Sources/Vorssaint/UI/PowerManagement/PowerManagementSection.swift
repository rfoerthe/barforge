// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit
import SwiftUI

/// Power Management tab in the menu panel: whether the Mac can sleep, the
/// last 24 hours, and the apps, devices and settings that keep it awake. Short system tasks and
/// normal behavior stay folded away behind "Show all".
struct PowerManagementSection: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var monitor = SleepBlockerMonitor.shared
    @AppStorage(DefaultsKey.powerManagementShowSystemBlockers) private var showAll = false
    /// Apps asked to quit, with the moment they were asked.
    @State private var quitRequests: [Int32: Date] = [:]
    var collapsible = true

    private var strings: PowerManagementFeatureStrings { FeatureStrings.powerManagement(l10n.language) }
    private var panel: PowerManagementPanelStrings { FeatureStrings.powerManagementPanel(l10n.language) }

    private var mainRows: [PMBlocker] { monitor.blockers.filter { $0.impact <= .keepsDisplayOn } }
    private var rows: [PMBlocker] { showAll ? monitor.blockers : mainRows }
    private var hiddenCount: Int { monitor.blockers.count - mainRows.count }

    var body: some View {
        PanelSection(.powerManagement, title: strings.title, collapsible: collapsible) {
            VStack(alignment: .leading, spacing: 10) {
                summaryCard
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .panelCard()
                PowerTimelineStrip(panel: panel, history: FeatureStrings.powerHistory(l10n.language),
                                   locale: l10n.language.formattingLocale())
                    .panelCard()
                if !rows.isEmpty {
                    // Durations and the quit hint age even while the list
                    // itself stays the same.
                    TimelineView(.periodic(from: .now, by: 5)) { context in
                        VStack(spacing: 0) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, blocker in
                                if index > 0 { Divider().padding(.leading, 40) }
                                SleepBlockerRow(blocker: blocker, icon: icon(for: blocker), panel: panel,
                                                now: context.date, quitRequestedAt: requestDate(for: blocker),
                                                quit: { quit(blocker) })
                            }
                        }
                    }
                    .panelCard(padded: false)
                }
                if hiddenCount > 0 {
                    Button(showAll ? panel.showLess : String(format: panel.showAllFormat, hiddenCount)) {
                        showAll.toggle()
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
                    .padding(.leading, 4)
                }
            }
            .onAppear { monitor.beginObserving() }
            .onDisappear { monitor.endObserving() }
            .onChange(of: monitor.blockers) { _, blockers in
                let pids = Set(blockers.compactMap { blocker -> Int32? in
                    if case let .process(pid) = blocker.source { return pid }
                    return nil
                })
                quitRequests = quitRequests.filter { pids.contains($0.key) }
            }
        }
    }

    private var summaryCard: some View {
        let summary = monitor.summary
        let color: Color = !summary.canSleep ? .orange : summary.keepingDisplayOn > 0 ? .yellow : .green
        let title = !summary.canSleep ? String(format: panel.blockedFormat, summary.preventingSleep)
            : summary.keepingDisplayOn > 0 ? panel.displayOnly : panel.canSleep
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                    .accessibilityHidden(true)
                Text(monitor.hasReading ? title : " ")
                    .font(.system(size: 13, weight: .semibold))
            }
            if monitor.hasReading, summary.canSleep, summary.keepingDisplayOn == 0 {
                Text(panel.canSleepCaption)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func icon(for blocker: PMBlocker) -> NSImage? {
        guard case let .process(pid) = blocker.source else { return nil }
        return monitor.icons[pid]
    }

    private func requestDate(for blocker: PMBlocker) -> Date? {
        guard case let .process(pid) = blocker.source else { return nil }
        return quitRequests[pid]
    }

    private func quit(_ blocker: PMBlocker) {
        guard case let .process(pid) = blocker.source, SleepBlockerActions.quit(pid: pid) else { return }
        quitRequests[pid] = Date()
        monitor.refresh()
    }
}

/// One app, device or setting in the blocker list.
private struct SleepBlockerRow: View {
    let blocker: PMBlocker
    let icon: NSImage?
    let panel: PowerManagementPanelStrings
    let now: Date
    let quitRequestedAt: Date?
    let quit: () -> Void

    /// After this long an app that has not quit is probably showing a dialog.
    private static let quitPatience: TimeInterval = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 10) {
                iconView
                    .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if blocker.isOwn {
                            Text(panel.keepAwakeBadge)
                                .font(.system(size: 9.5, weight: .semibold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(Color.accentColor.opacity(0.18)))
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(([subtitle] + blocker.details).joined(separator: "\n"))
                }
                Spacer(minLength: 6)
                trailing
            }
            if let quitRequestedAt, now.timeIntervalSince(quitRequestedAt) > Self.quitPatience {
                Text(panel.quitWaiting)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 32)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .opacity(blocker.impact >= .transient ? 0.7 : 1)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var iconView: some View {
        if let icon {
            Image(nsImage: icon).resizable().interpolation(.high)
        } else {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(.quaternary.opacity(0.6)))
        }
    }

    @ViewBuilder private var trailing: some View {
        HStack(spacing: 8) {
            if let since = blocker.since {
                Text(String(format: panel.sinceFormat, PMFormat.duration(now.timeIntervalSince(since), panel)))
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            if blocker.canQuit {
                if quitRequestedAt != nil {
                    Text(panel.quitting)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                } else {
                    Button(panel.quit, action: quit)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
    }

    private var title: String {
        guard case let .setting(reason) = blocker.source else { return blocker.title }
        switch reason {
        case .sleepDisabled: return panel.settingSleepDisabled
        case .neverSleeps: return panel.settingNeverSleeps
        case let .remoteSessions(count): return String(format: panel.settingRemoteSessionsFormat, count)
        }
    }

    private var subtitle: String {
        var parts = [impactText]
        if case let .device(kind) = blocker.source { parts = [deviceText(kind)] }
        if let via = blocker.via { parts.append(String(format: panel.viaFormat, via)) }
        if case .process = blocker.source, let detail = blocker.details.first { parts.append(detail) }
        return parts.joined(separator: " · ")
    }

    private var impactText: String {
        switch blocker.impact {
        case .preventsSleep: return panel.impactPreventsSleep
        case .keepsDisplayOn: return panel.impactKeepsDisplayOn
        case .transient: return panel.impactTransient
        case .normal: return panel.impactNormal
        }
    }

    private func deviceText(_ kind: PMDeviceKind) -> String {
        switch kind {
        case .cpu: return panel.deviceCPU
        case .idleSleep: return panel.deviceIdleSleep
        case .externalMedia: return panel.deviceExternalMedia
        case .display: return panel.deviceDisplay
        case .usb: return panel.deviceUSB
        case .thunderbolt: return panel.deviceThunderbolt
        case .bluetooth: return panel.deviceBluetooth
        case .networkKeepAlive: return panel.deviceNetworkKeepAlive
        case .networkWake: return panel.deviceNetworkWake
        case .wake: return panel.deviceWake
        case .other: return panel.deviceOther
        }
    }

    private var symbol: String {
        switch blocker.source {
        case .process: return "gearshape.2"
        case .setting: return "gearshape"
        case let .device(kind):
            switch kind {
            case .cpu, .idleSleep, .other: return "cpu"
            case .externalMedia: return "externaldrive"
            case .display: return "display"
            case .usb: return "cable.connector"
            case .thunderbolt: return "bolt.horizontal"
            case .bluetooth: return "wave.3.right"
            case .networkKeepAlive, .networkWake: return "network"
            case .wake: return "alarm"
            }
        }
    }
}
