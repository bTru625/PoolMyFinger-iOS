//
//  AboutLegalView.swift
//  PMF
//

import SwiftUI

/// P8. Data credit, privacy policy, terms and the app version. Report a problem is left out
/// of the first demo (decided 2026-12-03).
struct AboutLegalView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                dataCreditCard

                ProfileSection(title: "C.Flo") {
                    NavigationLink {
                        CFloAboutView()
                    } label: {
                        ProfileRow(title: "What is C.Flo?", systemImage: "chart.line.uptrend.xyaxis")
                    }
                }
                .buttonStyle(.plain)

                ProfileSection(title: "Legal") {
                    // TODO: Replace with the real privacy policy once the website exists
                    // (required by the App Store; CLAUDE.md section 9).
                    NavigationLink {
                        PlaceholderPageView(title: "Privacy Policy")
                    } label: {
                        ProfileRow(title: "Privacy Policy", systemImage: "hand.raised")
                    }
                    // TODO: Replace with the real terms of use once the website exists.
                    NavigationLink {
                        PlaceholderPageView(title: "Terms of Use")
                    } label: {
                        ProfileRow(title: "Terms of Use", systemImage: "doc.text")
                    }
                }
                .buttonStyle(.plain)

                // TODO: Bring back with the Report a problem form, once its design is agreed
                // (left out of the first demo, decided 2026-12-03; CLAUDE.md section 9).
                // ProfileSection(title: "Help") {
                //     NavigationLink {
                //         PlaceholderPageView(title: "Report a Problem")
                //     } label: {
                //         ProfileRow(title: "Report a problem", systemImage: "exclamationmark.bubble")
                //     }
                // }
                // .buttonStyle(.plain)

                Text(versionText)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(PMFSpacing.l)
        }
        .navigationTitle("About and Legal")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
    }

    private var dataCreditCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            Text("About the data")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            Text("Pool data: Ville de Montréal open data (Piscines municipales), licensed CC-BY 4.0. Schedules are collected from the City's pool pages and can change without notice, so each pool shows when it was last verified.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    /// e.g. "Pool My Finger 1.0 (3)".
    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Pool My Finger \(version) (\(build))"
    }
}

#Preview {
    NavigationStack {
        AboutLegalView()
    }
}
