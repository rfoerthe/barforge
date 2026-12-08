// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import SwiftUI

/// The last 24 hours in the panel: one lane with the state of the Mac and a
/// thin lane below it for the times something kept it from sleeping
/// (docs/POWER-MANAGEMENT-PLAN.md, M4). The state is told by height as well as
/// by color, so the strip reads without its colors. Hovering shows the state,
/// its times and its length.
///
/// It reads the history when it appears, every minute while it is shown, and
/// after a log import; a panel opened after waking reads afresh.
struct PowerTimelineStrip: View {
    let panel: PowerManagementPanelStrings
    let history: PowerHistoryStrings
    let locale: Locale

    @ObservedObject private var service = PowerManagementService.shared
    @Environment(\.colorScheme) private var scheme
    @State private var states: [PMInterval<PMState>] = []
    @State private var blocked: [DateInterval] = []
    @State private var range = PMStrip.range(now: Date())
    @State private var loaded = false
    @State private var hoverX: Double?

    private static let laneHeight: CGFloat = 26
    private static let blockedHeight: CGFloat = 4
    private static let laneGap: CGFloat = 3
    private static let reloadInterval: Duration = .seconds(60)

    private var hasData: Bool { states.contains { $0.value != .unknown } }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(panel.stripTitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                if let asleep {
                    Text(String(format: panel.stripAsleepFormat, PMFormat.duration(asleep, panel)))
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Button { service.showHistory() } label: {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(history.showHistory)
                .accessibilityLabel(history.showHistory)
            }
            if loaded, !hasData, !service.isActive {
                Text(panel.stripNoHistory)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                GeometryReader { geometry in
                    let width = Double(geometry.size.width)
                    let segments = PMStrip.segments(states, range: range, width: width)
                    VStack(alignment: .leading, spacing: 3) {
                        lanes(segments: segments, width: width)
                        axis(width: width)
                    }
                }
                .frame(height: Self.laneHeight + Self.laneGap + Self.blockedHeight + 3 + 12)
                caption
            }
        }
        .accessibilityElement(children: .contain)
        .task(id: service.revision) {
            while !Task.isCancelled {
                reload()
                try? await Task.sleep(for: Self.reloadInterval)
            }
        }
    }

    // MARK: Drawing

    private func lanes(segments: [PMStrip.Segment], width: Double) -> some View {
        let ticks = PMStrip.ticks(in: range, calendar: .current)
        return Canvas { context, size in
            let lane = CGRect(x: 0, y: 0, width: size.width, height: Self.laneHeight)
            let shape = Path(roundedRect: lane, cornerRadius: 4, style: .continuous)
            context.fill(shape, with: .color(PanelSurface.controlFill(for: scheme)))
            context.drawLayer { layer in
                layer.clip(to: shape)
                for segment in segments { draw(segment, in: &layer) }
                for tick in ticks {
                    let x = PMStrip.x(tick, in: range, width: width)
                    layer.fill(Path(CGRect(x: x - 0.25, y: 0, width: 0.5, height: Self.laneHeight)),
                               with: .color(.primary.opacity(0.18)))
                }
            }
            let blockedY = Self.laneHeight + Self.laneGap
            let track = CGRect(x: 0, y: blockedY, width: size.width, height: Self.blockedHeight)
            context.fill(Path(roundedRect: track, cornerRadius: 2), with: .color(PanelSurface.controlFill(for: scheme)))
            for stretch in blocked {
                let x0 = PMStrip.x(stretch.start, in: range, width: width)
                let x1 = PMStrip.x(stretch.end, in: range, width: width)
                let rect = CGRect(x: x0, y: blockedY, width: max(x1 - x0, 1), height: Self.blockedHeight)
                context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(PanelMetricColor.orange(for: scheme)))
            }
            if let hoverX {
                context.fill(Path(CGRect(x: hoverX - 0.5, y: 0, width: 1, height: blockedY + Self.blockedHeight)),
                             with: .color(.primary.opacity(0.7)))
            }
        }
        .frame(height: Self.laneHeight + Self.laneGap + Self.blockedHeight)
        .contentShape(Rectangle())
        .onTapGesture { point in
            let x = min(max(Double(point.x), 0), width)
            service.showHistory(at: PMStrip.date(atX: x, in: range, width: width))
        }
        .help(history.showHistory)
        .accessibilityElement()
        .accessibilityLabel(accessibilitySummary)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { service.showHistory() }
        .onContinuousHover { phase in
            switch phase {
            case let .active(point):
                stripWidth = width
                hoverX = min(max(Double(point.x), 0), width)
            case .ended: hoverX = nil
            }
        }
    }

    private func draw(_ segment: PMStrip.Segment, in context: inout GraphicsContext) {
        let height = Self.laneHeight * PMStrip.height(of: segment.state)
        let rect = CGRect(x: segment.x0, y: Self.laneHeight - height,
                          width: max(segment.x1 - segment.x0, 0.5), height: height)
        switch segment.state {
        case .unknown:
            hatch(rect, color: .secondary.opacity(0.35), in: &context)
        case .locked:
            context.fill(Path(rect), with: .color(Self.color(.locked, scheme).opacity(0.55)))
            hatch(rect, color: Self.color(.locked, scheme), in: &context)
        default:
            context.fill(Path(rect), with: .color(Self.color(segment.state, scheme)))
        }
    }

    /// Diagonal lines, for the states that must not depend on color.
    private func hatch(_ rect: CGRect, color: Color, in context: inout GraphicsContext) {
        guard rect.width > 0 else { return }
        var lines = Path()
        var x = rect.minX - rect.height
        // Lines on a fixed grid, so neighbouring segments continue the pattern.
        x = (x / 4).rounded(.down) * 4
        while x < rect.maxX {
            lines.move(to: CGPoint(x: x, y: rect.maxY))
            lines.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += 4
        }
        context.drawLayer { layer in
            layer.clip(to: Path(rect))
            layer.stroke(lines, with: .color(color), lineWidth: 1)
        }
    }

    private func axis(width: Double) -> some View {
        let ticks = PMStrip.ticks(in: range, calendar: .current)
        return ZStack(alignment: .topLeading) {
            ForEach(ticks, id: \.self) { tick in
                let x = PMStrip.x(tick, in: range, width: width)
                // Leave room for "now" at the right edge.
                if x > 14, x < width - 34 {
                    Text(tick.formatted(Date.FormatStyle(locale: locale).hour()))
                        .font(.system(size: 9).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .position(x: x, y: 6)
                }
            }
            Text(panel.stripNow)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .fixedSize()
                .frame(width: width, alignment: .trailing)
                .position(x: width / 2, y: 6)
        }
        .frame(width: width, height: 12, alignment: .topLeading)
    }

    // MARK: Caption

    @ViewBuilder private var caption: some View {
        if let hovered {
            Text(describe(hovered))
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
        } else {
            legend
        }
    }

    /// The states that appear, and the blocked lane if it shows anything.
    private var legend: some View {
        let shown = PMState.allCases.filter { state in states.contains { $0.value == state } }
        return FlowLayoutLite(spacing: 8) {
            ForEach(shown, id: \.self) { state in
                HStack(spacing: 4) {
                    swatch(state)
                    Text(name(of: state)).lineLimit(1)
                }
                .help(panel.help(for: state))
            }
            if !blocked.isEmpty {
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(PanelMetricColor.orange(for: scheme))
                        .frame(width: 10, height: 4)
                    Text(panel.stripBlocked).lineLimit(1)
                }
            }
        }
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
    }

    private func swatch(_ state: PMState) -> some View {
        Canvas { context, size in
            // Low states stay tall enough here for their color to show.
            let height = size.height * max(PMStrip.height(of: state), 0.45)
            let rect = CGRect(x: 0, y: size.height - height, width: size.width, height: height)
            switch state {
            case .unknown:
                hatch(rect, color: .secondary.opacity(0.6), in: &context)
            case .locked:
                context.fill(Path(rect), with: .color(Self.color(.locked, scheme).opacity(0.55)))
                hatch(rect, color: Self.color(.locked, scheme), in: &context)
            default:
                context.fill(Path(rect), with: .color(Self.color(state, scheme)))
            }
        }
        .frame(width: 10, height: 10)
    }

    private var hovered: PMStrip.Segment? {
        guard let hoverX else { return nil }
        return PMStrip.segment(atX: hoverX, in: PMStrip.segments(states, range: range, width: stripWidth))
    }

    /// The width the hover position refers to; kept from the last layout.
    @State private var stripWidth: Double = 1

    private func describe(_ segment: PMStrip.Segment) -> String {
        let time = Date.FormatStyle(locale: locale).hour().minute()
        var parts = [name(of: segment.state),
                     "\(segment.start.formatted(time))–\(segment.end.formatted(time))",
                     PMFormat.duration(segment.duration, panel)]
        if segment.state.canBeBlocked, let hoverX {
            let moment = PMStrip.date(atX: hoverX, in: range, width: stripWidth)
            if blocked.contains(where: { $0.contains(moment) }) { parts.append(panel.stripBlocked) }
        }
        return parts.joined(separator: " · ")
    }

    // MARK: Data

    private var asleep: TimeInterval? {
        let totals = PMStrip.totals(states)
        let time = (totals[.sleep] ?? 0) + (totals[.darkWake] ?? 0)
        return time > 0 ? time : nil
    }

    private func reload() {
        let now = Date()
        let range = PMStrip.range(now: now)
        service.history(from: range.start, to: range.end) { result in
            guard case let .success(history) = result else {
                loaded = true
                return
            }
            self.range = range
            states = history.lanes.states
            blocked = PMStrip.blocked(history.spans, states: history.lanes.states, range: range, now: now)
            loaded = true
        }
    }

    private var accessibilitySummary: String {
        let totals = PMStrip.totals(states)
        let parts = PMState.allCases.compactMap { state -> String? in
            guard let time = totals[state], time >= 60 else { return nil }
            return "\(name(of: state)) \(PMFormat.duration(time, panel))"
        }
        return ([panel.stripTitle] + parts).joined(separator: ", ")
    }

    private func name(of state: PMState) -> String { panel.name(of: state) }

    /// Readable on the light and the dark panel.
    static func color(_ state: PMState, _ scheme: ColorScheme) -> Color {
        let light = scheme == .light
        switch state {
        case .active: return PanelMetricColor.green(for: scheme)
        case .locked: return light ? Color(red: 0.32, green: 0.30, blue: 0.78) : Color(red: 0.58, green: 0.56, blue: 1.0)
        case .displayOff: return PanelMetricColor.cyan(for: scheme)
        case .darkWake: return light ? Color(red: 0.52, green: 0.20, blue: 0.66) : Color(red: 0.78, green: 0.52, blue: 0.96)
        case .sleep: return light ? Color(red: 0.22, green: 0.36, blue: 0.58) : Color(red: 0.46, green: 0.62, blue: 0.88)
        case .off: return .secondary.opacity(0.6)
        case .unknown: return .secondary.opacity(0.35)
        }
    }
}
