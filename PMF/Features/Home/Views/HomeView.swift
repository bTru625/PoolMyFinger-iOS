//
//  HomeView.swift
//  PMF
//

import SwiftUI

/// Tab 1 (signed-in users). Next swim, goal progress, upcoming swims.
struct HomeView: View {
    var body: some View {
        NavigationStack {
            Text("Home")
                .navigationTitle("Home")
        }
    }
}

#Preview {
    HomeView()
}
