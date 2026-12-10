// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Power Management M2: the timeline built from recorded events, the
/// recorder's decisions and the history store.
extension PowerManagementTests {
    static func history(_ suite: TestSuite) {
        timeline(suite)
        timelineDays(suite)
        recording(suite)
        store(suite)
    }

    // MARK: Helpers

    /// 2026-03-28 00:00 in Berlin, the day before the clocks go forward.
    private static let berlin: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()
    private static let base = berlin.date(from: DateComponents(year: 2026, month: 3, day: 28))!

    /// `base` plus minutes.
    private static func t(_ minutes: Double) -> Date { base.addingTimeInterval(minutes * 60) }

    private static func e(_ minutes: Double, _ kind: PMEventKind, _ detail: String? = nil,
                          _ source: PMEventSource = .recorder) -> PMEvent {
        PMEvent(at: t(minutes), kind: kind, detail: detail, source: source)
    }

    /// Heartbeats every five minutes in `(from, to]`.
    private static func beats(_ from: Double, _ to: Double) -> [PMEvent] {
        stride(from: from + 5, through: to, by: 5).map { e($0, .heartbeat) }
    }

    private typealias Span<V> = (from: Double, to: Double, value: V)

    /// The lane as minutes since `base`, easy to compare.
    private static func minutes<V>(_ lane: [PMInterval<V>]) -> [Span<V>] {
        lane.map { ($0.start.timeIntervalSince(base) / 60, $0.end.timeIntervalSince(base) / 60, $0.value) }
    }

    private static func same<V: Equatable>(_ lane: [PMInterval<V>], _ expected: [Span<V>]) -> Bool {
        let actual = minutes(lane)
        return actual.count == expected.count
            && zip(actual, expected).allSatisfy { $0.from == $1.from && $0.to == $1.to && $0.value == $1.value }
    }

    private static func states(_ events: [PMEvent], _ from: Double, _ to: Double, now: Double? = nil) -> [PMInterval<PMState>] {
        PMTimeline.lanes(events, from: t(from), to: t(to), now: t(now ?? to)).states
    }

    /// Sorted, gap-free and without empty or equal neighbours.
    private static func wellFormed<V: Equatable>(_ lane: [PMInterval<V>]) -> Bool {
        lane.allSatisfy { $0.start < $0.end }
            && zip(lane, lane.dropFirst()).allSatisfy { $0.end == $1.start && $0.value != $1.value }
    }

    // MARK: Timeline

    private static func timeline(_ suite: TestSuite) {
        let day = [e(0, .appStart), e(10, .lock), e(20, .unlock), e(30, .displayOff), e(40, .sleep),
                   e(100, .wake), e(100, .displayOn)] + beats(100, 120)
        suite.expect(same(states(day, 0, 120), [(0, 10, .active), (10, 20, .locked), (20, 30, .active),
                                                (30, 40, .displayOff), (40, 100, .sleep), (100, 120, .active)]),
                     "lock, display sleep, sleep and wake become states")
        suite.expect(same(states(day, 15, 50), [(15, 20, .locked), (20, 30, .active), (30, 40, .displayOff),
                                                (40, 50, .sleep)]),
                     "the lanes are clipped to the range asked for")
        suite.expect(same(states(day, 0, 300, now: 60), [(0, 10, .active), (10, 20, .locked), (20, 30, .active),
                                                         (30, 40, .displayOff), (40, 60, .sleep)]),
                     "nothing is drawn after now")
        suite.expect(same(states([e(10, .lock)] + [e(5, .appStart)], 0, 20),
                          [(0, 5, .unknown), (5, 10, .active), (10, 20, .locked)]),
                     "before the first start nothing is known")
        suite.expect(PMState.allCases.filter(\.isAwake) == [.active, .locked, .displayOff],
                     "only active, locked and display off count as awake for blockers and held displays")
        suite.expect(PMState.allCases.filter(\.canBeBlocked) == [.active, .locked, .displayOff, .unknown],
                     "the Blocked lane also shows blockers where nothing is known about the state")

        // Barforge crashed: the last heartbeat plus one interval, then unknown.
        let crash = [e(0, .appStart), e(5, .heartbeat)]
        suite.expect(same(states(crash, 0, 60), [(0, 10, .active), (10, 60, .unknown)]),
                     "silence while awake after a crash becomes unknown")
        suite.expect(same(states(crash, 0, 11), [(0, 11, .active)]),
                     "a heartbeat that is merely due is not yet silence")
        suite.expect(same(states([e(0, .appStart), e(5, .heartbeat), e(30, .lock)], 0, 35),
                          [(0, 10, .active), (10, 30, .unknown), (30, 35, .locked)]),
                     "a row after a hang makes the state known again")
        suite.expect(same(states([e(0, .appStart), e(5, .sleep)], 0, 600), [(0, 5, .active), (5, 600, .sleep)]),
                     "silence while asleep is normal")

        // A run of heartbeats in one row: Barforge was alive all along.
        let run = [e(0, .appStart), e(1, .displayOff), PMEvent.heartbeat(at: t(600), since: t(3))]
        suite.expect(same(states(run, 0, 600), [(0, 1, .active), (1, 600, .displayOff)]),
                     "a run of heartbeats kept in one row is no silence")
        suite.expect(same(states(run + [e(300, .displayOn, nil, .log)], 0, 600),
                          [(0, 1, .active), (1, 300, .displayOff), (300, 600, .active)]),
                     "a log event inside a run of heartbeats is no sign of silence before it")
        suite.expect(same(states(run, 0, 700, now: 700), [(0, 1, .active), (1, 605, .displayOff), (605, 700, .unknown)]),
                     "silence after the last beat of a run still becomes unknown")
        suite.expect(same(states([e(0, .appStart), e(1, .displayOff), e(600, .heartbeat)], 0, 600),
                          [(0, 1, .active), (1, 6, .displayOff), (6, 600, .unknown)]),
                     "an old heartbeat row without its run start still reads as silence")
        suite.expect(PMEvent.heartbeat(at: t(600), since: t(3)).beatingSince == t(3)
                     && e(600, .heartbeat).beatingSince == nil
                     && PMEvent.heartbeat(at: t(3), since: t(3)).beatingSince == nil
                     && e(600, .lock, "123").beatingSince == nil,
                     "only a heartbeat row knows when its run began, and only a run that lasted")
        suite.expect(PMTimeline.expandingHeartbeats([PMEvent.heartbeat(at: t(12), since: t(0))]).map(\.at)
                     == [t(0), t(5), t(10), t(12)],
                     "a run is spelled out as one beat per interval up to its last beat")

        // Quit, shut down, booted, started.
        let reboot = [e(0, .appStart), e(10, .shutdown), e(10, .appStop), e(30, .boot), e(32, .appStart)]
        suite.expect(same(states(reboot, 0, 40), [(0, 10, .active), (10, 30, .off), (30, 32, .unknown),
                                                  (32, 40, .active)]),
                     "a shutdown is off until the boot, then unknown until Barforge starts")
        suite.expect(same(states([e(0, .appStart), e(5, .shutdown), e(10, .heartbeat)], 0, 12),
                          [(0, 5, .active), (5, 10, .off), (10, 12, .active)]),
                     "a heartbeat after a cancelled shutdown ends the off time")
        suite.expect(same(states([e(0, .appStart), e(5, .appStop)], 0, 20), [(0, 5, .active), (5, 20, .unknown)]),
                     "after a quit nothing is known")
        let imported = [e(0, .appStop), e(10, .sleep, nil, .log), e(20, .wake, nil, .log)]
        suite.expect(same(states(imported, 0, 25), [(0, 10, .unknown), (10, 20, .sleep), (20, 25, .active)]),
                     "sleep and wake from the log fill an unknown stretch")
        suite.expect(same(states([e(0, .appStart), e(5, .lock, "session"), e(8, .darkWake, nil, .log),
                                  e(9, .sleep, nil, .log)], 0, 10),
                          [(0, 5, .active), (5, 8, .locked), (8, 9, .darkWake), (9, 10, .sleep)]),
                     "DarkWake is a state of its own")

        // The clock was set back: rows written later carry earlier times.
        let setBack = [e(0, .appStart), e(30, .lock), e(20, .unlock), e(25, .displayOff), e(35, .displayOn)]
        let lane = states(setBack, 0, 40)
        suite.expect(wellFormed(lane) && lane.first?.start == t(0) && lane.last?.end == t(40),
                     "a clock set back still gives sorted, non-overlapping intervals")
        suite.expect(PMTimeline.lanes(setBack, from: t(10), to: t(5), now: t(40)) == PMTimeline.Lanes(states: [], power: []),
                     "an empty range has no intervals")

        // Power source.
        let power = [e(0, .appStart), e(0, .powerSource, "battery 80"), e(10, .powerSource, "battery 60"),
                     e(20, .powerSource, "ac 75"), e(30, .appStop)]
        let powerLane = PMTimeline.lanes(power, from: t(0), to: t(40), now: t(40)).power
        suite.expect(same(powerLane, [(0, 20, .battery), (20, 30, .ac), (30, 40, nil)]),
                     "the power lane follows the source, not the charge, and is unknown when Barforge is not running")
        suite.expect(PMPowerReading(detail: "battery 54") == PMPowerReading(source: .battery, charge: 54)
                     && PMPowerReading(detail: "ac") == PMPowerReading(source: .ac)
                     && PMPowerReading(detail: "solar 3") == nil && PMPowerReading(detail: nil) == nil
                     && PMPowerReading(source: .ups, charge: 9).detail == "ups 9",
                     "power readings round-trip through the event detail")
    }

    private static func timelineDays(_ suite: TestSuite) {
        let spring = PMTimeline.day(containing: t(24 * 60 + 12 * 60), calendar: berlin)
        let autumn = PMTimeline.day(containing: berlin.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 12))!,
                                    calendar: berlin)
        let plain = PMTimeline.day(containing: t(12 * 60), calendar: berlin)
        suite.expect(spring.duration == 23 * 3600 && autumn.duration == 25 * 3600 && plain.duration == 24 * 3600
                     && plain.start == base,
                     "a day is 23 or 25 hours when the clocks change")

        // Asleep across midnight, and the day of the change.
        let night = [e(23 * 60, .appStart), e(23 * 60 + 5, .sleep), e(24 * 60 + 7 * 60, .wake)]
            + beats(24 * 60 + 7 * 60, 24 * 60 + 7 * 60 + 20)
        let first = PMTimeline.lanes(night, from: plain.start, to: plain.end, now: spring.end).states
        suite.expect(same(first, [(0, 23 * 60, .unknown), (23 * 60, 23 * 60 + 5, .active),
                                  (23 * 60 + 5, 24 * 60, .sleep)]),
                     "the first day ends asleep at midnight")
        let second = PMTimeline.lanes(night, from: spring.start, to: spring.end, now: t(24 * 60 + 7 * 60 + 20)).states
        suite.expect(same(second, [(24 * 60, 24 * 60 + 7 * 60, .sleep), (24 * 60 + 7 * 60, 24 * 60 + 7 * 60 + 20, .active)]),
                     "the next day starts asleep at midnight, across the clock change")

        // Away for a long weekend.
        let weekend = [e(0, .appStart), e(10, .sleep), e(3 * 1440, .wake)]
        let middle = PMTimeline.lanes(weekend, from: t(1440), to: t(2 * 1440), now: t(3 * 1440)).states
        suite.expect(same(middle, [(1440, 2 * 1440, .sleep)]), "a day spent asleep is one interval")

        let now = Date(timeIntervalSince1970: 1_800_000_000)
        suite.expect(PMTimeline.retentionCutoff(now: now) == now.addingTimeInterval(-31 * 86_400),
                     "the history keeps a day more than it shows")
    }

    // MARK: Recording

    private static func recording(_ suite: TestSuite) {
        let boot = t(100)
        let now = t(110)
        suite.expect(PMRecording.startEvents(last: nil, bootTime: boot, now: now)
                     == [PMEvent(at: boot, kind: .boot), PMEvent(at: now, kind: .appStart)],
                     "the first recording notes the boot")
        suite.expect(PMRecording.startEvents(last: e(50, .heartbeat), bootTime: boot, now: now)
                     == [PMEvent(at: t(50), kind: .shutdown, detail: "inferred"), PMEvent(at: boot, kind: .boot),
                         PMEvent(at: now, kind: .appStart)],
                     "a reboot after the Mac was last seen awake infers a shutdown")
        suite.expect([PMEventKind.sleep, .appStop, .shutdown].allSatisfy { kind in
            PMRecording.startEvents(last: e(50, kind), bootTime: boot, now: now)
                == [PMEvent(at: boot, kind: .boot), PMEvent(at: now, kind: .appStart)]
        }, "no shutdown is inferred after a sleep, a quit or a shutdown")
        suite.expect(PMRecording.startEvents(last: e(105, .appStop), bootTime: boot, now: now)
                     == [PMEvent(at: now, kind: .appStart)]
                     && PMRecording.startEvents(last: e(50, .heartbeat), bootTime: nil, now: now)
                     == [PMEvent(at: now, kind: .appStart)],
                     "a restart of Barforge alone is no boot")

        var recorded = PMSnapshot.afterStart
        let away = PMSnapshot(displayOn: false, screenLocked: false, sessionAway: true,
                              power: PMPowerReading(source: .battery, charge: 50))
        suite.expect(PMRecording.update(&recorded, with: away, at: now)
                     == [PMEvent(at: now, kind: .displayOff), PMEvent(at: now, kind: .lock, detail: "session"),
                         PMEvent(at: now, kind: .powerSource, detail: "battery 50")]
                     && recorded == away,
                     "changes become events, a session switch is a lock with a note")
        suite.expect(PMRecording.update(&recorded, with: away, at: now).isEmpty, "no change, no event")
        var locked = away
        locked.screenLocked = true
        suite.expect(PMRecording.update(&recorded, with: locked, at: now).isEmpty,
                     "locking the screen while switched away changes nothing shown")

        var drift = away
        drift.power = PMPowerReading(source: .battery, charge: 48)
        suite.expect(PMRecording.update(&recorded, with: drift, at: now).isEmpty && recorded.power?.charge == 50,
                     "a small change of charge is not written")
        drift.power = PMPowerReading(source: .battery, charge: 45)
        suite.expect(PMRecording.update(&recorded, with: drift, at: now)
                     == [PMEvent(at: now, kind: .powerSource, detail: "battery 45")],
                     "a slow drift is written once it adds up")
        drift.power = nil
        suite.expect(PMRecording.update(&recorded, with: drift, at: now).isEmpty && recorded.power?.charge == 45,
                     "an unreadable power source writes nothing")

        let ac = PMPowerReading(source: .ac)
        suite.expect(PMRecording.powerChanged(from: nil, to: ac)
                     && PMRecording.powerChanged(from: PMPowerReading(source: .battery, charge: 80),
                                                 to: PMPowerReading(source: .ac, charge: 80))
                     && !PMRecording.powerChanged(from: ac, to: ac)
                     && PMRecording.powerChanged(from: PMPowerReading(source: .ac, charge: 97),
                                                 to: PMPowerReading(source: .ac, charge: 100))
                     && !PMRecording.powerChanged(from: PMPowerReading(source: .ac, charge: 100),
                                                  to: PMPowerReading(source: .ac, charge: 100)),
                     "a new source, a first reading and a full battery are written")
    }

    // MARK: Store

    private static func withStore(_ suite: TestSuite, _ name: String, _ body: (PowerHistoryStore, URL) throws -> Void) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("powerhistory-test-\(name)-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try body(try PowerHistoryStore(directory: dir, container: dir), dir)
        } catch {
            suite.expect(false, "power history \(name): \(error)")
        }
    }

    private static func store(_ suite: TestSuite) {
        withStore(suite, "basics") { store, dir in
            let mode = try FileManager.default.attributesOfItem(atPath: store.fileURL.path)[.posixPermissions] as? Int
            suite.expect(mode == 0o600, "the power history is readable by its owner only")
            try store.append([e(0, .appStart), e(0, .powerSource, "ac 80")])
            try store.heartbeat(at: t(5))
            try store.heartbeat(at: t(10))
            suite.expect(try store.count() == 3 && store.lastEvent() == PMEvent.heartbeat(at: t(10), since: t(5)),
                         "a heartbeat after a heartbeat moves it and keeps when the run began")
            try store.append(e(12, .lock))
            try store.heartbeat(at: t(15))
            suite.expect(try store.count() == 5, "a heartbeat after another event is a new row")

            try store.setMeta("logImportedTo", "123")
            suite.expect(try store.meta("logImportedTo") == "123" && store.meta("missing") == nil, "meta values are kept")
            try store.setMeta("logImportedTo", nil)
            suite.expect(try store.meta("logImportedTo") == nil, "a meta value can be removed")

            let reopened = try PowerHistoryStore(directory: dir, container: dir)
            suite.expect(try reopened.count() == 5, "the history survives reopening")
            try reopened.clear()
            suite.expect(try reopened.count() == 0, "the history can be cleared")
        }

        withStore(suite, "heartbeat runs") { store, _ in
            try store.append([e(0, .appStart), e(1, .displayOff)])
            for minute in stride(from: 5.0, through: 600, by: 5) { try store.heartbeat(at: t(minute)) }
            suite.expect(try store.count() == 3 && store.lastEvent() == PMEvent.heartbeat(at: t(600), since: t(5)),
                         "hours of heartbeats share one row")
            let lanes = PMTimeline.lanes(try store.events(from: t(0), to: t(600)), from: t(0), to: t(600), now: t(600))
            suite.expect(same(lanes.states, [(0, 1, .active), (1, 600, .displayOff)]),
                         "hours of heartbeats in one row keep the state known")
            let early = PMTimeline.lanes(try store.events(from: t(0), to: t(300)), from: t(0), to: t(300), now: t(600))
            suite.expect(same(early.states, [(0, 1, .active), (1, 300, .displayOff)]),
                         "a range that ends inside a run of heartbeats reads the run")

            try store.heartbeat(at: t(620))
            suite.expect(try store.count() == 4 && store.lastEvent() == PMEvent.heartbeat(at: t(620), since: t(620)),
                         "a heartbeat after a hang begins a new run")
            try store.heartbeat(at: t(610))
            suite.expect(try store.count() == 5, "a heartbeat before the last one (clock set back) begins a new run")
        }

        withStore(suite, "old heartbeat rows") { store, _ in
            try store.append([e(0, .appStart), e(5, .heartbeat)])
            try store.heartbeat(at: t(10))
            suite.expect(try store.count() == 2 && store.lastEvent() == PMEvent.heartbeat(at: t(10), since: t(5)),
                         "a row without its run start begins the run at its own beat when it moves")
        }

        withStore(suite, "anchors") { store, _ in
            try store.append([e(0, .appStart), e(10, .lock), e(20, .appStop), e(30, .appStart), e(35, .heartbeat),
                              e(50, .sleep)])
            suite.expect(try store.events(from: t(32), to: t(40)).map(\.at) == [t(30), t(35)],
                         "a range is read from the last start before it")
            suite.expect(try store.events(from: t(25), to: t(31)).map(\.at) == [t(20), t(30)],
                         "a quit is an anchor too")
            suite.expect(try store.events(from: t(5), to: t(12)).map(\.at) == [t(0), t(10)],
                         "events at or after the end are left out")
            let lanes = PMTimeline.lanes(try store.events(from: t(32), to: t(60)), from: t(32), to: t(60), now: t(60))
            suite.expect(same(lanes.states, [(32, 40, .active), (40, 50, .unknown), (50, 60, .sleep)]),
                         "what the store returns is enough for the timeline")
        }

        withStore(suite, "cleanup") { store, _ in
            try store.append([e(0, .appStart), e(10, .shutdown), e(10, .appStop), e(20, .appStart),
                              e(30, .shutdown), e(30, .appStop)])
            suite.expect(try store.deleteEvents(kind: .shutdown, after: t(15)) == 1
                         && store.events(from: t(0), to: t(40)).filter { $0.kind == .shutdown }.map(\.at) == [t(10)],
                         "a shutdown since the boot is removed as a logout")
            try store.prune(before: t(15))
            suite.expect(try store.count() == 2 && store.events(from: t(0), to: t(40)).first == e(20, .appStart),
                         "pruning removes everything before the cutoff")
        }

        withStore(suite, "schema") { _, dir in
            let newer = try SQLiteDatabase(url: dir.appendingPathComponent(PowerHistoryStore.fileName))
            try newer.execute("PRAGMA user_version = 99")
            do {
                _ = try PowerHistoryStore(directory: dir, container: dir)
                suite.expect(false, "a newer power history is refused")
            } catch let error as PowerHistoryStoreError {
                suite.expect(error == .newerSchema(99), "a newer power history is refused")
            }
        }
    }
}
