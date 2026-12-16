// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

// Corrections of a day in the Records window and their undo history (the
// logic of Tagwerk's `records.rs`): what an edit is, when a day refuses it,
// how it changes the day, and how undo and redo take back exactly what a step
// changed (`Corrections::rewind`, a three-way merge per entry).

/// What happens to a break (`records.rs` `PauseChange`). The activity is the
/// reason for the work away from the Mac that takes the place of a lock.
enum TTPauseChange: Hashable, Sendable {
    case move(TTSpan, TTActivity)
    case remove(TTActivity)
    /// The whole break becomes work away from the Mac.
    case book(TTActivity)
}

/// An action on a break, offered by the inspector and the week view
/// (`week_view.rs` `BreakAction`).
enum TTBreakAction: Hashable, Sendable {
    /// A new break, with the suggested time.
    case add(TTSpan)
    case edit(TTPause)
    case remove(TTPause)
    case book(TTPause)
}

/// A change made in the inspector (`records.rs` `Edit`).
enum TTEdit: Hashable, Sendable {
    case setStart(Int?)
    case setEnd(Int?)
    case addBreak(Int, Int)
    /// Changes a break as it was shown (see `TTDay.pauseEntries`).
    case pause(TTPause, TTPauseChange)
    case addWork(Int, Int, String)
    /// Deletes work away from the Mac in this range.
    case cutWork(Int, Int)
    /// Enters, changes or (`nil`) removes the absence.
    case setAbsence(TTAbsence?)
    /// Free day: the recorded time counts or does not (see `TTDay.freeDay`).
    case setCounting(Bool)
    /// Deletes every entry of the day, manual and recorded.
    case clearDay

    /// What changed, for "Undo …" (and whether two steps are the same input).
    var name: TTEditName {
        switch self {
        case .setStart: return .setStart
        case .setEnd: return .setEnd
        case .addBreak: return .addBreak
        case .pause(_, .move): return .changeBreak
        case .pause(_, .remove): return .removeBreak
        case .pause(_, .book): return .bookBreak
        case .addWork: return .addWork
        case .cutWork: return .removeWork
        case .setAbsence: return .setAbsence
        case .setCounting(true): return .countOn
        case .setCounting(false): return .countOff
        case .clearDay: return .clearDay
        }
    }

    /// The input in the inspector a note about this change stands above.
    var input: TTEditInput? {
        switch self {
        case .setStart: return .start
        case .setEnd: return .end
        case .addBreak, .pause: return .breaks
        case .addWork, .cutWork: return .work
        case .setAbsence: return .absence
        case .setCounting, .clearDay: return nil
        }
    }

    /// The start or end of work this sets (for the note that it cut work away from the Mac).
    var bound: TTEditBound? {
        switch self {
        case .setStart: return .start
        case .setEnd: return .end
        default: return nil
        }
    }

    /// Does it create an entry (see `TTSettings.missingWorkdays`)? Removing,
    /// clearing and the mere decision about recording on a free day do not.
    var addsEntry: Bool {
        switch self {
        case .setStart(.some), .setEnd(.some), .addBreak, .addWork, .setAbsence(.some): return true
        default: return false
        }
    }
}

/// The name of an edit (`Edit::name`): language-independent, so the history
/// can tell whether two steps belong to the same input.
enum TTEditName: Hashable, Sendable {
    case setStart, setEnd, addBreak, changeBreak, removeBreak, bookBreak, addWork, removeWork, setAbsence, countOn, countOff, clearDay

    func title(_ s: TimeTrackingRecordsStrings) -> String {
        switch self {
        case .setStart: return s.editSetStart
        case .setEnd: return s.editSetEnd
        case .addBreak: return s.editAddBreak
        case .changeBreak: return s.editChangeBreak
        case .removeBreak: return s.editRemoveBreak
        case .bookBreak: return s.editBookBreak
        case .addWork: return s.editAddWork
        case .removeWork: return s.editRemoveWork
        case .setAbsence: return s.editSetAbsence
        case .countOn: return s.editCountOn
        case .countOff: return s.editCountOff
        case .clearDay: return s.editClearDay
        }
    }
}

/// An input of the inspector a note can stand above (`records.rs` `Input`).
enum TTEditInput: Hashable, Sendable, CaseIterable {
    case absence, start, breaks, work, end
}

/// Start or end of work (`records.rs` `Bound`).
enum TTEditBound: Hashable, Sendable {
    case start, end
}

/// What an edit did to a day (`records.rs` `store_edit`).
struct TTEditOutcome: Hashable, Sendable {
    /// The corrections before and after, as the history keeps them.
    var before: TTCorrections
    var after: TTCorrections
    /// Why the day refused the edit (shown above the input); `nil` when it
    /// went through or was refused silently (`TTEdits.refuses`).
    var refusal: String?
    /// The break changed since it was shown: nothing of the day on screen is
    /// current, so it is read again.
    var stale = false

    /// Did a new start or end of work cut work away from the Mac?
    func cut(_ edit: TTEdit) -> TTEditBound? {
        before.work != after.work ? edit.bound : nil
    }
}

/// The edits of the Records window as pure functions.
enum TTEdits {
    /// The span for new work away from the Mac. A whole gap may be filled even
    /// below the minimum, then to the second, so no invisible rest stays
    /// (`records.rs` `work_span`).
    static func workSpan(from: Int, to: Int, gaps: [TTSpan], minWork: Int,
                         _ s: TimeTrackingRecordsStrings) -> Result<TTSpan, TTWeekRefusal> {
        if to <= from { return .failure(TTWeekRefusal(text: s.workOrder)) }
        if let gap = gaps.first(where: { $0.from / 60 == from / 60 && $0.to / 60 == to / 60 }) { return .success(gap) }
        if TTSpan.shownLen(from: from, to: to) < minWork {
            return .failure(TTWeekRefusal(text: TTRecords.minWorkText(minWork, s)))
        }
        return .success(TTSpan(from, to))
    }

    /// The break the inspector suggests: the current input as long as it fits,
    /// otherwise the one closest to noon (`break_suggestion`).
    static func breakSuggestion(_ windows: [TTSpan], minPause: Int, current: TTSpan?) -> TTSpan? {
        if let p = current, p.len >= minPause, windows.contains(where: { $0.from <= p.from && p.to <= $0.to }) {
            return p
        }
        let noon = 12 * 3600
        guard let w = windows.min(by: {
            abs(noon - noon.ttClamped($0.from, $0.to)) < abs(noon - noon.ttClamped($1.from, $1.to))
        }) else { return nil }
        let duration = Swift.min(Swift.max(minPause, 30 * 60), w.len)
        let from = noon.ttClamped(w.from, w.to - duration)
        return TTSpan(from, from + duration)
    }

    /// Why the break `sp` cannot stand on the day (`nil`: it can): in the
    /// future, under the minimum, over another break or not within a block of
    /// work (`pause_problem`). `running`: is work time running right now?
    static func pauseProblem(_ day: TTDay, _ sp: TTSpan, settings: TTSettings, now: TTDateTime, running: Bool,
                             _ s: TimeTrackingRecordsStrings) -> String? {
        if day.date > now.date { return s.futureText }
        if day.date == now.date && sp.to > now.secs {
            return String(format: s.laterThanNowFormat, TTFormat.clock(now.secs))
        }
        let minPause = settings.rules(day.date).minPause
        if sp.to <= sp.from { return s.breakOrder }
        if sp.to - sp.from < minPause { return String(format: s.breakMinFormat, minPause / 60) }
        if day.breaks.contains(where: { $0.from < sp.to && $0.to > sp.from })
            || day.pauses(settings).contains(where: { $0.from < sp.to && $0.to > sp.from }) {
            return s.breakOverlap
        }
        if !day.breakWindows(settings, now: now, running: running).contains(where: { $0.from <= sp.from && sp.to <= $0.to }) {
            return s.breakNeedsWork
        }
        return nil
    }

    /// Why a break cannot change.
    private enum PauseRefusal: Error {
        /// It is not there any more as it was shown.
        case stale
        case text(String)
    }

    /// The day with the whole change of a break, computed on a copy before
    /// anything is written. After a change from elsewhere an open dialog must
    /// not edit another gap (`revised_pause`).
    private static func revised(_ day: TTDay, _ pause: TTPause, _ change: TTPauseChange, settings: TTSettings,
                                now: TTDateTime, running: Bool, _ texts: TimeTrackingTexts,
                                _ s: TimeTrackingRecordsStrings) -> Result<TTDay, PauseRefusal> {
        guard day.pauseEntries(settings).contains(pause) else { return .failure(.stale) }
        var cleanup = false
        if case .remove = change { cleanup = pause.automatic.isEmpty }
        if day.locksEntries || (!cleanup && day.uncounted) { return .failure(.text(s.breakNotEditable)) }
        if !cleanup && (day.date > now.date || (day.date == now.date && pause.span.to > now.secs)) {
            return .failure(.text(s.breakInFuture))
        }
        var result = day
        switch change {
        case let .book(activity):
            result.addWork(from: pause.span.from, to: pause.span.to, note: activity.note(texts))
        case let .remove(activity):
            result.releasePause(pause, keep: nil, note: activity.note(texts))
        case let .move(new, activity):
            if new == pause.span { return .success(result) }
            // Only this break closes for the check; other gaps stay in the way.
            // A correction may also free short pieces at the edges.
            var base = day
            base.releasePause(pause, keep: nil, note: activity.note(texts))
            if let problem = pauseProblem(base, new, settings: settings, now: now, running: running, s) {
                return .failure(.text(problem))
            }
            result.releasePause(pause, keep: new, note: activity.note(texts))
            // When the wanted gap stays automatically, entering the work is
            // enough. A longer one needs a manual break over it.
            if !result.pauses(settings).contains(new) { result.addBreak(from: new.from, to: new.to) }
        }
        return .success(result)
    }

    /// `revised` for the tests: the new day or why it is refused.
    static func revisedPause(_ day: TTDay, _ pause: TTPause, _ change: TTPauseChange, settings: TTSettings,
                             now: TTDateTime, running: Bool, _ texts: TimeTrackingTexts,
                             _ s: TimeTrackingRecordsStrings) -> Result<TTDay, TTWeekRefusal> {
        revised(day, pause, change, settings: settings, now: now, running: running, texts, s).mapError {
            switch $0 {
            case .stale: return TTWeekRefusal(text: s.breakStale)
            case let .text(text): return TTWeekRefusal(text: text)
            }
        }
    }

    /// Why the day `d` does not take `edit` (`nil`: it does): times in the
    /// future (on future days only an absence, today nothing after `now`), a
    /// start of work not before the end or within a break, a break that does
    /// not fit, or a new absence on a day without a target. Removing always
    /// works (`records.rs` `refusal`). `running`: is work time running now?
    static func refusal(_ d: TTDay, _ edit: TTEdit, settings: TTSettings, now: TTDateTime, running: Bool,
                        _ texts: TimeTrackingTexts, _ s: TimeTrackingRecordsStrings) -> String? {
        let today = now.date
        let latest: Int?
        switch edit {
        case let .setStart(t?), let .setEnd(t?): latest = t
        case let .addWork(_, to, _): latest = to
        default: latest = nil
        }
        var counting = false
        if case .setCounting = edit { counting = true }
        if d.date > today && (latest != nil || counting) {
            return s.futureText
        }
        let clock = now.secs
        if d.date == today, let latest, latest > clock {
            return String(format: s.laterThanNowFormat, TTFormat.clock(clock))
        }
        let bounds = d.editBounds(settings)
        switch edit {
        case let .setStart(start?):
            if let b = d.breakAtBound(start, start: true) { return TTRefused.inBreak(b).text(texts) }
            if let end = bounds.end, !TTDay.boundsInOrder(start: start, end: end) {
                return TTRefused.startNotBeforeEnd(end).text(texts)
            }
            return nil
        case let .setEnd(end?):
            if let b = d.breakAtBound(end, start: false) { return TTRefused.inBreak(b).text(texts) }
            if let start = bounds.start, !TTDay.boundsInOrder(start: start, end: end) {
                return TTRefused.endNotAfterStart(start).text(texts)
            }
            return nil
        case let .pause(pause, change):
            if case let .failure(why) = revisedPause(d, pause, change, settings: settings, now: now, running: running,
                                                     texts, s) { return why.text }
            return nil
        case let .addBreak(from, to):
            return pauseProblem(d, TTSpan(from, to), settings: settings, now: now, running: running, s)
        case let .setAbsence(absence?) where !settings.isWorkday(d.date) && d.absence != absence:
            return s.freeDayAbsence
        default:
            return nil
        }
    }

    /// Does the day `d` silently not allow the edit? A full-day absence only
    /// lets itself change or the day be cleared. On a free day whose recorded
    /// time does not count there is no start, break or end until "Count
    /// recorded time" (as in the menu and the week view); removing always
    /// works, and so does work away from the Mac (`records.rs` `refuses`).
    static func refuses(_ d: TTDay, _ edit: TTEdit) -> Bool {
        let locked: Bool
        switch edit {
        case .setAbsence, .clearDay: locked = false
        default: locked = d.locksEntries
        }
        let uncounted: Bool
        switch edit {
        case .setStart(.some), .setEnd(.some), .addBreak: uncounted = d.uncounted
        default: uncounted = false
        }
        return locked || uncounted
    }

    /// The text of the question before an entry on `date` lies before the
    /// first day with entries so far (`days`: all days, `today`: today). It
    /// becomes the first day then, and every workday in between counts its
    /// target (see `TTSettings.missingWorkdays`). `nil` when that changes
    /// nothing: there is no entry at all, the day is not before the first,
    /// or no workday up to yesterday lies in between (`before_first_text`).
    static func beforeFirstText(_ days: [TTDay], date: TTDate, settings: TTSettings, today: TTDate,
                                _ texts: TimeTrackingTexts, _ s: TimeTrackingRecordsStrings) -> String? {
        guard let first = days.first(where: { $0.hasEntries || $0.absence != nil })?.date, date < first else {
            return nil
        }
        var gap: [TTDate] = []
        var d = date.adding(days: 1)
        while d < first && d < today {
            if settings.isWorkday(d) { gap.append(d) }
            d = d.adding(days: 1)
        }
        if gap.isEmpty { return nil }
        let target = gap.reduce(0) { $0 + settings.dailyTarget($1) }
        let between = gap.count == 1 ? s.beforeFirstBetweenOne : String(format: s.beforeFirstBetweenManyFormat, gap.count)
        return String(format: s.beforeFirstFormat, TTFormat.day(first, texts), TTFormat.day(date, texts), between,
                      (target + 1800) / 3600)
    }

    /// Applies `edit` to the day `d` as it stands in the database (`now`: now,
    /// `status`: what recording does, `nil`: it is off).
    /// A refused edit leaves the day as it is. The corrections before and
    /// after are what the history keeps: with the recorded periods when they
    /// are part of the step (clearing the day, a full-day absence today that
    /// deletes today's recorded time), so undo brings them back, and with the
    /// break or work away from the Mac that ran (`records.rs` `store_edit`).
    static func apply(_ edit: TTEdit, to d: inout TTDay, settings: TTSettings, now: TTDateTime,
                      status: TTStatus? = nil, _ texts: TimeTrackingTexts, _ s: TimeTrackingRecordsStrings) -> TTEditOutcome {
        let today = d.date == now.date
        var clears = false
        if case let .setAbsence(absence) = edit { clears = d.clearsForAbsence(absence, today: today) }
        var whole = clears
        if case .clearDay = edit { whole = true }
        let snapshot: (TTDay) -> TTCorrections = whole ? TTCorrections.whole : TTCorrections.of
        var before = snapshot(d)
        let running = status?.running ?? false
        // A break or work away from the Mac that the edit can end.
        let ongoing: TTStatus?
        switch status {
        case .onBreak?, .away?: ongoing = status
        default: ongoing = nil
        }
        var rejected: String?
        var stale = false
        if case let .pause(pause, change) = edit {
            switch revised(d, pause, change, settings: settings, now: now, running: running, texts, s) {
            case let .success(day): d = day
            case let .failure(.text(text)): rejected = text
            case .failure(.stale): (rejected, stale) = (s.breakStale, true)
            }
        } else {
            rejected = refusal(d, edit, settings: settings, now: now, running: running, texts, s)
        }
        let refused = refuses(d, edit) || rejected != nil
        if !refused {
            switch edit {
            // Work away from the Mac before the start or after the end goes:
            // the latest entry wins.
            case let .setStart(start): d.setStart(start)
            case let .setEnd(at?) where today:
                switch TTTracker.closingTime(at, pause: status?.breakStart(d.date), start: d.editBounds(settings).start) {
                case let .success(end):
                    if let b = d.breakAtBound(end, start: false) {
                        rejected = TTRefused.inBreak(b).text(texts)
                    } else {
                        d.setEnd(end)
                    }
                case let .failure(why): rejected = why.text(texts)
                }
            case let .setEnd(end): d.setEnd(end)
            case let .addBreak(from, to): d.addBreak(from: from, to: to)
            case .pause: break // applied as a whole above
            case let .addWork(from, to, note): d.addWork(from: from, to: to, note: note)
            case let .cutWork(from, to): d.cutWork(from: from, to: to)
            case let .setAbsence(absence):
                // A whole day only on an empty day (the inspector offers it
                // only then); today the recorded time goes with it.
                if d.acceptsAbsence(absence, today: today) {
                    if clears { d.periods = [] }
                    d.absence = absence
                }
            case let .setCounting(on):
                d.freeDay = on ? .counted : .uncounted
            case .clearDay:
                // Today on a free day recording stays off afterwards, even
                // after "Record today", until it is chosen again (otherwise it
                // would go on at once and the day would be back).
                d = TTDay(date: d.date)
                if today && !settings.isWorkday(d.date) {
                    d.freeDay = .stopped
                    before.live = ongoing
                }
            }
        }
        var after = snapshot(d)
        if today && !refused && rejected == nil {
            switch edit {
            case .setEnd(.some):
                before.live = ongoing
                before.suspendedAt = ongoing == nil ? nil : now.secs
            case .setStart, .addBreak, .pause, .addWork:
                if case let .away(since, activity)? = status {
                    before.live = status
                    after.live = .away(since: d.awayStart(since: since, now: now, note: activity.note(texts)),
                                       activity: activity)
                }
            default: break
            }
        }
        return TTEditOutcome(before: before, after: after, refusal: rejected, stale: stale)
    }

    /// The note when a new start or end of work cut work away from the Mac.
    static func cutText(_ bound: TTEditBound, _ s: TimeTrackingRecordsStrings) -> String {
        bound == .start ? s.startCut : s.endCut
    }

    /// `a, b and c`
    static func joinAnd(_ parts: [String], _ texts: TimeTrackingTexts) -> String {
        guard let last = parts.last else { return "" }
        if parts.count == 1 { return last }
        return parts.dropLast().joined(separator: texts.listSeparator) + texts.andSeparator + last
    }

    /// Title and text after undoing or redoing (`redo`) the step `name` of
    /// the day `date` when it did not fully work (`nil`: it did)
    /// (`records.rs` `rewind_note`).
    static func rewindNote(redo: Bool, name: String, date: TTDate, _ rewind: TTRewind,
                           _ texts: TimeTrackingTexts, _ s: TimeTrackingRecordsStrings) -> (title: String, text: String)? {
        let step = String(format: s.rewindStepFormat, name, TTFormat.day(date, texts))
        switch rewind {
        case .done:
            return nil
        case let .partial(kept):
            let list = joinAnd(kept.map { $0.label(s) }, texts)
            return (redo ? s.partialRedoTitle : s.partialUndoTitle,
                    String(format: redo ? s.partialRedoFormat : s.partialUndoFormat, step, list))
        case let .refused(block):
            let why: String
            switch block {
            case let .changed(kept): why = String(format: s.whyChangedFormat, joinAnd(kept.map { $0.label(s) }, texts))
            case .order: why = s.whyOrder
            case .duringBreak: why = s.whyDuringBreak
            case .absenceBesideEntries: why = s.whyAbsenceBesideEntries
            }
            return (redo ? s.refusedRedoTitle : s.refusedUndoTitle,
                    String(format: redo ? s.refusedRedoFormat : s.refusedUndoFormat, step, why))
        }
    }

    /// `Undo Remove Break` or, without a step, `Undo` (`history_title`).
    static func historyTitle(redo: Bool, name: String?, _ s: TimeTrackingRecordsStrings) -> String {
        let verb = redo ? s.redo : s.undo
        guard let name else { return verb }
        return String(format: s.historyTitleFormat, verb, name)
    }

    /// What "Delete All Entries" takes from the day (`clear_day_text`; `free`:
    /// a day off). Today on a day off it also ends what runs (`status`).
    static func clearDayText(_ day: TTDay, isToday: Bool, free: Bool, status: TTStatus? = nil, _ texts: TimeTrackingTexts,
                             _ s: TimeTrackingRecordsStrings) -> String {
        func count(_ n: Int, _ one: String, _ many: String) -> String {
            n == 1 ? one : String(format: many, n)
        }
        var parts: [String] = []
        if !day.periods.isEmpty {
            parts.append(count(day.periods.count, s.clearPeriodsOne, s.clearPeriodsManyFormat))
        }
        if day.start != nil { parts.append(s.clearStart) }
        if !day.breaks.isEmpty {
            parts.append(count(day.breaks.count, s.clearBreaksOne, s.clearBreaksManyFormat))
        }
        if !day.work.isEmpty {
            parts.append(count(day.work.count, s.clearWorkOne, s.clearWorkManyFormat))
        }
        if day.end != nil { parts.append(s.clearEnd) }
        if let absence = day.absence {
            parts.append(String(format: s.clearAbsenceFormat, absence.label(texts)))
        }
        var text = String(format: s.clearAffectsFormat, parts.isEmpty ? s.clearNothing : joinAnd(parts, texts))
        if isToday && free {
            switch status {
            case let .away(since, activity)?:
                text = String(format: s.clearEndsAwayFormat, activity.label(texts), TTFormat.clock(since.secs)) + text
            case .onBreak?: text = s.clearEndsBreak + text
            default: break
            }
            text += s.clearTodayFreeDay
        } else if isToday {
            text += s.clearTodayContinues
        }
        return text + s.undoHint
    }

    /// The explanation in the question about a full-day absence today
    /// (`recorded`: seconds recorded today; `half`: there is a half day of it)
    /// (`absence_today_text`).
    static func absenceTodayText(recorded: Int, half: Bool, _ texts: TimeTrackingTexts,
                                 _ s: TimeTrackingRecordsStrings) -> String {
        let text = String(format: s.absenceTodayFormat, TTRecords.shortDuration(recorded, texts))
        return half ? text + s.absenceTodayHalf : text
    }
}

/// The manual corrections of a day: everything the window can change. The
/// recorded periods only belong to a step that deleted them (`whole`): undo
/// otherwise restores only corrections and keeps time recorded since
/// (`records.rs` `Corrections`).
struct TTCorrections: Hashable, Sendable {
    var start: Int?
    var end: Int?
    var breaks: [TTBreak] = []
    var work: [TTWorkBlock] = []
    var absence: TTAbsence?
    var freeDay: TTFreeDay?
    /// What ran beside the corrections: for corrections of the running work
    /// away from the Mac, and for undoing an end of work or a deletion.
    var live: TTStatus?
    /// From this second on automatic recording took the place of a break or of
    /// work away from the Mac that the step ended. Only taken back when that
    /// goes on again.
    var suspendedAt: Int?
    /// Recorded periods (`nil`: left alone).
    var periods: [TTSpan]?

    init(start: Int? = nil, end: Int? = nil, breaks: [TTBreak] = [], work: [TTWorkBlock] = [],
         absence: TTAbsence? = nil, freeDay: TTFreeDay? = nil, live: TTStatus? = nil, suspendedAt: Int? = nil,
         periods: [TTSpan]? = nil) {
        self.start = start
        self.end = end
        self.breaks = breaks
        self.work = work
        self.absence = absence
        self.freeDay = freeDay
        self.live = live
        self.suspendedAt = suspendedAt
        self.periods = periods
    }

    static func of(_ day: TTDay) -> TTCorrections {
        TTCorrections(start: day.start, end: day.end, breaks: day.breaks, work: day.work, absence: day.absence,
                      freeDay: day.freeDay)
    }

    /// The whole day including the recorded periods.
    static func whole(_ day: TTDay) -> TTCorrections {
        var c = of(day)
        c.periods = day.periods
        return c
    }

    /// The break or work away from the Mac that goes on again when the step to
    /// `done` is undone (`activity_to_restore`).
    func activityToRestore(_ done: TTCorrections) -> TTStatus? {
        let ended = done.freeDay == .stopped || (done.end != nil && end == nil)
            || (suspendedAt != nil && done.live == nil && work != done.work)
        return ended ? live : nil
    }

    /// Undoes (or with `redo` redoes) a step and says what should run again
    /// afterwards. Only a step fully undone on the same day may let a break or
    /// work away from the Mac go on; something started in the panel since is
    /// left alone (`status`: what recording does now). `interim` keeps the
    /// recorded time that belongs to the break again, for redo (`apply_history`).
    static func applyHistory(_ day: inout TTDay, done: TTCorrections, target: TTCorrections, status: TTStatus?,
                             redo: Bool, interim: inout [TTSpan],
                             _ texts: TimeTrackingTexts) -> (rewind: TTRewind, restore: TTStatus?) {
        let outcome = rewind(&day, done: done, target: target, texts)
        if outcome != .done { return (outcome, nil) }
        if redo {
            // Only the time hidden before comes back. Later periods and the
            // gaps between locks stay as they are.
            if !interim.isEmpty { day.periods = TTSpan.union(day.periods + interim) }
            var removed = false
            if case .away? = done.live {
                removed = done.suspendedAt != nil && target.end == nil && target.live == nil
            }
            return (outcome, removed && done.live == status ? .running : nil)
        }
        interim = []
        guard let restore = target.activityToRestore(done) else { return (outcome, nil) }
        let goes: Bool
        if done.freeDay == .stopped {
            goes = status == .freeDay
        } else if done.end != nil {
            goes = status == .closed
        } else {
            switch status {
            case .running?, .paused?, .outside?, .outsideRunning?, .freeDay?: goes = day.end == nil
            default: goes = false
            }
        }
        if !goes { return (outcome, nil) }
        if let at = target.suspendedAt {
            // The timer may have saved periods since the step. That time
            // belongs to the break or the meeting again.
            interim = day.periods.filter { $0.to > at || $0.from >= at }.map { TTSpan(Swift.max($0.from, at), $0.to) }
            day.periods = day.periods.filter { $0.from < at }.map { TTSpan($0.from, Swift.min($0.to, at)) }
        }
        return (outcome, restore)
    }

    /// The work with the running one lengthened to the end saved meanwhile.
    /// With a break until "now" there is no piece after the break at first
    /// (`work_until`).
    private func workUntil(_ end: Int, _ texts: TimeTrackingTexts) -> [TTWorkBlock] {
        var work = self.work
        guard case let .away(since, activity)? = live else { return work }
        let (from, note) = (since.secs, activity.note(texts))
        if let last = work.last, last.from <= from, from <= last.to, last.note == note {
            work[work.count - 1].to = Swift.max(last.to, end)
        } else if end > from {
            work.append(TTWorkBlock(from: from, to: end, note: note))
        }
        return work
    }

    /// Also when only an older entry goes, the running appointment grows on on
    /// both sides of the step (`track_removal`).
    static func trackRemoval(before: inout TTCorrections, after: inout TTCorrections, live: TTStatus?,
                             current: TTStatus?, now: TTDateTime) {
        guard before.work != after.work, case .away? = live else { return }
        before.live = live
        if case .away? = current {
            after.live = current
        } else {
            before.suspendedAt = now.secs
        }
    }

    /// Replays the step from `done` (the state it left) to `target` on the day
    /// `day`: for undo `target` is the state before, for redo the one after. A
    /// three-way merge per entry: only what the step changed and what is still
    /// as it left it goes back. What changed differently since (end of work,
    /// "Keep working away from the Mac", "Record today" from the menu …)
    /// stays. Recorded time (part of the step only after clearing the day or a
    /// full-day absence today) comes back or goes without losing what was
    /// recorded since. If that gives no valid day, the day stays as it is.
    static func rewind(_ day: inout TTDay, done: TTCorrections, target: TTCorrections,
                       _ texts: TimeTrackingTexts) -> TTRewind {
        var kept: [TTCorrectionField] = []
        var result = day
        func pick<T: Equatable>(_ cur: T, _ done: T, _ target: T, _ field: TTCorrectionField) -> T {
            if done != target && cur == done { return target }
            // Untouched, already as wanted, or changed differently since.
            if done != target && cur != target { kept.append(field) }
            return cur
        }
        result.start = pick(day.start, done.start, target.start, .start)
        result.breaks = pick(day.breaks, done.breaks, target.breaks, .breaks)
        // Only the growth of the same running appointment is taken over; every
        // other change goes through the three-way merge.
        var grown = 0
        if case let .away(since, activity)? = done.live, let cur = day.work.last,
           cur.from <= since.secs, since.secs <= cur.to, cur.note == activity.note(texts) {
            grown = cur.to
        }
        result.work = pick(day.work, done.workUntil(grown, texts), target.workUntil(grown, texts), .work)
        // Moving a break enters work and the break as one step. Undoing only
        // one of them would lose a gap or double it.
        if !kept.isEmpty && done.periods == nil && done.breaks != target.breaks && done.work != target.work {
            return .refused(.changed(kept))
        }
        result.end = pick(day.end, done.end, target.end, .end)
        result.absence = pick(day.absence, done.absence, target.absence, .absence)
        result.freeDay = pick(day.freeDay, done.freeDay, target.freeDay, .counting)
        if let donePeriods = done.periods, let targetPeriods = target.periods {
            // What was recorded since the step stays in any case.
            var since = day.periods
            for cut in donePeriods { since = TTSpan.subtract(since, cut) }
            result.periods = TTSpan.union(targetPeriods + since)
        }
        if result == day {
            return kept.isEmpty ? .done : .refused(.changed(kept))
        }
        // A day that was like that before (older data) stays undoable.
        if let why = inconsistency(result), inconsistency(day) == nil {
            return .refused(why)
        }
        day = result
        return kept.isEmpty ? .done : .partial(kept)
    }

    /// Why the day `d` must not be like that (`nil`: it may): a start of work
    /// not before the end, a bound within a break, or a full-day absence next
    /// to other entries.
    static func inconsistency(_ d: TTDay) -> TTRewindBlock? {
        if !TTDay.boundsInOrder(start: d.start, end: d.end) { return .order }
        if d.boundInBreak { return .duringBreak }
        if d.locksEntries && d.hasEntries { return .absenceBesideEntries }
        return nil
    }
}

/// An entry of the corrections, named when undo keeps it.
enum TTCorrectionField: Hashable, Sendable {
    case start, breaks, work, end, absence, counting

    func label(_ s: TimeTrackingRecordsStrings) -> String {
        switch self {
        case .start: return s.fieldStart
        case .breaks: return s.fieldBreaks
        case .work: return s.fieldWork
        case .end: return s.fieldEnd
        case .absence: return s.fieldAbsence
        case .counting: return s.fieldCounting
        }
    }
}

/// Result of `TTCorrections.rewind`.
enum TTRewind: Hashable, Sendable {
    /// Fully undone or redone.
    case done
    /// Only partly: these entries changed differently since and stay as they are.
    case partial([TTCorrectionField])
    /// Not at all; the day stays as it is.
    case refused(TTRewindBlock)
}

/// Why a step cannot be undone or redone.
enum TTRewindBlock: Hashable, Sendable {
    /// Everything it changed has changed differently since.
    case changed([TTCorrectionField])
    /// The start of work would not be before the end.
    case order
    /// The start or end of work would lie within a break.
    case duringBreak
    /// A full-day absence would stand next to other entries.
    case absenceBesideEntries
}

/// A step to undo or redo: the corrections of the day before and after.
struct TTEditStep: Hashable, Sendable {
    var name: TTEditName
    var date: TTDate
    var before: TTCorrections
    var after: TTCorrections
    /// Recorded periods that belong to a running break or meeting again after
    /// undoing; redo brings them back.
    var interim: [TTSpan] = []
}

/// The history of corrections (the latest step last) (`records.rs` `History`).
struct TTEditHistory: Hashable, Sendable {
    var undo: [TTEditStep] = []
    var redo: [TTEditStep] = []

    /// At most this many steps can be undone.
    static let max = 50

    /// Records a new change. `followUp`: the input goes on (arrow keys in a
    /// time field); if it belongs to the same entry as the last step, that
    /// step stays, so one undo takes back the whole input.
    mutating func record(_ step: TTEditStep, followUp: Bool) {
        redo.removeAll()
        if followUp, let last = undo.last, last.date == step.date, last.name == step.name {
            // The state before the whole input stays; the one after is new.
            undo[undo.count - 1].after = step.after
            return
        }
        undo.append(step)
        if undo.count > Self.max { undo.removeFirst() }
    }
}
