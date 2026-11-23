//
//  PMFPeriodAxes.swift
//  PMF
//
//  Axes shared by the swim charts (Home's All Time chart and My Swims' graphs): one label per
//  period on the x axis, the current period's label in the accent colour, a quiet y grid,
//  sideways scrolling past `visibleCount` periods, and tap selection.
//

import Charts
import SwiftUI

struct PMFPeriodAxes: ViewModifier {
    /// One id per period, oldest first. Also the chart's x values. Must not be empty.
    let ids: [String]
    /// The x axis label for each id, in the same order.
    let labels: [String]
    /// The period still in progress, if the chart has one.
    let currentID: String?
    let yStride: Double
    /// Periods visible at once before the chart scrolls sideways.
    var visibleCount = 6
    @Binding var selection: String?

    func body(content: Content) -> some View {
        let visible = max(1, min(ids.count, visibleCount))
        let labelByID = Dictionary(zip(ids, labels), uniquingKeysWith: { first, _ in first })

        content
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let id = value.as(String.self), let label = labelByID[id] {
                            // The current period's label is in the accent colour.
                            Text(label)
                                .foregroundStyle(id == currentID ? PMFColor.accent : PMFColor.textSecondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .stride(by: yStride)) { _ in
                    AxisGridLine().foregroundStyle(PMFColor.separator)
                    AxisValueLabel()
                }
            }
            .chartScrollableAxes(ids.count > visibleCount ? .horizontal : [])
            .chartXVisibleDomain(length: visible)
            .chartScrollPosition(initialX: ids.isEmpty ? "" : ids[ids.count - visible])
            .chartXSelection(value: $selection)
    }
}
