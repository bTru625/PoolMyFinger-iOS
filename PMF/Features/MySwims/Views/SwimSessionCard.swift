//
//  SwimSessionCard.swift
//  PMF
//

import SwiftUI

/// One past swim in the My Swims list: the date and start time with the pool under it, and on
/// the right the total time and distance (each only when the swim has one). An Apple Health
/// swim nobody has added anything to yet shows "Add details" (decided 2026-12-03).
struct SwimSessionCard: View {
    let session: SwimSession

    var body: some View {
        HStack(alignment: .center, spacing: PMFSpacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.dateText(session.startedAt))
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                if let pool = session.location?.displayName {
                    Text(pool)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                        .lineLimit(1)
                }
                if session.needsDetails {
                    PMFChip(text: "Add details")
                }
            }
            Spacer(minLength: PMFSpacing.s)
            VStack(alignment: .trailing, spacing: 2) {
                if session.totalSeconds > 0 {
                    Text(SwimTimeText.summary(session.totalSeconds))
                }
                if session.totalMetres > 0 {
                    Text(SwimTimeText.distance(session.totalMetres))
                }
            }
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.m)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the swim's details")
    }

    /// "Sat, Nov 21 · 6:00 PM", with the year when it isn't this one.
    static func dateText(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let sameYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        let day = sameYear
            ? date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            : date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
        let time = date.formatted(date: .omitted, time: .shortened)
        return "\(day) · \(time)"
    }
}

#Preview {
    VStack {
        SwimSessionCard(session: SwimSession(
            startedAt: .now,
            location: .other(name: "Hotel pool (test)"),
            items: [.exercise(SwimExercise(metres: 1500, durationSeconds: 2700))]
        ))
        SwimSessionCard(session: SwimSession(startedAt: .now.addingTimeInterval(-86_400 * 3), items: [
            .exercise(SwimExercise(metres: 800)),
        ]))
        SwimSessionCard(session: SwimSession(
            startedAt: .now.addingTimeInterval(-86_400),
            source: .appleHealth,
            recorded: RecordedTotals(metres: 1500, seconds: 2400)
        ))
    }
    .padding()
    .pmfScreenBackground()
}
