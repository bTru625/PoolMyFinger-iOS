//
//  ScheduleFilterSheet.swift
//  PMF
//

import SwiftUI

/// The filter sheet for Swim Times: a native sheet that always opens at full height and shows
/// every filter (decided 2026-12-05; the half-height "mini" stop and its "More filters" button
/// were dropped). Swiping down closes it.
struct ScheduleFilterSheet: View {
    @Bindable var viewModel: ScheduleViewModel

    var body: some View {
        ScrollView {
            ScheduleFilterView(viewModel: viewModel, mode: .full)
            .padding(.top, PMFSpacing.xxl)
            .padding(.bottom, PMFSpacing.l)
        }
        .safeAreaInset(edge: .bottom) {
            Button(showResultsTitle) {
                viewModel.isFilterSheetPresented = false
            }
            .buttonStyle(.pmfPrimary)
            .padding(.horizontal, PMFSpacing.l)
            .padding(.bottom, PMFSpacing.s)
        }
    }

    private var resultCount: Int { viewModel.visiblePools(at: Date()).count }

    private var showResultsTitle: String {
        resultCount == 1 ? "Show 1 result" : "Show \(resultCount) results"
    }
}
