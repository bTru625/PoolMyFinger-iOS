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
        .sheet(isPresented: $viewModel.isConfirmingStop) {
            StopAddingSwimsSheet(
                onStop: { removeCalendar in
                    Task { await viewModel.stop(removeCalendar: removeCalendar) }
                }
            )
            .presentationDetents([.height(340)])
            .presentationDragIndicator(.visible)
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
            Label("Google stopped accepting Flowt's access.", systemImage: "exclamationmark.triangle")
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

/// The bottom sheet that asks what to do with the Flowt calendar when the user stops adding
/// swims to Google Calendar.
private struct StopAddingSwimsSheet: View {
    /// `true` also deletes the Flowt calendar in Google.
    let onStop: (Bool) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.l) {
            Text("Stop adding swims to Google Calendar?")
                .font(.title3.weight(.semibold))
                .foregroundStyle(PMFColor.text)
                .padding(.top, PMFSpacing.xl)
            VStack(spacing: PMFSpacing.s) {
                Button {
                    dismiss()
                    onStop(false)
                } label: {
                    Text("Stop and keep the Flowt calendar")
                }
                .buttonStyle(.pmfPrimary)
                Button {
                    dismiss()
                    onStop(true)
                } label: {
                    Text("Stop and delete the Flowt calendar")
                        .foregroundStyle(Color(uiColor: .systemRed))
                }
                .buttonStyle(.pmfSecondary)
                Button("Cancel") { dismiss() }
                    .buttonStyle(.pmfSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, PMFSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfScreenBackground()
    }
}
