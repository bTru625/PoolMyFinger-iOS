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

/// Round glass icon button, e.g. the "+" in the Swim header.
struct PMFGlassIconButton: View {
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title3.weight(.semibold))
                .foregroundStyle(PMFColor.primary)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .pmfGlass(in: Circle())
    }
}


