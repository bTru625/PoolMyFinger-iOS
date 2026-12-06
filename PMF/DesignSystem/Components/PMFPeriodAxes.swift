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
    /// A plain tap on a bar selects it (tap again to clear), instead of the chart's press-and-hold
    /// selection. The selected bar's label turns accent (its text doesn't change), and the
    /// current period's label goes back to the quiet colour while something is selected.
    var tapSelection = false
    @Binding var selection: String?

    func body(content: Content) -> some View {
        let visible = max(1, min(ids.count, visibleCount))
        let labelByID = Dictionary(zip(ids, labels), uniquingKeysWith: { first, _ in first })

        content
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let id = value.as(String.self), let label = labelByID[id] {
                            // Accent marks the tapped period; with nothing tapped it marks the
                            // current one.
                            let marked = tapSelection && selection != nil ? selection : currentID
                            Text(label)
                                .foregroundStyle(id == marked ? PMFColor.accent : PMFColor.textSecondary)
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
            .modifier(TapOrHoldSelection(tapSelection: tapSelection, selection: $selection))
    }
}

/// The chart's own press-and-hold selection, or, with `tapSelection`, a plain tap.
private struct TapOrHoldSelection: ViewModifier {
    let tapSelection: Bool
    @Binding var selection: String?

    func body(content: Content) -> some View {
        if tapSelection {
            content.chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            guard let frame = proxy.plotFrame else { return }
                            let x = location.x - geometry[frame].origin.x
                            let tapped = proxy.value(atX: x, as: String.self)
                            selection = (tapped == selection) ? nil : tapped
                        }
                }
            }
        } else {
            content.chartXSelection(value: $selection)
        }
    }
}
