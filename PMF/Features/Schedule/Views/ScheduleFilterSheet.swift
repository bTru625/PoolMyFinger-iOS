//
//  ScheduleFilterSheet.swift
//  PMF
//

import SwiftUI

/// The filter sheet for Swim Times: a native sheet with two detents.
/// Mini (half height, the default) shows the first two groups (Swim now, swimmer type) and a
/// "More filters" button; large shows all of them. The system owns the grabber, the drag physics and the snapping.
struct ScheduleFilterSheet: View {
    /// The mini stop. Shared with the presenting view's `presentationDetents`.
    static let miniDetent: PresentationDetent = .fraction(0.5)

    @Bindable var viewModel: ScheduleViewModel
    @Binding var detent: PresentationDetent

    var body: some View {
        ScrollView {
            ScheduleFilterView(viewModel: viewModel, mode: isMini ? .mini : .full)
            .padding(.top, PMFSpacing.xxl)
            .padding(.bottom, PMFSpacing.l)
        }
        .animation(.snappy(duration: 0.25), value: detent)
        // "More filters" (mini only) sits right above the results button, at the bottom edge.
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PMFSpacing.m) {
                if isMini {
                    Button {
                        detent = .large
                    } label: {
                        Label("More filters", systemImage: "chevron.up")
                    }
                    .buttonStyle(.pmfSecondary)
                    .transition(.opacity)
                }
                Button(showResultsTitle) {
                    viewModel.isFilterSheetPresented = false
                }
                .buttonStyle(.pmfPrimary)
            }
            .padding(.horizontal, PMFSpacing.l)
            .padding(.bottom, PMFSpacing.s)
        }
        // Always opens at the half-height stop.
        .onDisappear { detent = Self.miniDetent }
        // Previously the filter button always opened at full:
        // .onDisappear { detent = .large }
    }

    private var isMini: Bool { detent == Self.miniDetent }

    private var resultCount: Int { viewModel.visiblePools(at: Date()).count }

    private var showResultsTitle: String {
        resultCount == 1 ? "Show 1 result" : "Show \(resultCount) results"
    }
}
