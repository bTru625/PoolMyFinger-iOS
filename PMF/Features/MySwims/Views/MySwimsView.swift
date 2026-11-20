//
//  MySwimsView.swift
//  PMF
//

import SwiftUI

/// My Swims tab (F1, signed in only). The "Log a swim" button lives in the tab bar's
/// bottom accessory (`LogSwimAccessory`, installed by RootView), not in this view.
struct MySwimsView: View {
    @Bindable var viewModel: MySwimsViewModel

    var body: some View {
        NavigationStack(path: $viewModel.navigationPath) {
            ScrollView {
                // TODO: Progress, History and Goals (F1 to F4). Layout (switcher vs tabs) is TBD.
                Color.clear.frame(height: 1)
            }
            .navigationTitle("My Swims")
            .pmfScreenBackground()
            .navigationDestination(for: MySwimsRoute.self) { route in
                switch route {
                case .logSwim:
                    LogSwimView()
                }
            }
        }
    }
}

#Preview {
    MySwimsView(viewModel: MySwimsViewModel())
}
