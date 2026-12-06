//
//  PreferencesView.swift
//  PMF
//

import SwiftUI

/// P3. Appearance and a default postal code. Everything here is saved on the phone only, so
/// guests get the same screen. Distances are always in metres (lengths were dropped on
/// 2026-11-21), so there is no distance unit setting.
struct PreferencesView: View {
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(PostalCode.storageKey) private var savedPostalCode = ""
    @Environment(AppSession.self) private var session: AppSession?
    @Environment(LeaderboardSettings.self) private var leaderboards: LeaderboardSettings?
    @Environment(AppleHealthLink.self) private var appleHealth: AppleHealthLink?
    @State private var leaderboardError: String?

    @State private var postalCodeText = ""
    @State private var postalCodeMessage: PostalCodeMessage?
    @FocusState private var isPostalCodeFocused: Bool

    private enum PostalCodeMessage: Equatable {
        case saved
        case removed
        case invalid
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                appearanceCard
                postalCodeCard
                leaderboardsCard
            }
            .padding(PMFSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Preferences")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .onAppear { postalCodeText = savedPostalCode }
        .task { if session?.isSignedIn == true { await leaderboards?.load() } }
    }

    // MARK: Leaderboards (decided 2026-12-05)

    /// The two leaderboard switches, signed in only. Swim Buddies shows while the user has an
    /// accepted buddy; Public once Apple Health is connected (or while it's on, so it can be
    /// turned off). With neither, there's no card.
    @ViewBuilder
    private var leaderboardsCard: some View {
        if session?.isSignedIn == true, let leaderboards,
           leaderboards.showsBuddiesSwitch || leaderboards.showsPublicSwitch(appleHealthConnected: appleHealth?.isConnected == true) {
            VStack(alignment: .leading, spacing: PMFSpacing.m) {
                Text("Leaderboards")
                    .font(.headline)
                    .foregroundStyle(PMFColor.text)
                if leaderboards.showsBuddiesSwitch {
                    Toggle("Swim Buddies leaderboard", isOn: Binding(
                        get: { leaderboards.onBuddiesBoard },
                        set: { isOn in Task { await save { await leaderboards.setBuddiesBoard(isOn) } } }
                    ))
                }
                if leaderboards.showsPublicSwitch(appleHealthConnected: appleHealth?.isConnected == true) {
                    if leaderboards.showsBuddiesSwitch { Divider().overlay(PMFColor.separator) }
                    Toggle("Public leaderboard", isOn: Binding(
                        get: { leaderboards.onPublicBoard },
                        set: { isOn in Task { await save { await leaderboards.setPublicBoard(isOn) } } }
                    ))
                    Text("Your username will be visible to everyone on the public leaderboard.")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                if let leaderboardError {
                    Text(leaderboardError)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.accent2)
                }
            }
            .font(PMFFont.body)
            .tint(PMFColor.primary)
            .pmfCard(padding: PMFSpacing.l)
        }
    }

    private func save(_ change: () async -> Bool) async {
        leaderboardError = await change() ? nil : "Couldn't save. Try again."
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Appearance")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            Picker("Appearance", selection: $appearance) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            Text("System follows your phone's light or dark setting.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private var postalCodeCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Default postal code")
                .font(.headline)
                .foregroundStyle(PMFColor.text)

            TextField("e.g. H2X 1Y4", text: $postalCodeText)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .textContentType(.postalCode)
                .submitLabel(.done)
                .focused($isPostalCodeFocused)
                .onSubmit(savePostalCode)
                .onChange(of: postalCodeText) { _, _ in
                    if postalCodeMessage == .invalid { postalCodeMessage = nil }
                }
                .padding(.horizontal, PMFSpacing.m)
                .padding(.vertical, PMFSpacing.m)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
                .accessibilityLabel("Default postal code")

            if let postalCodeMessage {
                Label(messageText(postalCodeMessage), systemImage: messageIcon(postalCodeMessage))
                    .font(PMFFont.secondary)
                    .foregroundStyle(postalCodeMessage == .invalid ? Color.red : PMFColor.primary)
            }

            Text("Used to sort pools by distance. Saved on this phone only.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)

            HStack(spacing: PMFSpacing.m) {
                if !savedPostalCode.isEmpty {
                    Button("Remove", action: removePostalCode)
                        .buttonStyle(.pmfSecondary)
                }
                Button("Save", action: savePostalCode)
                    .buttonStyle(.pmfPrimary)
                    .disabled(postalCodeText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private func savePostalCode() {
        guard let postalCode = PostalCode(postalCodeText) else {
            postalCodeMessage = .invalid
            return
        }
        savedPostalCode = postalCode.value
        postalCodeText = postalCode.value
        postalCodeMessage = .saved
        isPostalCodeFocused = false
    }

    private func removePostalCode() {
        savedPostalCode = ""
        postalCodeText = ""
        postalCodeMessage = .removed
        isPostalCodeFocused = false
    }

    private func messageText(_ message: PostalCodeMessage) -> String {
        switch message {
        case .saved:   "Saved."
        case .removed: "Removed."
        case .invalid: "Enter a Canadian postal code, like H2X 1Y4."
        }
    }

    private func messageIcon(_ message: PostalCodeMessage) -> String {
        switch message {
        case .saved, .removed: "checkmark.circle"
        case .invalid:         "exclamationmark.circle"
        }
    }
}

#Preview {
    NavigationStack {
        PreferencesView()
    }
}
