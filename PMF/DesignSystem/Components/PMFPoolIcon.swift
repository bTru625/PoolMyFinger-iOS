//
//  PMFPoolIcon.swift
//  PMF
//

import SwiftUI

/// Reusable pool icon (no photos: City photos can't be reused). Indoor and outdoor variants.
struct PMFPoolIcon: View {
    var isOutdoor: Bool = false

    var body: some View {
        Image(systemName: isOutdoor ? "sun.max.fill" : "figure.pool.swim")
            .font(.title2)
            .foregroundStyle(PMFColor.primary)
            .frame(width: 52, height: 52)
            .background(
                PMFColor.tint,
                in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        PMFPoolIcon()
        PMFPoolIcon(isOutdoor: true)
    }
    .padding()
}
