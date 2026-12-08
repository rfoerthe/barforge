// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Brings the events of the system log together with Barforge's own
/// recording (docs/POWER-MANAGEMENT-PLAN.md, M3): the same moment seen twice
/// is kept once, with the reason from the log.
enum PMMerge {
    /// Two rows of the same kind this close together are one event.
    static let tolerance: TimeInterval = 3

    /// The kinds both sources see.
    static let sharedKinds: Set<PMEventKind> = [.sleep, .wake, .displayOn, .displayOff]

    struct Result: Equatable {
        /// The log events to store.
        var insert: [PMEvent]
        /// Recorder rows that get the log's reason: the row as stored, and the reason.
        var reasons: [Reason]
    }

    struct Reason: Equatable {
        var event: PMEvent
        var detail: String
    }

    /// `recorder`: the recorder rows around the log's time range.
    static func merge(log: [PMEvent], recorder: [PMEvent]) -> Result {
        var byKind: [PMEventKind: [PMEvent]] = [:]
        for event in recorder where event.source == .recorder && sharedKinds.contains(event.kind) {
            byKind[event.kind, default: []].append(event)
        }
        var used = Set<Int>()
        var result = Result(insert: [], reasons: [])
        for event in log {
            let candidates = byKind[event.kind] ?? []
            let match = candidates.indices
                .filter { !used.contains(index(event.kind, $0)) }
                .map { ($0, abs(candidates[$0].at.timeIntervalSince(event.at))) }
                .filter { $0.1 <= tolerance }
                .min { $0.1 < $1.1 }
            guard let match else {
                result.insert.append(event)
                continue
            }
            used.insert(index(event.kind, match.0))
            let own = candidates[match.0]
            if own.detail == nil, let detail = event.detail {
                result.reasons.append(Reason(event: own, detail: detail))
            }
        }
        return result
    }

    /// One number per (kind, position) for the set of matched rows.
    private static func index(_ kind: PMEventKind, _ position: Int) -> Int {
        (PMEventKind.allCases.firstIndex(of: kind) ?? 0) << 32 | position
    }
}
