//
//  LogInAccessory.swift
//  PMF
//
//  "Log in or Sign up" for guests on Profile, in the system's bottom accessory slot above the
//  tab bar (RootView installs it, like the Swim Times search bar). Besides offering an account,
//  it keeps the guest tab bar full width on both of its tabs: with two tabs the system shows a
//  compact tab bar unless something sits above it, and an empty accessory can't be made
//  invisible (decided 2026-12-05). Built like "Log a swim": the whole bar is the button.
//

import SwiftUI

struct LogInAccessory: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Log in or Sign up")
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.primary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens log in, with a link to sign up")
    }
}

#Preview {
    TabView {
        Tab("Swim Times", systemImage: "figure.pool.swim") {
            Color.clear.pmfScreenBackground()
        }
        Tab("Profile", systemImage: "person.crop.circle") {
            Color.clear.pmfScreenBackground()
        }
    }
    .tabViewBottomAccessory {
        LogInAccessory {}
    }
}
