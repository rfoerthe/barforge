// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation

/// Days and times of day as `Date` for the pickers: local wall-clock time in
/// the Gregorian calendar, like `TTDateTime(local:timeZone:)`.
enum RecordsTime {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    /// 24 hours in every language, as in the table.
    static var locale: Locale {
        Locale(identifier: L10n.shared.language == .de ? "de_DE" : "en_GB")
    }

    /// `secs` on the day `date`, up to the midnight at its end.
    static func date(_ date: TTDate, _ secs: Int) -> Date {
        if secs >= TTLimits.dayEnd { return self.date(date.adding(days: 1), 0) }
        let s = Swift.max(secs, 0)
        let components = DateComponents(year: date.year, month: date.month, day: date.day, hour: s / 3600,
                                        minute: s % 3600 / 60)
        return calendar.date(from: components) ?? Date()
    }

    /// Seconds since midnight of a picked time, down to the shown minute.
    static func secs(_ value: Date) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: value)
        return (c.hour ?? 0) * 3600 + (c.minute ?? 0) * 60
    }

    /// The same from the end field of a past day, where 00:00 stands for the
    /// midnight at the end of the day.
    static func endSecs(_ value: Date, pastDay: Bool) -> Int {
        let at = secs(value)
        return pastDay && at == 0 ? TTLimits.dayEnd : at
    }

    static func day(_ value: Date) -> TTDate {
        TTDateTime(local: value, timeZone: calendar.timeZone).date
    }
}
