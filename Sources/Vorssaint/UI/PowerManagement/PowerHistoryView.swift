// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit
import Charts
import SwiftUI

/// The content of the Power History window: a header with the navigation,
/// the day or week chart with its totals on the left, the inspector on the
/// right.
struct PowerHistoryView: View {
    @ObservedObject var model: PowerHistoryModel
    @ObservedObject private var l10n = L10n.shared

    private var strings: PowerHistoryStrings { FeatureStrings.powerHistory(l10n.language) }
    private var panel: PowerManagementPanelStrings { FeatureStrings.powerManagementPanel(l10n.language) }
    private var reasons: PowerReasonStrings { FeatureStrings.powerReasons(l10n.language) }
    private var locale: Locale { l10n.language.formattingLocale() }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                header
                Group {
                    switch model.mode {
                    case .day: PowerHistoryDayChart(model: model, strings: strings, panel: panel, locale: locale)
                    case .week: PowerHistoryWeekChart(model: model, strings: strings, panel: panel, locale: locale)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                PowerHistoryTotals(stats: model.stats, title: model.mode == .day ? strings.totalsDay : strings.totalsWeek,
                                   strings: strings, panel: panel, reasons: reasons)
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            PowerHistoryInspector(inspection: model.inspection, strings: strings, panel: panel, reasons: reasons,
                                  locale: locale, now: model.loadedAt)
                .frame(width: 300)
        }
        .frame(minWidth: 860, minHeight: 520)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Picker("", selection: $model.mode) {
                Text(strings.day).tag(PowerHistoryModel.Mode.day)
                Text(strings.week).tag(PowerHistoryModel.Mode.week)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            HStack(spacing: 2) {
                Button { model.step(-1) } label: { Image(systemName: "chevron.left") }
                    .disabled(!model.canStep(-1))
                    .help(strings.previous)
                    .accessibilityLabel(strings.previous)
                Button { model.step(1) } label: { Image(systemName: "chevron.right") }
                    .disabled(!model.canStep(1))
                    .help(strings.next)
                    .accessibilityLabel(strings.next)
            }
            Button(strings.today) { model.showToday() }
                .disabled(model.isToday)
            Text(title)
                .font(.title3.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 12)
            Toggle(strings.showDarkWake, isOn: $model.showDarkWake)
                .toggleStyle(.checkbox)
                .help(panel.darkWakeHelp)
        }
        .controlSize(.regular)
    }

    private var title: String {
        let style = Date.FormatStyle(locale: locale).weekday(.wide).day().month(.wide).year()
        switch model.mode {
        case .day:
            return model.day.formatted(style)
        case .week:
            let days = model.weekDays
            guard let first = days.first, let last = days.last else { return "" }
            let short = Date.FormatStyle(locale: locale).day().month(.abbreviated)
            return "\(first.start.formatted(short)) – \(last.start.formatted(short.year()))"
        }
    }
}

// MARK: - Colors

enum PowerHistoryStyle {
    /// The fill of a state: its color, and diagonal lines for the states
    /// that must not depend on color (locked, no data).
    static func fill(_ state: PMState, _ scheme: ColorScheme) -> AnyShapeStyle {
        switch state {
        case .locked: return AnyShapeStyle(hatch(PowerTimelineStrip.color(.locked, scheme), background: 0.55))
        case .unknown: return AnyShapeStyle(hatch(.secondary.opacity(0.5), background: 0))
        default: return AnyShapeStyle(PowerTimelineStrip.color(state, scheme))
        }
    }

    static func power(_ source: PMPowerSourceKind, _ scheme: ColorScheme) -> Color {
        switch source {
        case .ac: return PanelMetricColor.mint(for: scheme)
        case .battery: return PanelMetricColor.yellow(for: scheme)
        case .ups: return PanelMetricColor.pink(for: scheme)
        }
    }

    private static func hatch(_ color: Color, background: Double) -> ImagePaint {
        let size = NSSize(width: 6, height: 6)
        let image = NSImage(size: size, flipped: false) { rect in
            let ns = NSColor(color)
            if background > 0 {
                ns.withAlphaComponent(background * ns.alphaComponent).setFill()
                rect.fill()
            }
            ns.setStroke()
            let path = NSBezierPath()
            path.lineWidth = 1.2
            for offset in stride(from: -6.0, through: 6.0, by: 6.0) {
                path.move(to: NSPoint(x: offset, y: 0))
                path.line(to: NSPoint(x: offset + 6, y: 6))
            }
            path.stroke()
            return true
        }
        return ImagePaint(image: Image(nsImage: image))
    }
}

/// The names beside the lanes of a chart, at the middle of each lane, in the
/// room its axis keeps free.
struct PowerHistoryLaneLabels<Label: View>: View {
    let names: [String]
    let proxy: ChartProxy
    let geometry: GeometryProxy
    let edge: HorizontalEdge
    @ViewBuilder let label: (String) -> Label

    private static var spacing: CGFloat { 8 }

    var body: some View {
        if let frame = proxy.plotFrame {
            let plot = geometry[frame]
            let width = max(edge == .leading ? plot.minX - Self.spacing : geometry.size.width - plot.maxX - Self.spacing, 0)
            let x = edge == .leading ? width / 2 : plot.maxX + Self.spacing + width / 2
            ForEach(names, id: \.self) { name in
                if let y = proxy.position(forY: name) {
                    label(name)
                        .lineLimit(1)
                        .frame(width: width, alignment: edge == .leading ? .trailing : .leading)
                        .position(x: x, y: plot.minY + y)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Day

/// One day as a Gantt chart: the state, the power source and the times sleep
/// was blocked. Hovering names the stretch, a click selects it.
struct PowerHistoryDayChart: View {
    @ObservedObject var model: PowerHistoryModel
    let strings: PowerHistoryStrings
    let panel: PowerManagementPanelStrings
    let locale: Locale

    @Environment(\.colorScheme) private var scheme
    @State private var hover: Date?

    private var range: DateInterval { model.dayRange }
    private var states: [PMInterval<PMState>] { model.states(in: range) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(caption)
                .font(.callout.monospacedDigit())
                .foregroundStyle(hover == nil ? .secondary : .primary)
                .lineLimit(1)
            if model.loaded, !states.contains(where: { $0.value != .unknown }) {
                Text(strings.noData).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 180)
            } else {
                chart.frame(minHeight: 190, maxHeight: 250)
                powerLegend
            }
        }
    }

    /// The power sources that appear: the only lane whose colors the
    /// caption does not name.
    private var powerLegend: some View {
        let sources = Set(model.power(in: range).compactMap(\.value))
        return HStack(spacing: 14) {
            ForEach([PMPowerSourceKind.ac, .battery, .ups].filter(sources.contains), id: \.self) { source in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(PowerHistoryStyle.power(source, scheme)).frame(width: 12, height: 8)
                    Text(powerName(source))
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var chart: some View {
        Chart {
            ForEach(Array(states.enumerated()), id: \.offset) { _, interval in
                BarMark(xStart: .value("Start", interval.start), xEnd: .value("End", interval.end),
                        y: .value("Lane", strings.laneState), height: .ratio(PMStrip.height(of: interval.value)))
                    .foregroundStyle(PowerHistoryStyle.fill(interval.value, scheme))
                    .accessibilityLabel(panel.name(of: interval.value))
                    .accessibilityValue(describeTimes(interval.start, interval.end))
            }
            ForEach(Array(model.power(in: range).enumerated()), id: \.offset) { _, interval in
                if let source = interval.value {
                    BarMark(xStart: .value("Start", interval.start), xEnd: .value("End", interval.end),
                            y: .value("Lane", strings.lanePower), height: .ratio(0.35))
                        .foregroundStyle(PowerHistoryStyle.power(source, scheme))
                        .accessibilityLabel(powerName(source))
                        .accessibilityValue(describeTimes(interval.start, interval.end))
                }
            }
            ForEach(Array(model.blocked(in: range).enumerated()), id: \.offset) { _, stretch in
                BarMark(xStart: .value("Start", stretch.start), xEnd: .value("End", stretch.end),
                        y: .value("Lane", strings.laneBlocked), height: .ratio(0.22))
                    .foregroundStyle(PanelMetricColor.orange(for: scheme))
                    .accessibilityLabel(strings.laneBlocked)
                    .accessibilityValue(describeTimes(stretch.start, stretch.end))
            }
            if let selected = model.inspection?.interval {
                RectangleMark(xStart: .value("Start", max(selected.start, range.start)),
                              xEnd: .value("End", min(selected.end, range.end)))
                    .foregroundStyle(Color.accentColor.opacity(0.14))
            }
            if let hover {
                RuleMark(x: .value("Time", hover)).foregroundStyle(.primary.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartXScale(domain: range.start ... range.end)
        .chartYScale(domain: [strings.laneState, strings.lanePower, strings.laneBlocked])
        .chartYAxis {
            // Room for the lane names, which `PowerHistoryLaneLabels` draws
            // at the middle of their lanes: Swift Charts puts them at the edge.
            AxisMarks(preset: .extended, position: .leading) { value in
                AxisValueLabel(horizontalSpacing: 8) { Text(value.as(String.self) ?? "").font(.caption).hidden() }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 3)) { _ in
                AxisGridLine()
                AxisTick()
                AxisValueLabel(format: Date.FormatStyle(locale: locale).hour())
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case let .active(point): hover = date(at: point, proxy: proxy, geometry: geometry)
                        case .ended: hover = nil
                        }
                    }
                    .gesture(SpatialTapGesture().onEnded { tap in
                        model.selection = date(at: tap.location, proxy: proxy, geometry: geometry)
                    })
                PowerHistoryLaneLabels(names: [strings.laneState, strings.lanePower, strings.laneBlocked],
                                       proxy: proxy, geometry: geometry, edge: .leading) { name in
                    Text(name).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func date(at point: CGPoint, proxy: ChartProxy, geometry: GeometryProxy) -> Date? {
        guard let frame = proxy.plotFrame else { return nil }
        let x = point.x - geometry[frame].origin.x
        guard let date: Date = proxy.value(atX: x) else { return nil }
        return PMHistory.hoverDate(date, in: range, loadedAt: model.loadedAt)
    }

    private var caption: String {
        guard let hover, let interval = PMHistory.interval(at: hover, in: states) else {
            return strings.inspectorEmpty
        }
        var parts = [panel.name(of: interval.value), describeTimes(interval.start, interval.end)]
        if interval.value.canBeBlocked, model.blocked(in: range).contains(where: { $0.contains(hover) }) {
            parts.append(panel.stripBlocked)
        }
        return parts.joined(separator: " · ")
    }

    private func describeTimes(_ start: Date, _ end: Date) -> String {
        let time = Date.FormatStyle(locale: locale).hour().minute()
        return "\(start.formatted(time))–\(end.formatted(time)) (\(PMFormat.duration(end.timeIntervalSince(start), panel)))"
    }

    private func powerName(_ source: PMPowerSourceKind) -> String {
        switch source {
        case .ac: return strings.powerAC
        case .battery: return strings.powerBattery
        case .ups: return strings.powerUPS
        }
    }
}

// MARK: - Week

/// Seven days as rows from midnight to midnight, each with its DarkWakes and
/// time asleep. A click opens the day at that time.
struct PowerHistoryWeekChart: View {
    @ObservedObject var model: PowerHistoryModel
    let strings: PowerHistoryStrings
    let panel: PowerManagementPanelStrings
    let locale: Locale

    @Environment(\.colorScheme) private var scheme
    @State private var hover: (day: DateInterval, date: Date)?

    private struct Bar: Identifiable {
        let id: Int
        let day: String
        let from: Double
        let to: Double
        let interval: PMInterval<PMState>
    }

    private var hours: Double { max(24, model.weekDays.map { $0.duration / 3600 }.max() ?? 24) }

    private var bars: [Bar] {
        var bars: [Bar] = []
        for day in model.weekDays {
            for interval in model.states(in: day) {
                bars.append(Bar(id: bars.count, day: label(day), from: interval.start.timeIntervalSince(day.start) / 3600,
                                to: interval.end.timeIntervalSince(day.start) / 3600, interval: interval))
            }
        }
        return bars
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(caption)
                .font(.callout.monospacedDigit())
                .foregroundStyle(hover == nil ? .secondary : .primary)
                .lineLimit(1)
            chart.frame(minHeight: 300, maxHeight: 460)
        }
    }

    /// The DarkWakes and the time asleep of the row labelled `name`, beside it.
    @ViewBuilder private func rowStats(_ name: String) -> some View {
        if let day = model.weekDays.first(where: { label($0) == name }) {
            let stats = model.stats(for: day)
            VStack(alignment: .leading, spacing: 1) {
                Text(String(format: strings.darkWakesFormat, stats.darkWakes))
                    .fontWeight(stats.darkWakes == maxDarkWakes && stats.darkWakes > 0 ? .semibold : .regular)
                    .foregroundStyle(.primary)
                if stats.asleep >= 60 {
                    Text(String(format: strings.asleepFormat, PMFormat.duration(stats.asleep, panel)))
                }
            }
            .font(.caption.monospacedDigit())
            .frame(width: 130, alignment: .leading)
        }
    }

    private var maxDarkWakes: Int { model.weekDays.map { model.stats(for: $0).darkWakes }.max() ?? 0 }

    private var chart: some View {
        Chart(bars) { bar in
            BarMark(xStart: .value("From", bar.from), xEnd: .value("To", bar.to), y: .value("Day", bar.day),
                    height: .ratio(PMStrip.height(of: bar.interval.value) * 0.8))
                .foregroundStyle(PowerHistoryStyle.fill(bar.interval.value, scheme))
                .accessibilityLabel("\(bar.day), \(panel.name(of: bar.interval.value))")
                .accessibilityValue(describe(bar.interval))
        }
        .chartXScale(domain: 0 ... hours)
        .chartYScale(domain: model.weekDays.map(label))
        .chartYAxis {
            // Room for the lane names, which `PowerHistoryLaneLabels` draws
            // at the middle of their lanes: Swift Charts puts them at the edge.
            AxisMarks(preset: .extended, position: .leading) { value in
                AxisValueLabel(horizontalSpacing: 8) { Text(value.as(String.self) ?? "").font(.caption).hidden() }
            }
            AxisMarks(preset: .extended, position: .trailing) { value in
                AxisValueLabel(horizontalSpacing: 10) {
                    if let name = value.as(String.self) { rowStats(name).hidden() }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: Array(stride(from: 0.0, through: hours, by: 3))) { value in
                AxisGridLine()
                AxisValueLabel { Text(value.as(Double.self).map { "\(Int($0))" } ?? "") }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case let .active(point): hover = moment(at: point, proxy: proxy, geometry: geometry)
                        case .ended: hover = nil
                        }
                    }
                    .gesture(SpatialTapGesture().onEnded { tap in
                        if let moment = moment(at: tap.location, proxy: proxy, geometry: geometry) { model.show(moment.date) }
                    })
                let names = model.weekDays.map(label)
                PowerHistoryLaneLabels(names: names, proxy: proxy, geometry: geometry, edge: .leading) { name in
                    Text(name).font(.caption).foregroundStyle(.secondary)
                }
                PowerHistoryLaneLabels(names: names, proxy: proxy, geometry: geometry, edge: .trailing) { name in
                    rowStats(name).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func moment(at point: CGPoint, proxy: ChartProxy, geometry: GeometryProxy) -> (day: DateInterval, date: Date)? {
        guard let frame = proxy.plotFrame else { return nil }
        let origin = geometry[frame].origin
        guard let hour: Double = proxy.value(atX: point.x - origin.x),
              let name: String = proxy.value(atY: point.y - origin.y),
              let day = model.weekDays.first(where: { label($0) == name }) else { return nil }
        guard let date = PMHistory.hoverDate(day.start.addingTimeInterval(hour * 3600), in: day,
                                             loadedAt: model.loadedAt) else { return nil }
        return (day, date)
    }

    private var caption: String {
        guard let hover, let interval = PMHistory.interval(at: hover.date, in: model.states(in: hover.day)) else {
            return strings.inspectorEmpty
        }
        return "\(label(hover.day)) · \(panel.name(of: interval.value)) · \(describe(interval))"
    }

    private func label(_ day: DateInterval) -> String {
        day.start.formatted(Date.FormatStyle(locale: locale).weekday(.abbreviated).day().month(.abbreviated))
    }

    private func describe(_ interval: PMInterval<PMState>) -> String {
        let time = Date.FormatStyle(locale: locale).hour().minute()
        return "\(interval.start.formatted(time))–\(interval.end.formatted(time)) (\(PMFormat.duration(interval.duration, panel)))"
    }
}

// MARK: - Totals

struct PowerHistoryTotals: View {
    let stats: PMHistory.Stats
    let title: String
    let strings: PowerHistoryStrings
    let panel: PowerManagementPanelStrings
    let reasons: PowerReasonStrings

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(format: strings.awakeFormat, PMFormat.duration(stats.awake, panel)))
                    Text(String(format: strings.asleepFormat, PMFormat.duration(stats.asleep, panel)))
                    Text(String(format: strings.darkWakesFormat, stats.darkWakes))
                        .help(panel.darkWakeHelp)
                    Text(String(format: strings.wakesFormat, stats.wakes))
                }
                .font(.callout.monospacedDigit())
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 3) {
                    ForEach(PMState.allCases.filter { (stats.totals[$0] ?? 0) >= 60 }, id: \.self) { state in
                        GridRow {
                            Rectangle().fill(PowerHistoryStyle.fill(state, scheme)).frame(width: 12, height: 10)
                            Text(panel.name(of: state))
                            Text(PMFormat.duration(stats.totals[state] ?? 0, panel))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .help(panel.help(for: state))
                    }
                }
                .font(.callout)
                VStack(alignment: .leading, spacing: 4) {
                    Text(strings.wakeReasons).font(.callout.weight(.semibold))
                    ForEach(stats.wakeReasons, id: \.reason) { reason in
                        Text("\(reason.count)× \(reasons.label(reason.reason))")
                            .font(.callout.monospacedDigit())
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .help(help(reason.reason))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.quaternary.opacity(0.35)))
    }

    private func help(_ group: PMReasonGroup) -> String {
        guard case let .known(reason) = group else { return "" }
        return reasons.help(reason) ?? ""
    }
}

// MARK: - Inspector

/// Why the selected stretch began and ended, and what kept the Mac awake
/// during it: "Why didn't it sleep?" comes first.
struct PowerHistoryInspector: View {
    let inspection: PMHistory.Inspection?
    let strings: PowerHistoryStrings
    let panel: PowerManagementPanelStrings
    let reasons: PowerReasonStrings
    let locale: Locale
    let now: Date

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let inspection {
                    content(inspection)
                } else {
                    Text(strings.inspectorEmpty)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func content(_ inspection: PMHistory.Inspection) -> some View {
        let interval = inspection.interval
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Rectangle().fill(PowerHistoryStyle.fill(interval.value, scheme)).frame(width: 14, height: 14)
                Text(panel.name(of: interval.value)).font(.title3.weight(.semibold))
            }
            Text(times(interval)).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            // A DarkWake happens unseen: say what it is where it is selected.
            if interval.value == .darkWake {
                Text(panel.darkWakeHelp)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let began = inspection.began { reason(began, format: strings.beganFormat) }
            if let ended = inspection.ended { reason(ended, format: strings.endedFormat) }
        }
        .accessibilityElement(children: .combine)
        if interval.value.isAwake {
            section(strings.whyAwake, inspection.blockers, empty: strings.nothingBlocked,
                    interval: interval, warnsLongRunning: true)
        } else if interval.value.canBeBlocked, !inspection.blockers.isEmpty {
            // Without data the Blocked lane may still be filled: name what held it.
            section(strings.mayHaveKeptAwake, inspection.blockers, empty: nil,
                    interval: interval, warnsLongRunning: true)
        }
        if !inspection.display.isEmpty {
            section(strings.keptDisplay, inspection.display, empty: nil, interval: interval, warnsLongRunning: false)
        }
    }

    /// The reason in words, what it means if nobody sees it, and the raw
    /// text of the power log below, small, for whoever wants to look it up.
    @ViewBuilder private func reason(_ detail: String, format: String) -> some View {
        let known = PMReason.classify(detail)
        VStack(alignment: .leading, spacing: 1) {
            Text(String(format: format, reasons.label(of: detail)))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            if known != nil {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
        .padding(.top, 2)
        .help(known.flatMap(reasons.help) ?? "")
    }

    @ViewBuilder private func section(_ title: String, _ held: [PMHistory.Held], empty: String?,
                                      interval: PMInterval<PMState>, warnsLongRunning: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            if held.isEmpty, let empty {
                Text(empty).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            // A blocker held for days is the answer before any other: say so.
            if warnsLongRunning, held.contains(where: \.isLongRunning) {
                Label(strings.longRunningHint, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(PanelMetricColor.orange(for: scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(held, id: \.span.logID) { item in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.span.process).font(.callout.weight(.medium))
                        if item.isLongRunning {
                            Text(strings.longRunning)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(PanelMetricColor.orange(for: scheme))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(PanelMetricColor.orange(for: scheme).opacity(0.16)))
                        }
                    }
                    if !item.span.name.isEmpty {
                        Text(item.span.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .help(item.span.name)
                    }
                    Text(detail(item))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text(since(item, interval: interval))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(item.isLongRunning ? AnyShapeStyle(PanelMetricColor.orange(for: scheme))
                                                            : AnyShapeStyle(.secondary))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func detail(_ item: PMHistory.Held) -> String {
        var parts = [panel.impactText(PMBlockerClassifier.impact(ofType: item.span.type)), item.span.type,
                     String(format: strings.heldFormat, PMFormat.duration(item.overlap, panel))]
        if item.span.end == nil { parts.append(strings.stillHeld) }
        return parts.joined(separator: " · ")
    }

    /// "Held since 10:52 (26 min)", with the date when it began on another
    /// day than the stretch.
    private func since(_ item: PMHistory.Held, interval: PMInterval<PMState>) -> String {
        let sameDay = Calendar.current.isDate(item.span.start, inSameDayAs: interval.start)
        let style = sameDay ? Date.FormatStyle(locale: locale).hour().minute()
            : Date.FormatStyle(locale: locale).weekday(.abbreviated).day().month(.abbreviated).hour().minute()
        return String(format: strings.heldSinceFormat, item.span.start.formatted(style),
                      PMFormat.duration(item.total, panel))
    }

    private func times(_ interval: PMInterval<PMState>) -> String {
        let time = Date.FormatStyle(locale: locale).weekday(.abbreviated).hour().minute()
        let end = Date.FormatStyle(locale: locale).hour().minute()
        return "\(interval.start.formatted(time))–\(interval.end.formatted(end)) · \(PMFormat.duration(interval.duration, panel))"
    }
}
