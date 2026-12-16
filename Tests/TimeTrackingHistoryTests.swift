// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// The tests of Tagwerk's `records.rs` about changing breaks and about undo
/// and redo while recording goes on, one function per `#[test]`.
enum TimeTrackingHistoryTests {
    static func run(_ suite: TestSuite) {
        actualBoundsAndCountedHoursAreDistinct(suite)
        pausesNeedWorkOnBothSidesAndCanBeMoved(suite)
        delayedUndoResumesTheBreakWithoutInterimWork(suite)
        undoRemovedMeetingResumesAndRedoDiscardsItsGrowth(suite)
        consistencyHistoryRoundtripsWithTwoDatabaseConnections(suite)
        consistencyUndoEarlierCallDuringAGrowingMeeting(suite)
        endOfDayIsDistinctFromMidnightAtStart(suite)
        inspectorRecomputesPauseAfterChangingEnd(suite)
        consistencyOnlyActiveWorkAllowsAPauseUpToNow(suite)
        consistencyAutomaticPauseRemoveWithReasonAndRestore(suite)
        consistencyAutomaticPauseShortenedExtendedAndMoved(suite)
        consistencyMixedPauseRestoresCoveredActivityWithoutRelabellingIt(suite)
        consistencyAutomaticPauseGuardsAndFrame(suite)
        consistencyPauseConflictsDoNotRewindHalfAnEdit(suite)
        consistencyAutomaticPauseWindowsWithSeconds(suite)
        consistencyPauseAndOngoingMeetingSurviveSqliteAndHistory(suite)
        consistencyPauseCannotCrossAnExistingBoundary(suite)
        consistencyEveryOfferedPauseSurvivesHistoryAndMarkdown(suite)
        boundsMayTouchButNotSplitManualPauses(suite)
        undoCloseRestoresBreakOrMeetingAndRedoClosesAgain(suite)
        undoAndRedoPreserveAGrowingMeeting(suite)
        undoAndRedoClearingAnActiveFreeDay(suite)
    }

    static let texts = TimeTrackingTexts.de
    static let de = TimeTrackingRecordsStrings.de
    static let s = TTSettings()

    static func date(_ d: Int) -> TTDate { TimeTrackingRecordsTests.date(d) }
    static func hm(_ h: Int, _ m: Int) -> Int { h * 3600 + m * 60 }
    static func at(_ d: Int, _ h: Int, _ m: Int) -> TTDateTime { TTDateTime(date(d), hour: h, minute: m) }

    static func refusal(_ d: TTDay, _ edit: TTEdit, _ now: TTDateTime, running: Bool = false) -> String? {
        TTEdits.refusal(d, edit, settings: s, now: now, running: running, texts, de)
    }

    static func tracker(_ days: [TTDay] = []) -> TTTracker { TTTracker(days: days, settings: s, texts: texts) }

    static func rewind(_ day: inout TTDay, _ done: TTCorrections, _ target: TTCorrections) -> TTRewind {
        TTCorrections.rewind(&day, done: done, target: target, texts)
    }

    static func history(_ day: inout TTDay, _ done: TTCorrections, _ target: TTCorrections, _ status: TTStatus?,
                        redo: Bool, _ interim: inout [TTSpan]) -> (rewind: TTRewind, restore: TTStatus?) {
        TTCorrections.applyHistory(&day, done: done, target: target, status: status, redo: redo, interim: &interim, texts)
    }

    static func corrections(_ day: TTDay, live: TTStatus?, suspendedAt: Int? = nil) -> TTCorrections {
        var c = TTCorrections.of(day)
        c.live = live
        c.suspendedAt = suspendedAt
        return c
    }

    static func revised(_ day: TTDay, _ pause: TTPause, _ change: TTPauseChange, _ now: TTDateTime,
                        running: Bool = false) -> TTDay? {
        try? TTEdits.revisedPause(day, pause, change, settings: s, now: now, running: running, texts, de).get()
    }

    /// The day through a Markdown export and the check of an import.
    static func reimported(_ day: TTDay, _ now: TTDateTime) -> TTImport {
        let md = TTExport.markdown([day], from: day.date, to: day.date, now: now, settings: s, appName: "Tagwerk", texts)
        return TTImport.check(TTImport.parseFile(md), now: now)
    }

    /// 08:00–12:00 and 13:00–17:00 on Monday, locked in between.
    static func lockedLunch() -> TTDay {
        var day = TTDay(date: date(16))
        day.addPeriod(from: hm(8, 0), to: hm(12, 0))
        day.addPeriod(from: hm(13, 0), to: hm(17, 0))
        return day
    }

    /// Changes the first break of `day` and checks on the way that undo, redo,
    /// and an export with import keep both states.
    static func changeLunch(_ suite: TestSuite, _ day: TTDay, _ change: TTPauseChange, _ what: String) -> TTDay {
        let now = at(17, 9, 0)
        guard let pause = day.pauseEntries(s).first, let result = revised(day, pause, change, now) else {
            suite.expect(false, "\(what): the break changes")
            return day
        }
        suite.expect(day.periods == result.periods, "\(what): the recorded time stays")
        let (before, after) = (TTCorrections.of(day), TTCorrections.of(result))
        var copy = result
        suite.expect(rewind(&copy, after, before) == .done && copy == day, "\(what): undo")
        suite.expect(rewind(&copy, before, after) == .done && copy == result, "\(what): redo")
        let imported = reimported(copy, now)
        suite.expect(imported.skipped.isEmpty && imported.days == [result], "\(what): export and import")
        return result
    }

    // MARK: Bounds and breaks

    private static func actualBoundsAndCountedHoursAreDistinct(_ suite: TestSuite) {
        let now = at(18, 12, 0)
        var d = TTDay(date: date(17))
        d.addPeriod(from: hm(8, 0), to: hm(17, 0))
        suite.expect(refusal(d, .setStart(hm(18, 0)), now) != nil, "bounds: no start after the recorded time")
        suite.expect(refusal(d, .setEnd(hm(7, 0)), now) != nil, "bounds: no end before the recorded time")
        suite.expect(refusal(d, .setStart(hm(16, 59)), now) == nil, "bounds: a start before the end")
        suite.expect(refusal(d, .setStart(hm(6, 30)), now) == nil, "bounds: a start before the frame")
        suite.expect(refusal(d, .setEnd(hm(22, 30)), now) == nil, "bounds: an end after the frame")
        d.setStart(hm(6, 30))
        d.setEnd(hm(22, 30))
        suite.expect(d.editBounds(s) == (d.start, d.end), "bounds: the entered ones to edit")
        let r = d.record(s)!
        suite.expect((r.firstStart, r.lastEnd, r.shownWorkSecs) == (hm(7, 0), hm(22, 0), hm(15, 0)),
                     "bounds: only the frame counts")
    }

    private static func pausesNeedWorkOnBothSidesAndCanBeMoved(_ suite: TestSuite) {
        let now = at(18, 13, 0)
        var d = TTDay(date: date(17))
        suite.expect(refusal(d, .addBreak(hm(9, 0), hm(9, 15)), now) != nil, "breaks: none without work")
        d.addPeriod(from: hm(6, 0), to: hm(17, 0))
        d.addBreak(from: hm(12, 0), to: hm(12, 30))
        for (start, end) in [(hm(6, 0), hm(6, 30)), (hm(12, 15), hm(12, 45)), (hm(16, 30), hm(17, 0)),
                             (hm(18, 0), hm(18, 30))] {
            suite.expect(refusal(d, .addBreak(start, end), now) != nil, "breaks: refused at \(TTFormat.clock(start))")
        }
        let old = TTSpan(hm(12, 0), hm(12, 30))
        let change = TTPauseChange.move(TTSpan(hm(12, 15), hm(12, 45)), .other)
        suite.expect(refusal(d, .pause(d.pauseEntries(s)[0], change), now) == nil, "breaks: moved over its old place")
        suite.expect(refusal(d, .addBreak(hm(6, 15), hm(6, 30)), now) == nil, "breaks: also before the frame")
        suite.expect(TTEdits.workSpan(from: old.from, to: old.to, gaps: [old], minWork: hm(1, 0), de) == .success(old),
                     "breaks: exactly one break may be shorter than the minimum")
        if case .success = TTEdits.workSpan(from: old.from, to: old.to, gaps: [], minWork: hm(1, 0), de) {
            suite.expect(false, "breaks: without the break too short")
        }
    }

    private static func endOfDayIsDistinctFromMidnightAtStart(_ suite: TestSuite) {
        let next = RecordsTime.date(date(16), TTLimits.dayEnd)
        suite.expect(next == RecordsTime.date(date(17), 0), "end of day: the next midnight")
        suite.expect(RecordsTime.endSecs(next, pastDay: true) == TTLimits.dayEnd, "end of day: 24:00 as the end")
        suite.expect(RecordsTime.endSecs(next, pastDay: false) == 0, "end of day: midnight at the start")
        suite.expect(RecordsTime.endSecs(RecordsTime.date(date(16), hm(23, 59)), pastDay: true) == hm(23, 59),
                     "end of day: 23:59 stays")
    }

    private static func inspectorRecomputesPauseAfterChangingEnd(_ suite: TestSuite) {
        var day = TTDay(date: date(16))
        day.setStart(hm(8, 0))
        func suggest(_ d: TTDay, _ current: TTSpan?) -> TTSpan? {
            TTEdits.breakSuggestion(d.breakWindows(s, now: at(17, 12, 0), running: false),
                                    minPause: s.rules(d.date).minPause, current: current)
        }
        day.setEnd(hm(8, 10))
        suite.expect(suggest(day, nil) == nil, "suggestion: none in ten minutes")
        day.setEnd(hm(9, 10))
        let p = suggest(day, nil)
        suite.expect(p == TTSpan(hm(8, 39), hm(9, 9)), "suggestion: the latest half hour")
        let chosen = TTSpan(hm(8, 10), hm(8, 30))
        suite.expect(suggest(day, chosen) == chosen, "suggestion: a fitting input stays")
        day.setEnd(hm(8, 10))
        suite.expect(suggest(day, p) == nil, "suggestion: gone with the room")
    }

    private static func consistencyOnlyActiveWorkAllowsAPauseUpToNow(_ suite: TestSuite) {
        var d = TTDay(date: date(16))
        d.addPeriod(from: hm(8, 0), to: hm(12, 0))
        let now = at(16, 12, 0).adding(seconds: 30)
        for (status, allowed) in [(TTStatus.onBreak(since: now), false), (.paused, false), (.running, true),
                                  (.away(since: now, activity: .call), true)] {
            let refused = refusal(d, .addBreak(hm(11, 30), hm(12, 0)), now, running: status.running)
            suite.expect((refused == nil) == allowed, "a break up to now while \(status.line)")
        }
    }

    private static func consistencyAutomaticPauseRemoveWithReasonAndRestore(_ suite: TestSuite) {
        var d = lockedLunch()
        d.periods[0].to += 37
        d.periods[1].from += 12
        let gap = TTSpan(hm(12, 0) + 37, hm(13, 0) + 12)
        let p = d.pauseEntries(s)[0]
        suite.expect(p.origin.label(de) == "Automatisch", "automatic break: named so")
        suite.expect(p.editedSpan(from: hm(12, 0), to: hm(13, 0), minPause: 900) == gap,
                     "automatic break: unchanged fields keep the seconds")
        for activity in TTActivity.all {
            var fixed = changeLunch(suite, d, .remove(activity), "remove automatic break")
            suite.expect(fixed.pauses(s).isEmpty, "remove automatic break: it goes")
            suite.expect(fixed.work.first?.span == gap && fixed.work.first?.note == activity.note(texts),
                         "remove automatic break: becomes work")
            suite.expect(fixed.record(s)?.shownWorkSecs == hm(9, 0), "remove automatic break: counts")
            fixed.cutWork(from: gap.from, to: gap.to)
            suite.expect(fixed == d, "remove automatic break: without the work the break is back")
        }
    }

    private static func consistencyAutomaticPauseShortenedExtendedAndMoved(_ suite: TestSuite) {
        let d = lockedLunch()
        let wanted = TTSpan(hm(12, 15), hm(12, 45))
        let shortened = changeLunch(suite, d, .move(wanted, .call), "shorten break")
        suite.expect(shortened.pauses(s) == [wanted], "shorten break: as wanted")
        suite.expect(shortened.work.map(\.span) == [TTSpan(hm(12, 0), hm(12, 15)), TTSpan(hm(12, 45), hm(13, 0))],
                     "shorten break: the rests are work")
        suite.expect(shortened.work.allSatisfy { $0.note == "Telefonat" }, "shorten break: with the activity")
        suite.expect(shortened.record(s)?.shownWorkSecs == hm(8, 30), "shorten break: counts")
        for (f, to) in [(hm(11, 45), hm(13, 15)), (hm(12, 30), hm(13, 30)), (hm(11, 30), hm(12, 30)),
                        (hm(10, 0), hm(10, 30)), (hm(14, 15), hm(15, 15)), (hm(12, 5), hm(12, 55))] {
            let new = TTSpan(f, to)
            let what = "break to \(TTFormat.clock(f))"
            let fixed = changeLunch(suite, d, .move(new, .meeting), what)
            suite.expect(fixed.pauses(s) == [new], "\(what): as wanted")
            suite.expect(fixed.record(s)?.workSecs == hm(9, 0) - new.len, "\(what): counts")
            suite.expect(fixed.work.allSatisfy { $0.to <= f || $0.from >= to }, "\(what): no work below it")
            let removed = changeLunch(suite, fixed, .remove(.other), what + ", removed")
            suite.expect(removed.pauses(s).isEmpty && removed.record(s)?.workSecs == hm(9, 0), "\(what): removed")
        }
    }

    private static func consistencyMixedPauseRestoresCoveredActivityWithoutRelabellingIt(_ suite: TestSuite) {
        var d = TTDay(date: date(16))
        d.addPeriod(from: hm(8, 0), to: hm(10, 0))
        d.addWork(from: hm(10, 0), to: hm(12, 0), note: "Meeting")
        d.addPeriod(from: hm(13, 0), to: hm(17, 0))
        d.addBreak(from: hm(11, 45), to: hm(12, 0))
        d.addBreak(from: hm(13, 0), to: hm(13, 15))
        let entries = d.pauseEntries(s)
        suite.expect(entries.count == 1 && entries[0].origin.label(de) == "Kombiniert"
                        && entries[0].automatic == [TTSpan(hm(12, 0), hm(13, 0))], "combined break: \(entries)")
        let result = changeLunch(suite, d, .remove(.call), "remove combined break")
        suite.expect(result.breaks.isEmpty && result.work.count == 2, "combined break: the manual parts go")
        suite.expect(result.work.first == d.work.first, "combined break: the meeting stays a meeting")
        suite.expect(result.work.last?.span == entries.first?.automatic.first, "combined break: the lock is the call")
        let new = TTSpan(hm(12, 15), hm(12, 45))
        let moved = changeLunch(suite, d, .move(new, .call), "shorten combined break")
        suite.expect(moved.pauses(s) == [new] && moved.work.first == d.work.first, "combined break: shortened")
        let booked = changeLunch(suite, d, .book(.networking), "book combined break")
        suite.expect(booked.work.count > 1 && booked.work[1].span == entries.first?.span
                        && booked.work[1].note == "Networking", "combined break: booked as a whole")
    }

    private static func consistencyAutomaticPauseGuardsAndFrame(_ suite: TestSuite) {
        var d = lockedLunch()
        let p = d.pauseEntries(s)[0]
        let now = at(16, 17, 0)
        d.addBreak(from: hm(14, 0), to: hm(14, 30))
        for (from, to) in [(hm(7, 0), hm(8, 30)), (hm(13, 45), hm(14, 15)), (hm(10, 0), hm(10, 14)),
                           (hm(16, 45), hm(17, 5))] {
            suite.expect(revised(d, p, .move(TTSpan(from, to), .other), now) == nil,
                         "break guards: not to \(TTFormat.clock(from))")
        }
        d.addWork(from: hm(12, 0), to: hm(12, 15), note: "Telefonat")
        suite.expect(revised(d, p, .remove(.other), now) == nil, "break guards: changed since it was shown")
        var early = TTDay(date: date(16))
        early.addPeriod(from: hm(6, 0), to: hm(6, 30))
        early.addPeriod(from: hm(7, 15), to: hm(9, 0))
        let fixed = changeLunch(suite, early, .remove(.other), "break across the frame")
        suite.expect(fixed.work.first?.span == TTSpan(hm(6, 30), hm(7, 15)), "break across the frame: becomes work")
        suite.expect(fixed.record(s)?.workSecs == hm(2, 0), "break across the frame: counts from 07:00")
        suite.expect(fixed.actualSpans(s) == [TTSpan(hm(6, 0), hm(9, 0))], "break across the frame: one span")
    }

    private static func consistencyPauseConflictsDoNotRewindHalfAnEdit(_ suite: TestSuite) {
        let d = lockedLunch()
        var moved = changeLunch(suite, d, .move(TTSpan(hm(14, 0), hm(14, 30)), .call), "break conflict")
        let (before, after) = (TTCorrections.of(d), TTCorrections.of(moved))
        moved.addWork(from: hm(12, 0), to: hm(13, 0), note: "Meeting")
        let external = moved
        if case .refused = rewind(&moved, after, before) {} else {
            suite.expect(false, "break conflict: undo is refused as a whole")
        }
        suite.expect(moved == external, "break conflict: the day stays")
    }

    private static func consistencyAutomaticPauseWindowsWithSeconds(_ suite: TestSuite) {
        var wrong: [String] = []
        for sec in [0, 1, 37, 59] {
            var d = lockedLunch()
            d.periods[0].to += sec
            d.periods[1].from += 59 - sec
            let old = d.pauseEntries(s)[0]
            for from in stride(from: hm(9, 0), through: hm(15, 0), by: 300) {
                for minutes in [15, 20, 45, 70] {
                    let span = old.editedSpan(from: from, to: from + minutes * 60, minPause: s.rules(d.date).minPause)
                    let what = "\(sec) s, \(TTFormat.clock(from)), \(minutes) min"
                    guard let fixed = revised(d, old, .move(span, .call), at(17, 8, 0)) else {
                        wrong.append("\(what): refused")
                        continue
                    }
                    let r = fixed.record(s)
                    let overlaps = fixed.work.contains { w in d.periods.contains { $0.from < w.to && w.from < $0.to } }
                    if fixed.periods != d.periods || fixed.pauses(s) != [span] || r?.shownPauseSecs != minutes * 60
                        || r?.shownWorkSecs != hm(9, 0) - minutes * 60 || overlaps
                        || TTCorrections.inconsistency(fixed) != nil {
                        wrong.append(what)
                    }
                }
            }
        }
        suite.expect(wrong.isEmpty, "break with seconds: \(wrong.count) wrong, first \(wrong.first ?? "")")
    }

    private static func consistencyPauseCannotCrossAnExistingBoundary(_ suite: TestSuite) {
        for start in [true, false] {
            var d = TTDay(date: date(16))
            d.addPeriod(from: hm(9, 0), to: hm(17, 0))
            let bound = start ? hm(9, 0) : hm(17, 0)
            if start { d.setStart(bound) } else { d.setEnd(bound) }
            d.addWork(from: bound - 1800, to: bound + 1800, note: "Telefonat")
            let now = at(17, 12, 0)
            suite.expect(refusal(d, .addBreak(bound - 900, bound + 900), now) != nil, "break over a bound: refused")
            d.addBreak(from: hm(12, 0), to: hm(12, 30))
            let change = TTPauseChange.move(TTSpan(bound - 900, bound + 900), .other)
            suite.expect(refusal(d, .pause(d.pauseEntries(s)[0], change), now) != nil,
                         "break moved over a bound: refused")
        }
    }

    private static func consistencyEveryOfferedPauseSurvivesHistoryAndMarkdown(_ suite: TestSuite) {
        let now = at(17, 10, 0)
        var checked = 0
        var wrong: [String] = []
        for offset in [0, 1, 59] {
            var d = TTDay(date: date(16))
            d.addPeriod(from: hm(8, 0), to: hm(18, 0))
            d.setStart(hm(9, 0) + offset)
            d.setEnd(hm(17, 0) + offset)
            d.addWork(from: hm(6, 0), to: hm(10, 0), note: "Telefonat")
            d.addWork(from: hm(16, 30), to: hm(23, 0), note: "Meeting")
            d.addBreak(from: hm(12, 0), to: hm(12, 30))
            let before = TTCorrections.of(d)
            for w in d.breakWindows(s, now: now, running: false) {
                for from in stride(from: w.from, through: w.to - 900, by: 300) {
                    var saved = d
                    let allowed = refusal(d, .addBreak(from, from + 900), now) == nil
                    saved.addBreak(from: from, to: from + 900)
                    let after = TTCorrections.of(saved)
                    let valid = TTCorrections.inconsistency(saved) == nil
                    let undone = rewind(&saved, after, before) == .done && saved == d
                    let redone = rewind(&saved, before, after) == .done
                    let imported = reimported(saved, now)
                    if !allowed || !valid || !undone || !redone || !imported.skipped.isEmpty || imported.days != [saved] {
                        wrong.append("\(offset) s, \(TTFormat.clock(from))")
                    }
                    checked += 1
                }
            }
        }
        suite.expect(checked > 500, "offered breaks: \(checked) checked")
        suite.expect(wrong.isEmpty, "offered breaks: \(wrong.count) wrong, first \(wrong.first ?? "")")
    }

    private static func boundsMayTouchButNotSplitManualPauses(_ suite: TestSuite) {
        var day = TTDay(date: date(16))
        day.addPeriod(from: hm(8, 0), to: hm(17, 0))
        day.addBreak(from: hm(12, 0), to: hm(13, 0))
        let now = at(17, 12, 0)
        for edit in [TTEdit.setStart(hm(12, 0)), .setStart(hm(12, 30)), .setEnd(hm(12, 30)), .setEnd(hm(13, 0))] {
            suite.expect(refusal(day, edit, now)?.contains("Pause") == true, "bounds in a break: \(edit) refused")
        }
        suite.expect(refusal(day, .setStart(hm(13, 0)), now) == nil, "bounds at a break: a start after it")
        suite.expect(refusal(day, .setEnd(hm(12, 0)), now) == nil, "bounds at a break: an end before it")
    }

    // MARK: Undo while recording goes on

    private static func delayedUndoResumesTheBreakWithoutInterimWork(_ suite: TestSuite) {
        let now = at(16, 13, 0)
        let later = at(16, 13, 21)
        var t = tracker()
        t.start(at(16, 8, 0))
        t.takeBreak(at(16, 12, 0))
        var day = t.snapshot(now)[0]
        let before = corrections(day, live: t.status(now), suspendedAt: hm(13, 0))
        day.setEnd(hm(12, 0))
        let after = TTCorrections.of(day)
        t.replaceDays([day], settings: s, now: now)
        suite.expect(t.start(at(16, 13, 1)), "delayed undo: recording goes on after the end")
        var interim: [TTSpan] = []
        var saved = t.snapshot(later)[0]
        suite.expect(saved.periods.count == 2, "delayed undo: two periods")
        let result = history(&saved, after, before, t.status(later), redo: false, &interim)
        suite.expect(result.rewind == .done && result.restore == before.live, "delayed undo: the break goes on")
        t.replaceDays([saved], settings: s, now: later)
        t.resumeActivity(result.restore, now: later, locked: false)
        suite.expect(t.onBreak && t.today(later).workSecs == hm(4, 0), "delayed undo: on the break again")
        suite.expect(t.snapshot(later)[0].periods == [TTSpan(hm(8, 0), hm(12, 0))], "delayed undo: no time in between")
    }

    private static func undoRemovedMeetingResumesAndRedoDiscardsItsGrowth(_ suite: TestSuite) {
        let now = at(16, 13, 0)
        let later = at(16, 13, 21)
        var t = tracker()
        t.start(at(16, 8, 0))
        t.goAway(at(16, 12, 0), activity: .meeting)
        let before = corrections(t.snapshot(now)[0], live: t.status(now), suspendedAt: hm(13, 0))
        suite.expect(t.removeWork(date(16), from: hm(12, 0), to: hm(13, 0), now: now), "removed meeting: it ran")
        t.start(now)
        let after = TTCorrections.of(t.snapshot(now)[0])
        var interim: [TTSpan] = []
        var saved = t.snapshot(later)[0]
        // A break begun by hand since must not give way to the earlier meeting;
        // the time in between stays then.
        var changed = saved
        let other = history(&changed, after, before, .onBreak(since: at(16, 13, 20)), redo: false, &interim)
        suite.expect(other.restore == nil && changed.periods == saved.periods, "removed meeting: a new break stays")
        let undone = history(&saved, after, before, t.status(later), redo: false, &interim)
        suite.expect(undone.rewind == .done && undone.restore == before.live, "removed meeting: undone")
        t.replaceDays([saved], settings: s, now: later)
        t.resumeActivity(undone.restore, now: later, locked: false)
        let end = at(16, 13, 30)
        suite.expect(t.status(end) == before.live, "removed meeting: it goes on")
        var grown = t.snapshot(end)[0]
        suite.expect(grown.work.first?.to == hm(13, 30) && grown.periods == [TTSpan(hm(8, 0), hm(12, 0))],
                     "removed meeting: it grows on")
        let redone = history(&grown, before, after, t.status(end), redo: true, &interim)
        suite.expect(redone.rewind == .done && redone.restore == .running, "removed meeting: redone")
        suite.expect(grown.periods == [TTSpan(hm(8, 0), hm(12, 0)), TTSpan(hm(13, 0), hm(13, 21))],
                     "removed meeting: the time in between is back")
        suite.expect(grown.record(s)?.shownWorkSecs == hm(4, 21), "removed meeting: working time after redo")
        t.replaceDays([grown], settings: s, now: end)
        t.discardAway(end, locked: false)
        suite.expect(t.status(end) == .running && t.snapshot(at(16, 13, 40))[0].work.isEmpty,
                     "removed meeting: recording again")
    }

    private static func consistencyHistoryRoundtripsWithTwoDatabaseConnections(_ suite: TestSuite) {
        TimeTrackingStoreTests.withDirectory(suite, "history") { dir in
            let menu = try TimeTrackingStoreTests.open(dir)
            let ui = try TimeTrackingStoreTests.open(dir)
            var t = tracker()
            let today = date(16)
            let removed = at(16, 13, 0)
            func save(_ now: TTDateTime) throws { try t.save(now) { try menu.saveDays($0, removed: $1, now: now) } }
            t.start(at(16, 8, 0))
            t.goAway(at(16, 12, 0), activity: .meeting)
            try save(removed)
            var before = TTCorrections.of(try ui.load()[0])
            let live = t.status(removed)
            suite.expect(t.removeWork(today, from: hm(12, 0), to: hm(13, 0), now: removed), "two connections: removed")
            t.start(removed)
            try save(removed)
            var after = TTCorrections.of(try ui.load()[0])
            TTCorrections.trackRemoval(before: &before, after: &after, live: live, current: t.status(removed), now: removed)
            var interim: [TTSpan] = []
            // First 21 minutes without a lock, then several periods with a real gap.
            for minute in [21, 22, 53, 54] {
                if minute == 53 {
                    t.stop(at(16, 13, 25), reason: .locked)
                    t.start(at(16, 13, 45))
                }
                let check = at(16, 13, minute)
                try save(check)
                let original = try ui.load()
                let credited = t.today(check).workSecs
                suite.expect(credited == hm(4, minute - (minute >= 53 ? 20 : 0)), "two connections: working time at \(minute)")
                for redo in [false, true] {
                    var effect: TTStatus?
                    let (done, target) = redo ? (before, after) : (after, before)
                    try ui.editDay(today, now: check) { day in
                        let result = history(&day, done, target, t.status(check), redo: redo, &interim)
                        suite.expect(result.rewind == .done, "two connections: \(redo ? "redo" : "undo") at \(minute)")
                        effect = result.restore
                    }
                    suite.expect(menu.changedExternally(), "two connections: noticed")
                    t.replaceDays(try menu.load(), settings: s, now: check)
                    if redo {
                        suite.expect(effect == .running, "two connections: recording again")
                        t.discardAway(check, locked: false)
                    } else {
                        suite.expect(effect == live, "two connections: the meeting again")
                        t.resumeActivity(effect, now: check, locked: false)
                    }
                    try save(check)
                }
                suite.expect(try ui.load() == original && t.today(check).workSecs == credited,
                             "two connections: as before after undo and redo at \(minute)")
            }
        }
    }

    private static func consistencyUndoEarlierCallDuringAGrowingMeeting(_ suite: TestSuite) {
        let now = at(16, 13, 0)
        var day = TTDay(date: date(16))
        day.addWork(from: hm(9, 0), to: hm(9, 30), note: "Telefonat")
        var t = tracker([day])
        t.start(at(16, 10, 0))
        t.goAway(at(16, 12, 0), activity: .meeting)
        var before = TTCorrections.of(t.snapshot(now)[0])
        let live = t.status(now)
        suite.expect(!t.removeWork(date(16), from: hm(9, 0), to: hm(9, 30), now: now), "earlier call: not the running one")
        var after = TTCorrections.of(t.snapshot(now)[0])
        TTCorrections.trackRemoval(before: &before, after: &after, live: live, current: t.status(now), now: now)
        var interim: [TTSpan] = []
        for (redo, minute) in [(false, 21), (true, 22), (false, 23)] {
            let time = at(16, 13, minute)
            var d = t.snapshot(time)[0]
            let result = history(&d, redo ? before : after, redo ? after : before, live, redo: redo, &interim)
            suite.expect(result.rewind == .done && result.restore == nil, "earlier call: step at \(minute)")
            suite.expect(d.work.count == (redo ? 1 : 2) && d.work.last?.to == time.secs, "earlier call: the meeting grows")
            t.replaceDays([d], settings: s, now: time)
            suite.expect(t.status(time) == live, "earlier call: the meeting goes on")
        }
    }

    private static func consistencyPauseAndOngoingMeetingSurviveSqliteAndHistory(_ suite: TestSuite) {
        TimeTrackingStoreTests.withDirectory(suite, "pause") { dir in
            let menu = try TimeTrackingStoreTests.open(dir)
            let ui = try TimeTrackingStoreTests.open(dir)
            let now = at(16, 15, 0)
            var d = lockedLunch()
            d.periods[1].to = hm(14, 0)
            var t = tracker([d])
            func save(_ now: TTDateTime) throws { try t.save(now) { try menu.saveDays($0, removed: $1, now: now) } }
            t.goAway(at(16, 14, 0), activity: .meeting)
            try save(now)
            let live = t.status(now)
            let original = try ui.load()[0]
            let before = corrections(original, live: live)
            let pause = original.pauseEntries(s)[0]
            try ui.editDay(d.date, now: now) { day in
                day = revised(day, pause, .move(TTSpan(hm(12, 15), hm(12, 45)), .call), now, running: true) ?? day
            }
            let after = corrections(try ui.load()[0], live: live)
            suite.expect(before != after, "break beside a meeting: changed")
            t.replaceDays(try menu.load(), settings: s, now: now)
            var interim: [TTSpan] = []
            for minute in 1...6 {
                let later = at(16, 15, minute)
                try save(later)
                let redo = minute % 2 == 0
                try ui.editDay(d.date, now: later) { day in
                    let r = history(&day, redo ? before : after, redo ? after : before, live, redo: redo, &interim)
                    suite.expect(r.rewind == .done && r.restore == nil, "break beside a meeting: step \(minute)")
                }
                let loaded = try menu.load()
                suite.expect(loaded[0].periods == d.periods, "break beside a meeting: the recorded time stays")
                suite.expect(loaded[0].record(s)?.shownPauseSecs == (redo ? 1800 : 3600), "break beside a meeting: its length")
                suite.expect(loaded[0].work.last?.to == later.secs, "break beside a meeting: the meeting grows")
                t.replaceDays(loaded, settings: s, now: later)
                suite.expect(t.status(later) == live, "break beside a meeting: it goes on")
            }
        }
    }

    private static func undoCloseRestoresBreakOrMeetingAndRedoClosesAgain(_ suite: TestSuite) {
        let since = at(16, 12, 0)
        let now = at(16, 13, 0)
        let later = at(16, 13, 10)
        for live in [TTStatus.onBreak(since: since), .away(since: since, activity: .meeting)] {
            var d = TTDay(date: date(16))
            d.addPeriod(from: hm(8, 0), to: hm(12, 0))
            var t = tracker([d])
            t.resumeActivity(live, now: now, locked: false)
            d = t.snapshot(now)[0]
            let before = corrections(d, live: live)
            let end = try? TTTracker.closingTime(hm(13, 0), pause: live.breakStart(d.date), start: d.start).get()
            d.setEnd(end)
            let after = TTCorrections.of(d)
            t.replaceDays([d], settings: s, now: now)
            suite.expect(end != nil && t.status(now) == .closed, "undo close: closed")
            suite.expect(rewind(&d, after, before) == .done, "undo close: undone")
            t.replaceDays([d], settings: s, now: now)
            t.resumeActivity(before.activityToRestore(after), now: now, locked: false)
            suite.expect(t.status(later) == live, "undo close: \(live.line) goes on")
            d = t.snapshot(later)[0]
            suite.expect(rewind(&d, before, after) == .done, "undo close: redone")
            t.replaceDays([d], settings: s, now: later)
            suite.expect(t.status(later) == .closed, "undo close: closed again")
        }
    }

    private static func undoAndRedoPreserveAGrowingMeeting(_ suite: TestSuite) {
        let start = at(16, 13, 0)
        for (pause, from) in [(true, at(16, 12, 45)), (false, at(16, 12, 45)), (true, start), (false, start)] {
            var day = TTDay(date: date(16))
            day.addWork(from: hm(12, 0), to: hm(13, 0), note: "Meeting")
            var t = tracker([day])
            let ongoing = TTStatus.away(since: at(16, 12, 0), activity: .meeting)
            t.resumeActivity(ongoing, now: start, locked: false)
            let before = corrections(day, live: ongoing)
            if pause {
                day.addBreak(from: hm(12, 15), to: from.secs)
            } else {
                day.setStart(from.secs)
            }
            let cut = TTStatus.away(since: from, activity: .meeting)
            let after = corrections(day, live: cut)
            t.replaceDays([day], settings: s, now: start)
            let later = at(16, 13, 10)
            var grown = t.snapshot(later)[0]
            t.replaceDays([grown], settings: s, now: later)
            let what = "growing meeting (\(pause ? "break" : "start") until \(TTFormat.clock(from.secs)))"
            suite.expect(rewind(&grown, after, before) == .done, "\(what): undone")
            t.replaceDays([grown], settings: s, now: later)
            suite.expect(t.status(later) == ongoing && t.today(later).workSecs == hm(1, 10), "\(what): whole again")
            suite.expect(rewind(&grown, before, after) == .done, "\(what): redone")
            t.replaceDays([grown], settings: s, now: later)
            suite.expect(t.status(later) == cut, "\(what): cut again")
            suite.expect(t.today(later).workSecs == hm(13, 10) - from.secs + (pause ? hm(0, 15) : 0), "\(what): counts")
        }
    }

    private static func undoAndRedoClearingAnActiveFreeDay(_ suite: TestSuite) {
        let since = at(21, 11, 0)
        let later = at(21, 12, 5)
        for (live, away) in [(TTStatus.away(since: since, activity: .meeting), true), (.onBreak(since: since), false)] {
            var day = TTDay(date: since.date)
            day.freeDay = .counted
            day.addPeriod(from: hm(9, 0), to: hm(11, 0))
            if away { day.addWork(from: hm(11, 0), to: hm(12, 0), note: "Meeting") }
            var before = TTCorrections.whole(day)
            before.live = live
            var empty = TTDay(date: since.date)
            empty.freeDay = .stopped
            let after = TTCorrections.whole(empty)
            var t = tracker([empty])
            t.resumeActivity(live, now: later, locked: false)
            suite.expect(t.status(later) == .freeDay, "cleared free day: stays off")
            suite.expect(rewind(&empty, after, before) == .done, "cleared free day: undone")
            t.replaceDays([empty], settings: s, now: later)
            t.resumeActivity(before.live, now: later, locked: false)
            suite.expect(t.status(later) == live, "cleared free day: \(live.line) goes on")
            var current = t.snapshot(later)[0]
            suite.expect(rewind(&current, before, after) == .done && TTCorrections.whole(current) == after,
                         "cleared free day: redone")
        }
    }
}
