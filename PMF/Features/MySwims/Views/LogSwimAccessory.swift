//
//  LogSwimAccessory.swift
//  PMF
//

import SwiftUI

/// "Log a swim" for My Swims, shown in the system's bottom accessory slot above the tab bar
/// (RootView installs it, like the Swim Times search bar). When the tab bar minimizes on scroll,
/// the system slides the accessory down beside it, so the button follows the tab bar without the
/// page doing anything.
///
/// The system owns the glass container and sizes it to the slot's width, and its outer glass can't
/// be hidden, so a small capsule inside would sit on glass. The label is centred in the container
/// and the whole bar is the button.
struct LogSwimAccessory: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Log a swim")
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.primary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Log a swim")
        .accessibilityHint("Opens the log a swim screen")
    }
}

#Preview {
    TabView {
        Tab("My Swims", systemImage: "chart.bar.fill") {
            Color.clear.pmfScreenBackground()
        }
        Tab("Profile", systemImage: "person.crop.circle") {
            Color.clear
        }
    }
    .tabViewBottomAccessory {
        LogSwimAccessory {}
    }
}
