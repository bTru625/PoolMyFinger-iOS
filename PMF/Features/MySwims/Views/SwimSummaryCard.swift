//
//  SwimSummaryCard.swift
//  PMF
//

import SwiftUI

/// A square "This week" / "This month" card: a small label in the top-left corner, and in the
/// middle the session count (largest) above two smaller totals. The lines are passed in so the week and month cards can differ in units.
struct SwimSummaryCard: View {
    let title: String
    let headline: String
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Text(headline)
                .font(PMFFont.headline)
                .foregroundStyle(PMFColor.text)
                .minimumScaleFactor(0.8)
                .padding(.bottom, PMFSpacing.xs)
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(.title3)
                    .foregroundStyle(PMFColor.textSecondary)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        // The label sits in the top-left corner; the numbers stay centred in the card.
        .overlay(alignment: .topLeading) {
            Text(title)
                .pmfEyebrow()
        }
        .pmfCard(padding: PMFSpacing.l)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    HStack {
        SwimSummaryCard(title: "This week", headline: "3 sessions", lines: ["135 mins", "4500 m"])
        SwimSummaryCard(title: "This month", headline: "8 sessions", lines: ["7:25 hrs", "12.4 km"])
    }
    .padding()
    .pmfScreenBackground()
}
