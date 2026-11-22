//
//  LogSwimButton.swift
//  PMF
//

import SwiftUI

/// The "Log a swim" button for My Swims: a small glass capsule just big enough for its label,
/// pinned bottom-right above the tab bar (MySwimsView adds it as a bottom safe-area inset).
/// When the tab bar collapses on scroll, the bottom inset shrinks and the button drops down
/// with it, staying clear of the collapsed tab button on the left.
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
