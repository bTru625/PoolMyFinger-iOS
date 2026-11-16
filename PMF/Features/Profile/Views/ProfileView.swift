//
//  ProfileView.swift
//  PMF
//

import SwiftUI

/// Tab 4. Signed-in users see account, Swim Buddies and settings; guests see a reduced version.
struct ProfileView: View {
    @Environment(AppSession.self) private var session
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    appearanceCard

                    Text(session.isSignedIn ? "More settings to come." : "Log in to see your profile.")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                .padding(PMFSpacing.l)
            }
            .navigationTitle("Profile")
            .pmfScreenBackground()
        }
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
}

#Preview {
    ProfileView()
        .environment(AppSession())
}
