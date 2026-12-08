// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// What the Power History window shows: the whole 30 days are read at once
/// (a few thousand rows) and day, week, totals and inspector are cut from
/// them, so navigating never waits for the database.
final class PowerHistoryModel: ObservableObject {
    enum Mode: Int, CaseIterable { case day, week }

    @Published var mode: Mode = .day { didSet { if mode != oldValue { selection = nil } } }
    /// Local midnight of the day shown, or of the last day of the week shown.
    @Published private(set) var day: Date
    @Published var showDarkWake = true
    /// The moment clicked; the inspector explains the interval there.
    @Published var selection: Date?
    @Published private(set) var slice = PMHistorySlice(lanes: PMTimeline.Lanes(states: [], power: []), spans: [],
                                                        events: [])
    @Published private(set) var loadedAt = Date()
    @Published private(set) var loaded = false

    let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
        day = calendar.startOfDay(for: Date())
    }

    // MARK: Loading

    func load() {
        let now = Date()
        let from = PMHistory.firstDay(today: now, calendar: calendar)
        PowerManagementService.shared.history(from: from, to: now) { [weak self] result in
            guard let self else { return }
            if case let .success(slice) = result { self.slice = slice }
            loadedAt = now
            loaded = true
            day = PMHistory.clamp(day, today: now, calendar: calendar)
        }
    }

    // MARK: Navigation

    private var today: Date { calendar.startOfDay(for: loadedAt) }
    private var stepDays: Int { mode == .week ? PMHistory.weekDays : 1 }

    func canStep(_ direction: Int) -> Bool {
        guard let target = calendar.date(byAdding: .day, value: direction * stepDays, to: day) else { return false }
        let clamped = PMHistory.clamp(target, today: loadedAt, calendar: calendar)
        return clamped != day
    }

    func step(_ direction: Int) {
        guard let target = calendar.date(byAdding: .day, value: direction * stepDays, to: day) else { return }
        day = PMHistory.clamp(target, today: loadedAt, calendar: calendar)
        selection = nil
    }

    func showToday() {
        day = today
        selection = nil
    }

    var isToday: Bool { day == today }

    /// Opens the day of `date` with the interval there selected (a click on
    /// the panel strip, or on a row of the week).
    func show(_ date: Date) {
        mode = .day
        day = PMHistory.clamp(date, today: max(loadedAt, date), calendar: calendar)
        selection = date
    }

    // MARK: Ranges

    var dayRange: DateInterval { PMTimeline.day(containing: day, calendar: calendar) }

    var weekDays: [DateInterval] { PMHistory.week(endingWith: day, calendar: calendar) }

    var range: DateInterval {
        guard mode == .week, let first = weekDays.first, let last = weekDays.last else { return dayRange }
        return DateInterval(start: first.start, end: last.end)
    }

    // MARK: Data

    /// All states, with DarkWake folded into sleep when it is hidden.
    var states: [PMInterval<PMState>] {
        showDarkWake ? slice.lanes.states : PMHistory.hidingDarkWake(slice.lanes.states)
    }

    func states(in range: DateInterval) -> [PMInterval<PMState>] { PMHistory.clip(states, to: range) }

    func power(in range: DateInterval) -> [PMInterval<PMPowerSourceKind?>] {
        PMHistory.clip(slice.lanes.power, to: range)
    }

    func blocked(in range: DateInterval) -> [DateInterval] {
        PMStrip.blocked(slice.spans, states: PMHistory.clip(slice.lanes.states, to: range), range: range,
                        now: loadedAt)
    }

    /// The totals of the day or week shown; DarkWakes count whether shown or not.
    var stats: PMHistory.Stats {
        PMHistory.stats(states: slice.lanes.states, events: slice.events, range: range)
    }

    func stats(for range: DateInterval) -> PMHistory.Stats {
        PMHistory.stats(states: slice.lanes.states, events: slice.events, range: range)
    }

    var inspection: PMHistory.Inspection? {
        guard let selection, let interval = PMHistory.interval(at: selection, in: states) else { return nil }
        return PMHistory.inspect(interval, events: slice.events, spans: slice.spans, now: loadedAt)
    }
}
