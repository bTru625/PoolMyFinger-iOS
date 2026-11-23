//
//  MySwimsView.swift
//  PMF
//

import SwiftUI

/// My Swims tab (F1, signed in only): no page title. From the top: the accomplishments card,
/// the graphs card (time and distance by week and by month; hidden until something is logged),
/// then the past swims as horizontal cards. Tapping one opens its details in a bottom sheet
/// (edit and delete from its ⋯ menu). "Log a swim" is in the tab bar's bottom accessory (RootView).
struct MySwimsView: View {
    @Bindable var viewModel: MySwimsViewModel

    var body: some View {
        NavigationStack(path: $viewModel.navigationPath) {
            ScrollView {
                let now = Date()
                VStack(alignment: .leading, spacing: PMFSpacing.l) {
                    SwimAccomplishmentsCard(accomplishments: viewModel.accomplishments())
                    if viewModel.hasSwims {
                        SwimProgressView(viewModel: viewModel, now: now)
                    }
                    pastSwims
                }
                .padding(PMFSpacing.l)
            }
            .toolbar(.hidden, for: .navigationBar)
            .pmfScreenBackground()
            .task { await viewModel.load() }
            // "Log a swim" is in the tab bar's bottom accessory (RootView, LogSwimAccessory), so
            // the system slides it down beside the tab bar when that minimizes. A bottom safe-area
            // inset didn't move: minimizing the tab bar doesn't change the safe area.
            // .safeAreaInset(edge: .bottom, alignment: .trailing) {
            //     LogSwimButton { viewModel.logSwim() }
            //         .padding(.horizontal, PMFSpacing.l)
            //         .padding(.bottom, PMFSpacing.s)
            // }
            .sheet(item: $viewModel.selectedSession) { session in
                SwimDetailSheet(
                    session: session,
                    repository: viewModel.repository,
                    onChanged: { await viewModel.load() },
                    onDelete: { await viewModel.deleteSession(id: $0) }
                )
            }
            .navigationDestination(for: MySwimsRoute.self) { route in
                switch route {
                case .logSwim:
                    LogSwimView(repository: viewModel.repository, onSaved: { _ in
                        await viewModel.load()
                    })
                }
            }
        }
    }

    // MARK: Past swims

    private var pastSwims: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Past swims")
                .pmfEyebrow()
            if viewModel.hasSwims {
                LazyVStack(spacing: PMFSpacing.s) {
                    ForEach(viewModel.pastSwims) { session in
                        Button {
                            viewModel.select(session)
                        } label: {
                            SwimSessionCard(session: session)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else if viewModel.hasLoaded {
                Text("No swims logged yet")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
    }
}

#Preview("Regular") {
    MySwimsView(viewModel: MySwimsViewModel())
}

#Preview("No swims") {
    MySwimsView(viewModel: MySwimsViewModel(repository: APIMySwimsRepository(client: .fixtures(.empty))))
}
