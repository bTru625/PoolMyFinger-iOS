//
//  PlanSwimView.swift
//  PMF
//

import SwiftUI

/// Plan a swim (S5). PLACEHOLDER: shows the pool and slot it was opened with.
/// The full screen (date, repeat weekly, times, Swim Buddy, calendar, reminder) is the
/// backlog row "Plan a swim (S5, S7)". Pushed inside the opening tab's NavigationStack.
struct PlanSwimView: View {
    let request: PlanSwimRequest

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                VStack(alignment: .leading, spacing: PMFSpacing.s) {
                    Text("Pool").pmfEyebrow()
                    Text(request.pool.name)
                        .font(PMFFont.headline)
                        .foregroundStyle(PMFColor.text)
                    Text(request.pool.address)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }

                VStack(alignment: .leading, spacing: PMFSpacing.s) {
                    Text("Free swim").pmfEyebrow()
                    Text(request.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .font(.headline)
                        .foregroundStyle(PMFColor.text)
                    Text(PMFTime.range(start: request.slot.startMinutes, end: request.slot.endMinutes))
                        .font(PMFFont.body)
                        .foregroundStyle(PMFColor.text)
                    if let audience = request.slot.audience {
                        Text(audience.title)
                            .font(PMFFont.secondary)
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                }

                // TODO: Replace with the full Plan a swim form (S5) and the reminder prompt (S7).
                Label("Saving a swim is under development.", systemImage: "hammer")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pmfCard()
            .padding(PMFSpacing.l)
        }
        .navigationTitle("Plan a swim")
        .navigationBarTitleDisplayMode(.large)
        .pmfScreenBackground()
    }
}

#Preview {
    let pool = PMFFixtures.pools()[0]
    NavigationStack {
        PlanSwimView(request: PlanSwimRequest(
            pool: pool,
            slot: pool.slots[0],
            date: Calendar.current.startOfDay(for: Date())
        ))
    }
}
