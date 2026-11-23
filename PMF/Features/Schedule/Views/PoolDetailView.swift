//
//  PoolDetailView.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import MapKit
import SwiftUI

/// Pool detail (S4). Pushed from a pool card in Swim Times, inside that tab's NavigationStack.
/// Signed in: tapping a slot opens Plan a swim. Guests see plain times (nothing looks locked).
struct PoolDetailView: View {
    @State private var viewModel: PoolDetailViewModel
    @Environment(AppSession.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var showAboutData = false

    init(pool: Pool, filter: ScheduleFilter? = nil) {
        _viewModel = State(initialValue: PoolDetailViewModel(pool: pool, filter: filter))
    }

    private var pool: Pool { viewModel.pool }

    var body: some View {
        // Re-evaluates each minute so "Now" and "Ended" stay current.
        TimelineView(.everyMinute) { context in
            content(now: context.date)
        }
        .navigationTitle(pool.name)
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .sheet(isPresented: $showAboutData) { AboutDataSheet() }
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
            // The pool's name is already the nav bar title, so it isn't repeated here.
            Text(pool.address)
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)

            HStack(alignment: .center, spacing: PMFSpacing.m) {
                PMFPoolIcon(isOutdoor: pool.types == [.outdoor])
                PMFFlowLayout {
                    PMFChip(text: pool.region.name)
                    PMFChip(text: viewModel.typeLabel)
                }
            }

            mapPreview

            if let url = viewModel.directionsURL {
                Button {
                    openURL(url)
                } label: {
                    Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond")
                }
                .buttonStyle(.pmfSecondary)
            }

            highlightCard(now: now)

            verifiedNote(now: now)
        }
        .padding(.top, PMFSpacing.s)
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
        let date = pool.lastVerified.formatted(.dateTime.month(.abbreviated).day())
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
                        ForEach(day.slots) { highlightRow($0) }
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
            NavigationLink(value: PlanSwimRequest(pool: pool, slot: item.slot, date: item.date)) {
                highlightRowContent(item, showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Plan a swim")
        } else {
            highlightRowContent(item, showsChevron: false)
        }
    }

    private func highlightRowContent(_ item: PoolDetailSlot, showsChevron: Bool) -> some View {
        HStack(spacing: PMFSpacing.m) {
            Text(PMFTime.range(start: item.slot.startMinutes, end: item.slot.endMinutes))
                .font(PMFFont.body.weight(.semibold))
            if let audience = item.slot.audience {
                PMFChip(text: audience.title)
            }
            Spacer(minLength: PMFSpacing.s)
            if item.state == .now {
                PMFChip(text: "Now", style: .coral)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(PMFColor.text)
        .padding(PMFSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PMFColor.tint,
                    in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: Week

    private func week(now: Date) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Free swim this week")
                .font(.title3.weight(.bold))
                .foregroundStyle(PMFColor.text)
                .accessibilityAddTraits(.isHeader)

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
                    ForEach(day.slots) { slot in
                        slotRow(slot)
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
            NavigationLink(value: PlanSwimRequest(pool: pool, slot: item.slot, date: item.date)) {
                slotContent(item, showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Plan a swim")
        } else {
            slotContent(item, showsChevron: false)
        }
    }

    private func slotContent(_ item: PoolDetailSlot, showsChevron: Bool) -> some View {
        let isInactive = item.state == .ended || item.state == .cancelled
        return HStack(spacing: PMFSpacing.m) {
            Text(PMFTime.range(start: item.slot.startMinutes, end: item.slot.endMinutes))
                .font(PMFFont.body.weight(.semibold))
                .strikethrough(item.state == .cancelled)
                .foregroundStyle(isInactive ? PMFColor.textSecondary : PMFColor.text)
            // Swimmer type is a badge beside the time, not a line under it.
            if let audience = item.slot.audience {
                PMFChip(text: audience.title)
            }
            Spacer(minLength: PMFSpacing.s)
            stateLabel(item.state)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PMFColor.primary)
                    .accessibilityHidden(true)
            }
        }
        .padding(PMFSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PMFColor.tint.opacity(isInactive ? 0.4 : 1),
                    in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // Text plus colour, never colour alone.
    @ViewBuilder
    private func stateLabel(_ state: PoolDetailSlot.State) -> some View {
        switch state {
        case .now:
            PMFChip(text: "Now", style: .coral)
        case .ended:
            Text("Ended")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        case .cancelled:
            Text("Cancelled")
                .font(PMFFont.chip)
                .foregroundStyle(PMFColor.text)
        case .upcoming:
            EmptyView()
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

    private var links: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let url = pool.sourceURL {
                Link(destination: url) {
                    linkRow("View on the City of Montréal site", systemImage: "arrow.up.right.square")
                }
                Divider().overlay(PMFColor.separator)
            }
            NavigationLink(value: ScheduleRoute.reportProblem(pool)) {
                linkRow("Report a problem", systemImage: "exclamationmark.bubble")
            }
            .buttonStyle(.plain)
        }
        .pmfCard(padding: PMFSpacing.l)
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
