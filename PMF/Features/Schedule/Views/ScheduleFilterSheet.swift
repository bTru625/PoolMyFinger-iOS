//
//  ScheduleFilterSheet.swift
//  PMF
//

import SwiftUI

/// The filter sheet for Swim Times: a native sheet with two detents.
/// Mini shows the first two groups (Swim now, swimmer type); large shows all of
/// them. The system owns the grabber, the drag physics and the snapping.
struct ScheduleFilterSheet: View {
    /// The mini stop. Shared with the presenting view's `presentationDetents`.
    static let miniDetent: PresentationDetent = .fraction(0.45)

    @Bindable var viewModel: ScheduleViewModel
    @Binding var detent: PresentationDetent

    var body: some View {
        ScrollView {
            ScheduleFilterView(viewModel: viewModel, mode: detent == Self.miniDetent ? .mini : .full)
                .padding(.vertical, PMFSpacing.l)
        }
        .animation(.snappy(duration: 0.25), value: detent)
        .safeAreaInset(edge: .bottom) {
            Button(showResultsTitle) {
                viewModel.isFilterSheetPresented = false
            }
            .buttonStyle(.pmfPrimary)
            .padding(.horizontal, PMFSpacing.l)
            .padding(.bottom, PMFSpacing.s)
        }
        // The filter button always opens at full.
        .onDisappear { detent = .large }
    }

    private var resultCount: Int { viewModel.visiblePools(at: Date()).count }

    private var showResultsTitle: String {
        resultCount == 1 ? "Show 1 result" : "Show \(resultCount) results"
    }
}
