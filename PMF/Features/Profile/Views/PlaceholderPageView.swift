//
//  PlaceholderPageView.swift
//  PMF
//

import SwiftUI

/// A page that exists but has no content yet: a title and an "under development" message.
/// Used for the privacy policy and terms of use until the real pages exist (and for report a
/// problem once it comes back; it's left out of the first demo).
/// Pushed inside the Profile tab's NavigationStack, so it doesn't add its own.
struct PlaceholderPageView: View {
    let title: String
    var message = "This page is under development."

    var body: some View {
        ScrollView {
            VStack(spacing: PMFSpacing.m) {
                Image(systemName: "hammer")
                    .font(.largeTitle)
                    .foregroundStyle(PMFColor.primary)
                    .accessibilityHidden(true)
                Text(message)
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .pmfCard()
            .padding(PMFSpacing.l)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .pmfScreenBackground()
    }
}

#Preview {
    NavigationStack {
        PlaceholderPageView(title: "Privacy Policy")
    }
}
