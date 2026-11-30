//
//  PMFGlass.swift
//  PMF
//
//  Created by Brett Trudel on 2026-11-09.
//

import SwiftUI

extension View {
    /// Liquid Glass for floating controls (map filter button, add button) and custom bars.
    /// Don't use it on content cards. Tint only a primary action.
    func pmfGlass<S: Shape>(
        in shape: S = Capsule(),
        tint: Color? = nil,
        interactive: Bool = true
    ) -> some View {
        var glass: Glass = .regular
        if let tint { glass = glass.tint(tint) }
        if interactive { glass = glass.interactive() }
        return self.glassEffect(glass, in: shape)
    }
}

/// Glass icon button, round by default (e.g. the "+" in the Swim header). `isSquare` gives the
/// rounded-square look of the weather button in Apple Maps; `tint` colours the glass (use it for
/// a primary action only, with `iconColor` readable on it).
struct PMFGlassIconButton: View {
    let systemName: String
    var label: String? = nil
    var tint: Color? = nil
    var iconColor: Color = PMFColor.primary
    var isSquare = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title3.weight(.semibold))
                .foregroundStyle(iconColor)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .modifier(GlassShape(isSquare: isSquare, tint: tint))
        .accessibilityLabel(label ?? "")
    }

    private struct GlassShape: ViewModifier {
        let isSquare: Bool
        let tint: Color?

        func body(content: Content) -> some View {
            if isSquare {
                content.pmfGlass(in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous), tint: tint)
            } else {
                content.pmfGlass(in: Circle(), tint: tint)
            }
        }
    }
}


