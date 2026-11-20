//
//  LogSwimAccessory.swift
//  PMF
//

import SwiftUI

/// The "Log a swim" button for My Swims, shown in the system's bottom accessory slot above
/// the tab bar (RootView installs it). When the tab bar collapses on scroll, the system moves
/// the accessory down beside the collapsed tab button at the same height. The system supplies
/// the glass container, so this view is just the content.
struct LogSwimAccessory: View {
    @Bindable var viewModel: MySwimsViewModel

    var body: some View {
        Button {
            viewModel.logSwim()
        } label: {
            Label("Log a swim", systemImage: "plus.circle.fill")
                .font(PMFFont.chip)
                .foregroundStyle(PMFColor.primary)
                .padding(.horizontal, PMFSpacing.l)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
