// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import AppKit

/// What the inspector and the week view do with a break (`records.rs`
/// `edit_pause`): both open the same dialogs, and every change is one step to
/// undo.
extension RecordsModel {
    func breakAction(_ date: TTDate, _ action: TTBreakAction) {
        switch action {
        case let .add(span): showBreakDialog(date, span: span)
        case let .edit(pause): showBreakDialog(date, span: pause.span, original: pause)
        case let .remove(pause):
            // Without a lock in it nothing needs a reason: the original
            // activity applies again.
            if pause.automatic.isEmpty {
                save(date, .pause(pause, .remove(.other)), rebuild: true)
            } else {
                confirmBreakWork(date, pause, book: false)
            }
        case let .book(pause): confirmBreakWork(date, pause, book: true)
        }
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.alignment = .firstBaseline
        row.spacing = 6
        return row
    }

    private func reasonPopUp(_ activity: TTActivity) -> NSPopUpButton {
        let popup = NSPopUpButton()
        popup.addItems(withTitles: TTActivity.all.map { $0.label(texts) })
        popup.selectItem(at: TTActivity.all.firstIndex(of: activity) ?? 0)
        popup.setAccessibilityLabel(strings.reason)
        return popup
    }

    private func reason(_ popup: NSPopUpButton) -> TTActivity {
        TTActivity.all.indices.contains(popup.indexOfSelectedItem) ? TTActivity.all[popup.indexOfSelectedItem] : .other
    }

    /// Asks for the reason before a break becomes work away from the Mac:
    /// as a whole (`book`) or because the break goes (`confirm_pause_work`).
    private func confirmBreakWork(_ date: TTDate, _ pause: TTPause, book: Bool) {
        guard let window, window.attachedSheet == nil else { return }
        let s = strings
        let popup = reasonPopUp(book ? .meeting : .other)
        let fields = row([NSTextField(labelWithString: s.reason), popup])
        fields.setFrameSize(fields.fittingSize)
        let detail = book ? s.breakBookText
            : pause.manual.isEmpty ? s.breakRemoveAutomaticText : s.breakRemoveCombinedText
        let alert = NSAlert()
        alert.messageText = book ? s.editBookBreak : s.breakRemoveTitle
        alert.informativeText = String(format: s.breakWorkInfoFormat, TTRecords.longDate(date, s),
                                       TTWeekLayout.spanText(pause.span, TTWeekTexts.of(L10n.shared.language)), detail)
        alert.addButton(withTitle: book ? s.breakBookButton : s.editRemoveBreak)
        alert.addButton(withTitle: s.cancel).keyEquivalent = "\u{1b}"
        alert.accessoryView = fields
        alert.layout()
        alert.window.initialFirstResponder = popup
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self else { return }
            let activity = self.reason(popup)
            self.save(date, .pause(pause, book ? .book(activity) : .remove(activity)), rebuild: true)
        }
    }

    /// "Add Break" and "Change Break": from, to and, when parts of a lock can
    /// become free, the reason for the work in them. After an error it opens
    /// again with the same input (`show_break_dialog`).
    private func showBreakDialog(_ date: TTDate, span: TTSpan, original: TTPause? = nil,
                                 activity: TTActivity = .other, error: String? = nil) {
        guard let window, window.attachedSheet == nil else { return }
        let (s, week) = (strings, TTWeekTexts.of(L10n.shared.language).week)
        let minPause = settings.rules(date).minPause
        let from = RecordsWeekGridView.timeField(date, span.from)
        let to = RecordsWeekGridView.timeField(date, span.to)
        let times = row([NSTextField(labelWithString: week.fromLabel), from, NSTextField(labelWithString: s.to), to])
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        let popup = original.flatMap { $0.automatic.isEmpty ? nil : reasonPopUp(activity) }
        if let error {
            // As wide as the fields below, so the dialog does not grow.
            let width = Swift.max(times.fittingSize.width, 220)
            let problem = NSTextField(wrappingLabelWithString: error)
            problem.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            problem.textColor = .systemRed
            problem.isSelectable = false
            problem.preferredMaxLayoutWidth = width
            problem.widthAnchor.constraint(lessThanOrEqualToConstant: width).isActive = true
            stack.addArrangedSubview(problem)
        }
        stack.addArrangedSubview(times)
        if let popup { stack.addArrangedSubview(row([NSTextField(labelWithString: s.reason), popup])) }
        stack.setFrameSize(stack.fittingSize)
        let alert = NSAlert()
        alert.messageText = original == nil ? s.editAddBreak : s.editChangeBreak
        alert.informativeText = String(format: s.breakDialogInfoFormat, TTRecords.longDate(date, s), minPause / 60,
                                       popup == nil ? s.breakChangeText : s.breakChangeAutomaticText)
        alert.addButton(withTitle: original == nil ? s.add : week.apply)
        alert.addButton(withTitle: s.cancel).keyEquivalent = "\u{1b}"
        alert.accessoryView = stack
        alert.layout()
        alert.window.initialFirstResponder = from
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self else { return }
            let (f, t) = (RecordsTime.secs(from.dateValue), RecordsTime.secs(to.dateValue))
            let activity = popup.map(self.reason) ?? .other
            let edit: TTEdit
            if let original {
                let new = original.editedSpan(from: f, to: t, minPause: minPause)
                if new == original.span { return }
                edit = .pause(original, .move(new, activity))
            } else {
                edit = .addBreak(f, t)
            }
            // What the day refuses opens the dialog again instead of a message.
            let day = self.day(date) ?? TTDay(date: date)
            if let why = TTEdits.refusal(day, edit, settings: self.settings, now: TimeTrackingService.shared.now(),
                                         running: self.status?.running ?? false, self.texts, s), why != s.breakStale {
                DispatchQueue.main.async { [weak self] in
                    self?.showBreakDialog(date, span: TTSpan(f, t), original: original, activity: activity, error: why)
                }
                return
            }
            self.save(date, edit, rebuild: true)
        }
    }
}
