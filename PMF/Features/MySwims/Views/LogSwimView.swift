//
//  LogSwimView.swift
//  PMF
//

import SwiftUI

/// Log a swim (F5). Pushed inside the My Swims NavigationStack from the "Log a swim" button.
struct LogSwimView: View {
    var body: some View {
        // TODO: Build Log a swim (F5): date, optional pool, optional notes, pool-length chip,
        // exercise list with repeats (F6), running totals, and Quick log.
        Color.clear
            .navigationTitle("Log a swim")
            .navigationBarTitleDisplayMode(.inline)
            .pmfScreenBackground()
    }
}

#Preview {
    NavigationStack {
        LogSwimView()
    }
}
