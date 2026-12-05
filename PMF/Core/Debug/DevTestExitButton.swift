//
//  DevTestExitButton.swift
//  PMF
//
//  Development builds only (#if DEBUG): "Exit Dev Test", centred at the top of a screen the
//  Feature Tester opened (onboarding, the first-launch welcome, the leaderboard opt-in).
//  It only shows while `DebugSettings.isInDevTest`, so the same screens reached the normal way
//  never show it. Tapping it closes the screen and goes to Home (RootView).
//

#if DEBUG
import SwiftUI

extension View {
    /// Adds "Exit Dev Test" above the screen while it was opened from the Feature Tester.
    func devTestExitButton() -> some View {
        modifier(DevTestExitButtonModifier())
    }
}

private struct DevTestExitButtonModifier: ViewModifier {
    @State private var settings = DebugSettings.shared

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .top, spacing: 0) {
            if settings.isInDevTest {
                Button {
                    settings.exitDevTest()
                } label: {
                    Label("Exit Dev Test", systemImage: "xmark")
                        .font(PMFFont.chip)
                        .foregroundStyle(PMFColor.text)
                        .padding(.horizontal, PMFSpacing.l)
                        .padding(.vertical, PMFSpacing.s)
                }
                .buttonStyle(.plain)
                .pmfGlass()
                .frame(maxWidth: .infinity)
                .padding(.vertical, PMFSpacing.s)
            }
        }
    }
}
#endif
