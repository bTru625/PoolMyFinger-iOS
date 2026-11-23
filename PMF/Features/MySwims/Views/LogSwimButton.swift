//
//  LogSwimButton.swift
//  PMF
//

import SwiftUI

/// Not used right now: My Swims shows LogSwimAccessory in the tab bar's bottom accessory instead.
/// This small glass capsule was pinned bottom-right as a bottom safe-area inset, but it didn't
/// drop when the tab bar minimized (the safe area doesn't change). Kept in case we go back.
struct LogSwimButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Log a swim", systemImage: "plus")
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.primary)
                .padding(.horizontal, PMFSpacing.l)
                .padding(.vertical, PMFSpacing.m)
        }
        .buttonStyle(.plain)
        .pmfGlass()
    }
}

#Preview {
    LogSwimButton {}
        .padding()
        .frame(maxWidth: .infinity, alignment: .trailing)
        .pmfScreenBackground()
}
