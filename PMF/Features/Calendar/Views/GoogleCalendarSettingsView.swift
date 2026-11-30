//
//  GoogleCalendarSettingsView.swift
//  PMF
//

import SwiftUI

/// Profile > Google Calendar (P6): one switch to add planned swims to Google Calendar (on means
/// connected), the connected account, and Reconnect when Google refused the connection.
/// Also pushed from the Plan a swim sheet.
struct GoogleCalendarSettingsView: View {
    @State private var viewModel: GoogleCalendarSettingsViewModel

    init(viewModel: GoogleCalendarSettingsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    /// Not a default argument: in Swift 5 mode default values are evaluated off the main
    /// actor, and the view model is main-actor isolated.
    init() {
        self.init(viewModel: GoogleCalendarSettingsViewModel())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                if viewModel.hasLoaded {
                    switchCard
                    if viewModel.needsReconnect { reconnectCard }
                    if let message = viewModel.errorMessage {
                        Label(message, systemImage: "exclamationmark.circle")
                            .font(PMFFont.secondary)
                            .foregroundStyle(PMFColor.text)
                            .padding(PMFSpacing.m)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(PMFColor.accent2, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .padding(PMFSpacing.l)
        }
        .navigationTitle("Google Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .task { await viewModel.load() }
        .confirmationDialog(
            "Stop adding swims to Google Calendar?",
            isPresented: $viewModel.isConfirmingStop,
            titleVisibility: .visible
        ) {
            Button("Stop and keep the Pool My Finger calendar") {
                Task { await viewModel.stop(removeCalendar: false) }
            }
            Button("Stop and delete the Pool My Finger calendar", role: .destructive) {
                Task { await viewModel.stop(removeCalendar: true) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var switchCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.s) {
            HStack {
                Toggle("Add my swims to Google Calendar", isOn: Binding(
                    get: { viewModel.addsSwims },
                    set: { on in
                        if on {
                            Task { await viewModel.connect() }
                        } else {
                            viewModel.isConfirmingStop = true
                        }
                    }
                ))
                .font(PMFFont.body)
                .foregroundStyle(PMFColor.text)
                .tint(PMFColor.primary)
                .disabled(viewModel.isWorking)
                if viewModel.isWorking {
                    ProgressView().padding(.leading, PMFSpacing.s)
                }
            }
            if let connection = viewModel.connection {
                Text(connection.accountEmail)
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private var reconnectCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Label("Google stopped accepting Pool My Finger's access.", systemImage: "exclamationmark.triangle")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.text)
            Button("Reconnect") {
                Task { await viewModel.connect() }
            }
            .buttonStyle(.pmfSecondary)
            .disabled(viewModel.isWorking)
        }
        .padding(PMFSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PMFColor.accent2, in: RoundedRectangle(cornerRadius: PMFRadius.card, style: .continuous))
    }
}

#Preview("Connected") {
    NavigationStack {
        GoogleCalendarSettingsView(viewModel: GoogleCalendarSettingsViewModel(
            service: APICalendarService(client: .fixtures(.regular))
        ))
    }
}

#Preview("Not connected") {
    NavigationStack {
        GoogleCalendarSettingsView(viewModel: GoogleCalendarSettingsViewModel(
            service: APICalendarService(client: .fixtures(.empty))
        ))
    }
}
