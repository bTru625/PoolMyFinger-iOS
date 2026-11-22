//
//  ConnectAppleHealthView.swift
//  PMF
//
//  L1 Connect Apple Health (Phase 2). Not linked from Profile or My Swims yet: that needs a
//  Core/Navigation destination so those features don't import this one.
//

import SwiftUI

struct ConnectAppleHealthView: View {
    @State private var viewModel: HealthImportViewModel

    init(service: any HealthKitService) {
        _viewModel = State(initialValue: HealthImportViewModel(service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                statusCard
                if viewModel.state == .connected {
                    swimsCard
                }
            }
            .padding(PMFSpacing.l)
        }
        .pmfScreenBackground()
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var statusCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            switch viewModel.state {
            case .unavailable:
                Text("Apple Health isn't available on this device.")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
            case .notConnected, .failed:
                if case .failed(let message) = viewModel.state {
                    Text(message)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                Button("Connect Apple Health") {
                    Task { await viewModel.connect() }
                }
                .buttonStyle(.pmfPrimary)
            case .connecting:
                HStack(spacing: PMFSpacing.s) {
                    ProgressView()
                    Text("Connecting…")
                        .font(PMFFont.body)
                }
                .frame(maxWidth: .infinity)
            case .connected:
                Label("Connected", systemImage: "checkmark.circle.fill")
                    .font(PMFFont.headline)
                    .foregroundStyle(PMFColor.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private var swimsCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Last \(HealthImportViewModel.importDays) days")
                .pmfEyebrow()
            if viewModel.swims.isEmpty {
                Text("No swims found")
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.textSecondary)
            } else {
                ForEach(viewModel.swims) { swim in
                    HStack {
                        Text(swim.start, format: .dateTime.weekday(.abbreviated).month().day())
                            .font(PMFFont.body)
                        Spacer()
                        if let metres = swim.metres {
                            Text("\(Int(metres)) m")
                                .font(PMFFont.secondary)
                                .foregroundStyle(PMFColor.textSecondary)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }
}

#Preview("Not connected") {
    NavigationStack {
        ConnectAppleHealthView(service: PreviewHealthKitService())
    }
}

#Preview("Unavailable") {
    NavigationStack {
        ConnectAppleHealthView(service: PreviewHealthKitService(isAvailable: false))
    }
}
