//
//  PoolDetailView.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import MapKit
import SwiftUI

/// Pool detail (S4). Pushed from a pool card in Swim Times, inside that tab's NavigationStack.
/// Signed in: tapping a slot opens the Plan a swim sheet. Guests see plain times (nothing looks
/// locked).
struct PoolDetailView: View {
    @State private var viewModel: PoolDetailViewModel
    @Environment(AppSession.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var showAboutData = false
    /// The Plan a swim sheet for a pressed slot.
    @State private var planSwim: PlanSwimPresentation?

    init(pool: Pool, filter: ScheduleFilter? = nil) {
        _viewModel = State(initialValue: PoolDetailViewModel(pool: pool, filter: filter))
    }

    private var pool: Pool { viewModel.pool }

    var body: some View {
        // Re-evaluates each minute so "Now" and "Ended" stay current.
        TimelineView(.everyMinute) { context in
            content(now: context.date)
        }
        // The pool's name is the page title in the content, under the back button.
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .sheet(isPresented: $showAboutData) { AboutDataSheet() }
        .planSwimSheet(item: $planSwim)
    }

    private func content(now: Date) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                header(now: now)
                week(now: now)
                laterChanges(now: now)
                links
                footer
            }
            .padding(.horizontal, PMFSpacing.l)
            .padding(.bottom, PMFSpacing.xl)
        }
    }

    // MARK: Header

    private func header(now: Date) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text(pool.name)
                .font(PMFFont.screenTitle)
                .foregroundStyle(PMFColor.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            // The address on its own line under the name, then the tags. Sharing one row squeezed
            // the address into a one-letter column next to a long borough name.
            VStack(alignment: .leading, spacing: PMFSpacing.s) {
                Text(pool.address)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Both tags side by side, or stacked when they don't fit on one line.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: PMFSpacing.s) { tags }
                    VStack(alignment: .leading, spacing: PMFSpacing.s) { tags }
                }
            }

            // Pressing the map opens Apple Maps directions.
            if let url = viewModel.directionsURL {
                Button { openURL(url) } label: { mapPreview }
                    .buttonStyle(.plain)
                    .accessibilityHint("Gets directions")
            } else {
                mapPreview
            }

            highlightCard(now: now)
        }
        .padding(.top, PMFSpacing.s)
    }

    @ViewBuilder
    private var tags: some View {
        PMFChip(text: pool.region.name)
        PMFChip(text: viewModel.typeLabel, style: .primary)
    }

    @ViewBuilder
    private var mapPreview: some View {
        if let latitude = pool.latitude, let longitude = pool.longitude {
            let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            Map(
                initialPosition: .region(MKCoordinateRegion(
                    center: coordinate,
                    latitudinalMeters: 800,
                    longitudinalMeters: 800
                )),
                interactionModes: []
            ) {
                Marker(pool.name, systemImage: "figure.pool.swim", coordinate: coordinate)
                    .tint(PMFColor.primary)
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
            .accessibilityLabel("Map showing \(pool.name)")
        }
    }

    @ViewBuilder
    private func verifiedNote(now: Date) -> some View {
        let date = viewModel.verifiedDescription(at: now)
        if viewModel.isStale(at: now) {
            Label(
                "Hours last confirmed \(date). Confirm on the City's page before you go.",
                systemImage: "exclamationmark.triangle"
            )
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.text)
            .padding(PMFSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PMFColor.accent2, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        } else {
            Label("Hours last confirmed \(date)", systemImage: "checkmark.seal")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
    }

    // MARK: Highlighted times

    /// "Based on your filters": the times that match what was searched in Swim Times, in the
    /// primary colour so they stand out. Hidden when no filter picks out slots or none match.
    /// The full week stays below.
    @ViewBuilder
    private func highlightCard(now: Date) -> some View {
        let days = viewModel.highlightedDays(from: now)
        if !days.isEmpty {
            VStack(alignment: .leading, spacing: PMFSpacing.m) {
                Text("Based on your filters")
                    .font(PMFFont.headline)
                    .foregroundStyle(PMFColor.text)
                    .accessibilityAddTraits(.isHeader)
                ForEach(days) { day in
                    VStack(alignment: .leading, spacing: PMFSpacing.s) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(dayTitle(day))
                                .font(PMFFont.chip)
                            Text(day.date.formatted(.dateTime.month(.abbreviated).day()))
                                .font(PMFFont.secondary)
                                .opacity(0.8)
                        }
                        .foregroundStyle(PMFColor.text)
                        .accessibilityElement(children: .combine)
                        VStack(spacing: PMFSpacing.m) {
                            ForEach(day.slots) { highlightRow($0) }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pmfCard(padding: PMFSpacing.l)
            // Same surface as the other cards; the primary-colour border is what sets it apart.
            .overlay(
                RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous)
                    .strokeBorder(PMFColor.primary, lineWidth: 2)
            )
        }
    }

    @ViewBuilder
    private func highlightRow(_ item: PoolDetailSlot) -> some View {
        // Guests never see a button here (CLAUDE.md section 6).
        if session.isSignedIn {
            Button {
                planSwim = .new(PlanSwimRequest(pool: pool, slot: item.slot, date: item.date))
            } label: {
                SlotCardView(item: item, showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Plan a swim")
        } else {
            SlotCardView(item: item)
        }
    }

    // MARK: Week

    private func week(now: Date) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Free swim this week")
                .font(.title3.weight(.bold))
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)

            // When the hours were last confirmed, right under the title.
            verifiedNote(now: now)

            // Days with no free swim (and no closure or notice) don't get a card.
            let days = viewModel.week(from: now).filter {
                $0.closure != nil || !$0.slots.isEmpty || !$0.notices.isEmpty
            }
            if days.isEmpty {
                Text("No free swim this week")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
            ForEach(days) { day in
                dayCard(day)
            }
        }
    }

    private func dayCard(_ day: PoolDetailDay) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(dayTitle(day))
                    .font(.headline)
                    .foregroundStyle(day.isToday ? PMFColor.primary : PMFColor.text)
                Text(day.date.formatted(.dateTime.month(.abbreviated).day()))
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            if let closure = day.closure {
                notice(closure)
            }
            ForEach(day.notices) { exception in
                notice(exception)
            }

            if day.closure == nil {
                if day.slots.isEmpty {
                    Text("No free swim")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                } else {
                    VStack(spacing: PMFSpacing.m) {
                        ForEach(day.slots) { slot in
                            slotRow(slot)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private func dayTitle(_ day: PoolDetailDay) -> String {
        if day.isToday { return "Today" }
        if day.isTomorrow { return "Tomorrow" }
        return day.date.formatted(.dateTime.weekday(.wide))
    }

    @ViewBuilder
    private func slotRow(_ item: PoolDetailSlot) -> some View {
        // Guests never see a button here (CLAUDE.md section 6).
        if session.isSignedIn && item.isPlannable {
            Button {
                planSwim = .new(PlanSwimRequest(pool: pool, slot: item.slot, date: item.date))
            } label: {
                SlotCardView(item: item, showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Plan a swim")
        } else {
            SlotCardView(item: item)
        }
    }

    private func notice(_ exception: ScheduleException, showsDate: Bool = false) -> some View {
        var text = noticeText(exception)
        if showsDate {
            text = "\(exception.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())): \(text)"
        }
        return Label(text, systemImage: exception.kind == .closed ? "xmark.octagon" : "exclamationmark.triangle")
            .font(PMFFont.secondary)
            .foregroundStyle(PMFColor.text)
            .padding(PMFSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PMFColor.accent2, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
    }

    private func noticeText(_ exception: ScheduleException) -> String {
        var text: String
        switch (exception.kind, exception.startMinutes, exception.endMinutes) {
        case (.closed, let start?, let end?):
            text = "Closed \(PMFTime.range(start: start, end: end))"
        case (.closed, _, _):
            text = "Closed all day"
        case (.modified, let start?, let end?):
            text = "Changed hours: \(PMFTime.range(start: start, end: end))"
        case (.modified, _, _):
            text = "Hours changed"
        case (.notice, _, _):
            return exception.reason ?? "Check the City's page for this day"
        }
        if let reason = exception.reason, !reason.isEmpty {
            text += " (\(reason))"
        }
        return text
    }

    // MARK: Later changes, links and footer

    @ViewBuilder
    private func laterChanges(now: Date) -> some View {
        let changes = viewModel.laterChanges(from: now)
        if !changes.isEmpty {
            VStack(alignment: .leading, spacing: PMFSpacing.s) {
                Text("Coming up")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(PMFColor.text)
                    .accessibilityAddTraits(.isHeader)
                ForEach(changes) { exception in
                    notice(exception, showsDate: true)
                }
            }
        }
    }

    /// The City page link. Report a problem is left out of the first demo (decided
    /// 2026-12-03; backlog row "Build Report a problem (app and backend)"), so the card
    /// only shows when the pool has a City page.
    @ViewBuilder
    private var links: some View {
        if let url = pool.sourceURL {
            VStack(alignment: .leading, spacing: 0) {
                Link(destination: url) {
                    linkRow("View on the City of Montréal site", systemImage: "arrow.up.right.square")
                }
                // TODO: Bring back with the Report a problem form (and the Divider above it).
                // NavigationLink(value: ScheduleRoute.reportProblem(pool)) {
                //     linkRow("Report a problem", systemImage: "exclamationmark.bubble")
                // }
                // .buttonStyle(.plain)
            }
            .pmfCard(padding: PMFSpacing.l)
        }
    }

    private func linkRow(_ title: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.primary)
            Spacer()
        }
        .padding(.vertical, PMFSpacing.m)
        .contentShape(Rectangle())
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Text("Last verified \(pool.lastVerified.formatted(date: .abbreviated, time: .omitted)) · Pool data: Ville de Montréal open data (CC-BY 4.0).")
            Button("About this data") { showAboutData = true }
        }
        .font(.caption)
        .foregroundStyle(PMFColor.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Report a problem from pool detail. The form design is TBD (backlog: "Design the Report a
/// problem form"), so this is a placeholder page for now.
struct ReportProblemPlaceholderView: View {
    let pool: Pool

    var body: some View {
        ScrollView {
            VStack(spacing: PMFSpacing.m) {
                Image(systemName: "hammer")
                    .font(.largeTitle)
                    .foregroundStyle(PMFColor.primary)
                    .accessibilityHidden(true)
                // TODO: Replace with the Report a problem form once it's designed.
                Text("Reporting wrong hours for \(pool.name) is under development.")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .pmfCard()
            .padding(PMFSpacing.l)
        }
        .navigationTitle("Report a problem")
        .navigationBarTitleDisplayMode(.large)
        .pmfScreenBackground()
    }
}

#Preview("Signed in") {
    NavigationStack {
        PoolDetailView(pool: PMFFixtures.pools()[0])
    }
    .environment(AppSession(mode: .signedIn))
}

#Preview("Guest") {
    NavigationStack {
        PoolDetailView(pool: PMFFixtures.pools()[0])
    }
    .environment(AppSession(mode: .guest))
}

#Preview("Stale, no map") {
    NavigationStack {
        PoolDetailView(pool: stalePoolWithoutMap())
    }
    .environment(AppSession(mode: .signedIn))
}

/// The catalog always has coordinates and a City link, so this preview removes them to show
/// the fallbacks, and uses a pool checked more than 5 days ago.
@MainActor
private func stalePoolWithoutMap() -> Pool {
    let pools = PMFFixtures.pools()
    var pool = pools.first { $0.isStale(at: .now) } ?? pools[0]
    pool.latitude = nil
    pool.longitude = nil
    pool.sourceURL = nil
    return pool
}
