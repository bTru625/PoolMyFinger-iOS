//
//  InviteBuddiesSheet.swift
//  PMF
//
//  H4: invite Swim Buddies to a planned swim (CLAUDE.md section 7.7). Lists the user's
//  accepted buddies; the backend gives each one an invite they accept or decline.
//

import SwiftUI

struct InviteBuddiesSheet: View {
    let swim: ScheduledSwim
    let loadBuddies: () async -> [SwimBuddy]
    /// Sends the invites; returns whether it worked.
    let send: ([UUID]) async -> Bool
    var errorMessage: String?

    @Environment(\.dismiss) private var dismiss
    @State private var buddies: [SwimBuddy] = []
    @State private var selected: Set<UUID> = []
    @State private var hasLoaded = false
    @State private var isSending = false

    /// People already swimming with the user can't be invited again.
    private var invitable: [SwimBuddy] {
        let already = Set(swim.swimmingWith.map(\.username))
        return buddies.filter { !already.contains($0.username) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("\(swim.poolName) · \(swim.startsAt.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())), \(swim.startsAt.formatted(date: .omitted, time: .shortened))")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                Section("Swim Buddies") {
                    if hasLoaded && invitable.isEmpty {
                        Text("No Swim Buddies to invite yet.")
                            .foregroundStyle(PMFColor.textSecondary)
                    }
                    ForEach(invitable) { buddy in
                        Button {
                            if selected.contains(buddy.id) { selected.remove(buddy.id) } else { selected.insert(buddy.id) }
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(buddy.shownName).foregroundStyle(PMFColor.text)
                                    Text("@\(buddy.username)").font(.caption).foregroundStyle(PMFColor.textSecondary)
                                }
                                Spacer()
                                Image(systemName: selected.contains(buddy.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(PMFColor.primary)
                                    .accessibilityLabel(selected.contains(buddy.id) ? "Selected" : "Not selected")
                            }
                        }
                    }
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(PMFColor.text)
                        .listRowBackground(PMFColor.accent2)
                }
            }
            .navigationTitle("Invite Swim Buddies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selected.count > 1 ? "Send \(selected.count) invites" : "Send invite") {
                        Task {
                            isSending = true
                            if await send(Array(selected)) { dismiss() }
                            isSending = false
                        }
                    }
                    .disabled(selected.isEmpty || isSending)
                }
            }
            .task {
                buddies = await loadBuddies()
                hasLoaded = true
            }
        }
    }
}

#Preview {
    InviteBuddiesSheet(
        swim: ScheduledSwim(poolID: UUID(), poolName: "Piscine Test Ville-Marie",
                            startsAt: .now.addingTimeInterval(86_400), endsAt: .now.addingTimeInterval(90_000)),
        loadBuddies: { [SwimBuddy(username: "test_ana", displayName: "Test Ana", status: .accepted, since: .now)] },
        send: { _ in true }
    )
}
