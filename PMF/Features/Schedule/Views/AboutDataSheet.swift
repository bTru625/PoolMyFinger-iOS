//
//  AboutDataSheet.swift
//  PMF
//

import SwiftUI

/// S6: where the pool data comes from. Opened from Swim Times and pool detail.
struct AboutDataSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Text("Pool locations come from the City of Montréal's open data (Piscines municipales), licensed CC-BY 4.0. Schedules are collected from the City's pool pages and can change without notice, so each pool shows when it was last verified.")
                .padding(PMFSpacing.l)
                .frame(maxHeight: .infinity, alignment: .top)
                .navigationTitle("About this data")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
        .presentationDetents([.medium])
    }
}
