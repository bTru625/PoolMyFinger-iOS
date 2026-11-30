//
//  AvailableDatesCalendar.swift
//  PMF
//

import SwiftUI
import UIKit

/// A month calendar (UIKit's `UICalendarView`) where only `availableDays` can be picked: the
/// days the chosen pool has free swim, as the backend reported them. Those days get a small
/// teal dot; the rest are greyed out. SwiftUI's own date picker can't disable single days.
struct AvailableDatesCalendar: UIViewRepresentable {
    /// Start-of-day dates in `calendar`.
    let availableDays: Set<Date>
    let selection: Date?
    let onSelect: (Date) -> Void
    var calendar: Calendar = .current

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UICalendarView {
        let view = UICalendarView()
        view.calendar = calendar
        view.locale = .current
        view.tintColor = UIColor(PMFColor.primary)
        view.delegate = context.coordinator
        let today = calendar.startOfDay(for: .now)
        let end = calendar.date(byAdding: .day, value: PlanSwimRules.horizonDays, to: today) ?? today
        view.availableDateRange = DateInterval(start: today, end: end)
        view.selectionBehavior = UICalendarSelectionSingleDate(delegate: context.coordinator)
        // Let SwiftUI decide the width inside the sheet.
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        select(selection, in: view)
        return view
    }

    func updateUIView(_ view: UICalendarView, context: Context) {
        let previous = context.coordinator.parent.availableDays
        context.coordinator.parent = self
        if previous != availableDays {
            // Which days can be picked is only asked again when the selection behaviour is
            // replaced, and the dots when their days are reloaded.
            view.selectionBehavior = UICalendarSelectionSingleDate(delegate: context.coordinator)
            let changed = previous.symmetricDifference(availableDays).map(components)
            view.reloadDecorations(forDateComponents: changed, animated: false)
        }
        select(selection, in: view)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UICalendarView, context: Context) -> CGSize? {
        let width = proposal.width ?? 320
        let height = uiView.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        return CGSize(width: width, height: height)
    }

    private func select(_ date: Date?, in view: UICalendarView) {
        guard let behavior = view.selectionBehavior as? UICalendarSelectionSingleDate else { return }
        let wanted = date.map(components)
        if behavior.selectedDate != wanted {
            behavior.setSelected(wanted, animated: false)
        }
    }

    private func components(_ date: Date) -> DateComponents {
        var parts = calendar.dateComponents([.year, .month, .day], from: date)
        parts.calendar = calendar
        return parts
    }

    @MainActor
    final class Coordinator: NSObject, UICalendarViewDelegate, UICalendarSelectionSingleDateDelegate {
        var parent: AvailableDatesCalendar

        init(parent: AvailableDatesCalendar) {
            self.parent = parent
        }

        private func day(_ components: DateComponents?) -> Date? {
            guard let components, let date = parent.calendar.date(from: components) else { return nil }
            return parent.calendar.startOfDay(for: date)
        }

        func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?) {
            guard let date = day(dateComponents) else { return }
            parent.onSelect(date)
        }

        func dateSelection(_ selection: UICalendarSelectionSingleDate, canSelectDate dateComponents: DateComponents?) -> Bool {
            guard let date = day(dateComponents) else { return false }
            return parent.availableDays.contains(date)
        }

        func calendarView(_ calendarView: UICalendarView, decorationFor dateComponents: DateComponents) -> UICalendarView.Decoration? {
            guard let date = day(dateComponents), parent.availableDays.contains(date) else { return nil }
            return .default(color: UIColor(PMFColor.primary), size: .small)
        }
    }
}
