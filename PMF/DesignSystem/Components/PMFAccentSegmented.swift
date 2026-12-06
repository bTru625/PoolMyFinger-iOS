//
//  PMFAccentSegmented.swift
//  PMF
//
//  A segmented control with the accent colour on the selected segment, for the one place the
//  system picker's primary teal isn't wanted (My Swims' Weeks / Months toggle).
//

import SwiftUI

struct PMFAccentSegmented<Option: Hashable & Identifiable>: View {
    let title: String
    let options: [Option]
    let label: (Option) -> String
    @Binding var selection: Option

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(.snappy(duration: 0.2)) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? PMFColor.onHighlight : PMFColor.text)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if isSelected {
                                Capsule().fill(PMFColor.accent)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(PMFColor.tint, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}
