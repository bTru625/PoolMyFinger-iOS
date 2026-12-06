//
//  SwimDetailView.swift
//  PMF
//
//  H3, the page of one swim. Opened from Home's Next swim card, an Upcoming swims row, or a
//  swim card in a notification (redesigned 2026-12-05). From the top:
//  1. two squares side by side: on the left the date, time and who is going (no background)
//     above a card with the pool's name and address that opens the pool's page, and on the
//     right a map of the pool that opens Apple Maps directions;
//  2. for a swim the user was invited to and hasn't answered: "Invited by ...", Accept / Decline;
//  3. once the swim is over, Log this swim;
//  4. the City's status and Edit / Cancel while the swim is still ahead;
//  5. last, for the user's own swim: Invite Swim Buddies (type to search or scroll the list;
//     each invite asks "Yes / Cancel" first).
//

import MapKit
import SwiftUI

struct SwimDetailView: View {
    let summary: NoticeSwimSummary
    /// The user's own planned swim; nil for a swim they were invited to.
    var swim: ScheduledSwim? = nil
    /// "Ana (@ana)", while an invite to this swim is unanswered.
    var invitedBy: String? = nil
    var onAnswerInvite: ((InviteAnswer) -> Void)? = nil
    var actions = PlannedSwimActions()
    var now: Date = .now
    /// The pool's address and map.
    var loadPool: (UUID) async -> Pool? = { _ in nil }
    var loadBuddies: () async -> [SwimBuddy] = { [] }
    /// Sends one invite; true when it worked.
    var sendInvite: (SwimBuddy) async -> Bool = { _ in false }
    /// A log already completes this swim.
    var isLogged = false
    /// Opens Log a swim with this swim picked. nil hides the button.
    var onLogSwim: (() -> Void)? = nil

    @Environment(\.poolDetailDestination) private var poolDetailDestination
    @Environment(\.openURL) private var openURL
    @State private var pool: Pool?
    @State private var buddies: [SwimBuddy] = []
    @State private var hasLoadedBuddies = false
    @State private var search = ""
    /// Buddies invited from this page, so their rows say so.
    @State private var invitedIDs: Set<UUID> = []
    @State private var buddyToInvite: SwimBuddy?

    private var isOver: Bool { summary.endsAt <= now }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                topRow
                if let invitedBy, let onAnswerInvite {
                    invitedCard(invitedBy, answer: onAnswerInvite)
                }
                if let swim {
                    if isOver { pastSection }
                    notes(for: swim)
                    if !isOver, hasActions { actionButtons(swim) }
                    if !isOver { inviteBuddiesCard(for: swim) }
                }
            }
            .padding(PMFSpacing.l)
        }
        .navigationTitle(isOver ? "Past Swim" : "Upcoming Swim")
        .navigationBarTitleDisplayMode(.large)
        .pmfScreenBackground()
        .task {
            if let poolID = summary.poolID { pool = await loadPool(poolID) }
        }
        .task(id: swim?.id) {
            guard swim != nil, !isOver else { return }
            buddies = await loadBuddies()
            hasLoadedBuddies = true
        }
    }

    private var hasActions: Bool {
        actions.edit != nil || actions.cancel != nil
    }

    // MARK: Top row: details and map

    private var topRow: some View {
        HStack(spacing: PMFSpacing.m) {
            leftColumn
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
            mapSquare
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
        }
    }

    /// Two cards one above the other: the date, time and who is going (on the page's own
    /// background), then the pool, which opens its page.
    private var leftColumn: some View {
        VStack(spacing: PMFSpacing.s) {
            whenCard
            poolCard
        }
    }

    private var whenCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Text(summary.dayLabel(at: now))
                .font(.title2.weight(.bold))
                .foregroundStyle(PMFColor.text)
            Text(summary.startsAt.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
            Text(summary.timeRange)
                .font(PMFFont.body.weight(.semibold))
                .foregroundStyle(PMFColor.text)
            if let text = swim?.swimmingWithText {
                Text(text)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.text)
            }
            Spacer(minLength: 0)
        }
        .minimumScaleFactor(0.8)
        // The same inset as the pool card under it, but no fill and no border.
        .padding(PMFSpacing.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The pool's name and address. Pressing it opens the pool's page when its id is known.
    @ViewBuilder
    private var poolCard: some View {
        if let poolID = summary.poolID {
            NavigationLink {
                poolDetailDestination(poolID)
            } label: {
                poolCardLabel
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the pool's page")
        } else {
            poolCardLabel
        }
    }

    private var poolCardLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(summary.poolName)
                .font(PMFFont.body.weight(.semibold))
                .foregroundStyle(PMFColor.onPrimary)
                .multilineTextAlignment(.leading)
            if let address = pool?.address {
                Text(address)
                    .font(.caption)
                    .foregroundStyle(PMFColor.onPrimary)
                    .multilineTextAlignment(.leading)
            }
        }
        .minimumScaleFactor(0.8)
        .padding(PMFSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PMFColor.primary, in: RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous))
    }

    /// A map of the pool. Pressing it opens Apple Maps directions.
    private var mapSquare: some View {
        Button {
            if let url = directionsURL { openURL(url) }
        } label: {
            mapContent
                .clipShape(RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous)
                        .strokeBorder(PMFColor.separator, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map showing \(summary.poolName)")
        .accessibilityHint("Gets directions")
    }

    @ViewBuilder
    private var mapContent: some View {
        if let latitude = pool?.latitude, let longitude = pool?.longitude {
            let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            Map(
                initialPosition: .region(MKCoordinateRegion(
                    center: coordinate, latitudinalMeters: 800, longitudinalMeters: 800
                )),
                interactionModes: []
            ) {
                Marker(summary.poolName, systemImage: "figure.pool.swim", coordinate: coordinate)
                    .tint(PMFColor.primary)
            }
            .allowsHitTesting(false)
        } else {
            ZStack {
                PMFColor.tint
                Image(systemName: "map")
                    .font(.largeTitle)
                    .foregroundStyle(PMFColor.primary)
            }
        }
    }

    /// Apple Maps: the pool's directions, or a search for its name when the pool isn't loaded.
    private var directionsURL: URL? {
        if let pool { return pool.directionsURL }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: "\(summary.poolName), Montréal, QC")]
        return components?.url
    }

    // MARK: Invited by

    private func invitedCard(_ name: String, answer: @escaping (InviteAnswer) -> Void) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Invited by \(name)")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            HStack(spacing: PMFSpacing.s) {
                Button("Accept") { answer(.accept) }
                    .buttonStyle(.pmfPrimary)
                Button("Decline") { answer(.decline) }
                    .buttonStyle(.pmfSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: Invite Swim Buddies

    /// People already swimming with the user can't be invited again.
    private func invitable(for swim: ScheduledSwim) -> [SwimBuddy] {
        let already = Set(swim.swimmingWith.map(\.username))
        let query = search.trimmingCharacters(in: .whitespaces)
        return buddies
            .filter { !already.contains($0.username) }
            .filter {
                query.isEmpty
                    || $0.shownName.localizedCaseInsensitiveContains(query)
                    || $0.username.localizedCaseInsensitiveContains(query)
            }
    }

    private func inviteBuddiesCard(for swim: ScheduledSwim) -> some View {
        let list = invitable(for: swim)
        return VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Invite Swim Buddies")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            HStack(spacing: PMFSpacing.s) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(PMFColor.textSecondary)
                    .accessibilityHidden(true)
                TextField("Search your Swim Buddies", text: $search)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, PMFSpacing.m)
            .frame(minHeight: 44)
            .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))

            if hasLoadedBuddies && list.isEmpty {
                Text(buddies.isEmpty ? "No Swim Buddies to invite yet." : "No one matches.")
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(list) { buddy in
                        buddyRow(buddy)
                        if buddy.id != list.last?.id {
                            Divider().overlay(PMFColor.separator)
                        }
                    }
                }
            }
            .frame(maxHeight: 240)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
        .overlay(
            RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous)
                .strokeBorder(PMFColor.primary, lineWidth: 2)
        )
        .alert(
            buddyToInvite.map { "Invite \($0.shownName) to this swim?" } ?? "",
            isPresented: Binding(get: { buddyToInvite != nil }, set: { if !$0 { buddyToInvite = nil } }),
            presenting: buddyToInvite
        ) { buddy in
            Button("Yes") {
                Task {
                    if await sendInvite(buddy) { invitedIDs.insert(buddy.id) }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func buddyRow(_ buddy: SwimBuddy) -> some View {
        HStack(spacing: PMFSpacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(buddy.shownName)
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
                Text("@\(buddy.username)")
                    .font(.caption)
                    .foregroundStyle(PMFColor.textSecondary)
            }
            Spacer(minLength: 0)
            if invitedIDs.contains(buddy.id) {
                Label("Invited", systemImage: "checkmark")
                    .font(PMFFont.chip)
                    .foregroundStyle(PMFColor.textSecondary)
            } else {
                Button {
                    buddyToInvite = buddy
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(PMFColor.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Invite \(buddy.shownName)")
            }
        }
        .padding(.vertical, PMFSpacing.xs)
    }

    // MARK: After the swim

    /// Once the swim is over: Log this swim (or a note that it's logged) in place of the invite card.
    @ViewBuilder
    private var pastSection: some View {
        if isLogged {
            Label("Swim logged", systemImage: "checkmark.circle")
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.textSecondary)
        } else if let onLogSwim {
            Button("Log this swim", action: onLogSwim)
                .buttonStyle(.pmfPrimary)
        }
    }

    // MARK: Who is going, status and actions

    @ViewBuilder
    private func notes(for swim: ScheduledSwim) -> some View {
        if let status = swim.scheduleStatus, status.state != .on {
            statusBadge(status)
        }
    }

    /// What the City's page says about the swim, and when it was last checked.
    private func statusBadge(_ status: ScheduledSwim.ScheduleStatus) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(status.message ?? Self.defaultText(for: status.state), systemImage: "exclamationmark.triangle")
                .font(PMFFont.secondary)
            Text("Checked \(status.checkedAt.formatted(.relative(presentation: .named)))")
                .font(.caption)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .foregroundStyle(PMFColor.text)
        .padding(PMFSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PMFColor.accent2, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
    }

    static func defaultText(for state: ScheduledSwim.ScheduleStatus.State) -> String {
        switch state {
        case .on: "On as planned"
        case .cancelled: "The City marked this session cancelled"
        case .removed: "No longer on the City's schedule"
        case .poolClosed: "The pool is closed"
        case .partialClosure: "Part of this swim is affected by a closure"
        case .changed: "The City changed these hours"
        case .shortened: "This swim is shorter than planned"
        }
    }

    private func actionButtons(_ swim: ScheduledSwim) -> some View {
        VStack(spacing: PMFSpacing.s) {
            if let edit = actions.edit {
                Button("Edit swim") { edit(swim) }
                    .buttonStyle(.pmfSecondary)
            }
            if let cancel = actions.cancel {
                Button("Cancel swim") { cancel(swim, .this) }
                    .buttonStyle(.pmfSecondary)
                if swim.seriesID != nil {
                    Button("Cancel this and later swims") { cancel(swim, .future) }
                        .buttonStyle(.pmfSecondary)
                }
            }
        }
    }
}

/// Shown when the swim a notice pointed at is gone: cancelled, answered, or withdrawn.
struct SwimUnavailableView: View {
    var body: some View {
        Text("This swim is no longer available.")
            .font(PMFFont.body)
            .foregroundStyle(PMFColor.textSecondary)
            .multilineTextAlignment(.center)
            .padding(PMFSpacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Swim")
            .navigationBarTitleDisplayMode(.inline)
            .pmfScreenBackground()
    }
}

private let previewPool = Pool(
    name: "Piscine Test Ville-Marie", address: "1 Rue du Test", region: Region(name: "Ville-Marie"),
    types: [.indoor], slots: [], lastVerified: .now, latitude: 45.5, longitude: -73.57
)

#Preview("Own swim, ahead") {
    let start = Calendar.current.date(byAdding: .day, value: 1, to: .now)!
    let swim = ScheduledSwim(
        poolID: previewPool.id, poolName: previewPool.name, startsAt: start, endsAt: start.addingTimeInterval(5_400),
        swimmingWith: [SwimBuddy(username: "test_ana", displayName: "Ana (test)", status: .accepted, since: .now)],
        scheduleStatus: .init(state: .cancelled, message: nil, checkedAt: .now.addingTimeInterval(-7_200))
    )
    return NavigationStack {
        SwimDetailView(
            summary: NoticeSwimSummary(swim), swim: swim,
            actions: PlannedSwimActions(edit: { _ in }, invite: { _ in }, cancel: { _, _ in }),
            loadPool: { _ in previewPool },
            loadBuddies: {
                [SwimBuddy(username: "test_ben", displayName: "Test Ben", status: .accepted, since: .now),
                 SwimBuddy(username: "test_chloe", displayName: "Test Chloé", status: .accepted, since: .now)]
            },
            sendInvite: { _ in true }
        )
    }
}

#Preview("Own swim, over") {
    let start = Calendar.current.date(byAdding: .hour, value: -3, to: .now)!
    let swim = ScheduledSwim(poolID: previewPool.id, poolName: previewPool.name, startsAt: start, endsAt: start.addingTimeInterval(3_600))
    return NavigationStack {
        SwimDetailView(summary: NoticeSwimSummary(swim), swim: swim, loadPool: { _ in previewPool }, onLogSwim: {})
    }
}

#Preview("Invited") {
    let start = Calendar.current.date(byAdding: .day, value: 1, to: .now)!
    return NavigationStack {
        SwimDetailView(
            summary: NoticeSwimSummary(poolName: "Piscine Test Ville-Marie", startsAt: start, endsAt: start.addingTimeInterval(5_400), poolID: previewPool.id),
            invitedBy: "Test Ana (@test_ana)", onAnswerInvite: { _ in }, loadPool: { _ in previewPool }
        )
    }
}
