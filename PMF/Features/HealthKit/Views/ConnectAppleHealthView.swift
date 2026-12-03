//
//  ConnectAppleHealthView.swift
//  PMF
//
//  L1 Connect Apple Health (Phase 2). Opened from Profile, My Swims and onboarding's third
//  page through `appleHealthDestination` (RootView), so those features don't import this one.
//  Not connected: "Import the last 90 days" or "Only new swims from now on". Connected: the
//  status, Sync now, and a link to the Health app, where access is turned off (an app can't
//  remove its own access). Done runs `onFinished` and closes the page. After the first
//  connect, the leaderboard opt-in sheet shows once.
//

import SwiftUI

struct ConnectAppleHealthView: View {
    let onFinished: @MainActor () -> Void

    @State private var viewModel: HealthImportViewModel
    @State private var toastMessage: PMFToastMessage?
    @Environment(AppleHealthLink.self) private var link: AppleHealthLink?
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    #if DEBUG
    /// Debug builds only: treat workouts typed into Health by hand as recorded, so the import
    /// can be tested on the Simulator (HealthImportRules).
    @AppStorage(HealthImportRules.debugAcceptsHandEnteredKey) private var acceptsHandEntered = false
    #endif

    init(
        service: any HealthKitService,
        repository: any HealthSyncRepository = APIHealthSyncRepository(),
        userID: UUID?,
        onFinished: @escaping @MainActor () -> Void = {}
    ) {
        self.onFinished = onFinished
        _viewModel = State(initialValue: HealthImportViewModel(
            service: service,
            repository: repository,
            store: userID.map { HealthSyncStore(userID: $0) }
        ))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                #if DEBUG
                Toggle(isOn: $acceptsHandEntered) {
                    Text("DEBUG: count hand-entered Health swims as recorded")
                        .font(.caption.monospaced())
                        .foregroundStyle(PMFColor.textSecondary)
                }
                #endif
                statusCard
            }
            .padding(PMFSpacing.l)
        }
        .pmfScreenBackground()
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if viewModel.state == .connected {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onFinished()
                        dismiss()
                    }
                }
            }
        }
        .pmfToast($toastMessage)
        .sheet(isPresented: $viewModel.offersLeaderboards) {
            LeaderboardOptInSheet { buddies, publicBoard in
                await viewModel.saveLeaderboards(buddies: buddies, publicBoard: publicBoard)
            }
        }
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
                        .foregroundStyle(PMFColor.accent2)
                }
                Button("Import the last \(HealthImportViewModel.importDays) days") {
                    Task { await connect(.last90Days) }
                }
                .buttonStyle(.pmfPrimary)
                Button("Only new swims from now on") {
                    Task { await connect(.onlyNew) }
                }
                .buttonStyle(.pmfSecondary)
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
                if let error = viewModel.syncError {
                    Text(error)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.accent2)
                }
                Button(viewModel.isSyncing ? "Syncing…" : "Sync now") {
                    Task { await sync() }
                }
                .buttonStyle(.pmfSecondary)
                .disabled(viewModel.isSyncing)
                Button {
                    if let url = URL(string: "x-apple-health://") { openURL(url) }
                } label: {
                    Label("Manage access in the Health app", systemImage: "heart.text.square")
                        .font(PMFFont.body)
                        .foregroundStyle(PMFColor.primary)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    private func connect(_ start: HealthImportViewModel.ImportStart) async {
        let result = await viewModel.connect(start)
        if viewModel.state == .connected { link?.isConnected = true }
        report(result)
    }

    private func sync() async {
        report(await viewModel.sync())
    }

    private func report(_ result: HealthSync.Result?) {
        guard let result, result.changedSwims else { return }
        link?.noteSwimsChanged()
        if let text = HealthImportViewModel.toastText(for: result) {
            toastMessage = .success(text)
        }
    }
}

/// The leaderboard opt-in (L2), once, after the first connect: two switches, both off. Done
/// saves them; Not now leaves both off (Profile's Leaderboards page can turn them on later).
struct LeaderboardOptInSheet: View {
    let onSave: @MainActor (_ buddies: Bool, _ publicBoard: Bool) async -> Bool

    @State private var buddies = false
    @State private var publicBoard = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                VStack(alignment: .leading, spacing: PMFSpacing.m) {
                    Toggle("Swim Buddies leaderboard", isOn: $buddies)
                    Divider().overlay(PMFColor.separator)
                    Toggle("Public leaderboard", isOn: $publicBoard)
                    Text("Your username will be visible to everyone on the public leaderboard.")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                .font(PMFFont.body)
                .tint(PMFColor.primary)
                .pmfCard(padding: PMFSpacing.l)

                if let errorMessage {
                    Text(errorMessage)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.accent2)
                }
                Spacer()
            }
            .padding(PMFSpacing.l)
            .pmfScreenBackground()
            .navigationTitle("Leaderboards")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSaving ? "Saving…" : "Done") {
                        Task { await save() }
                    }
                    .disabled(isSaving)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func save() async {
        guard buddies || publicBoard else {
            dismiss()
            return
        }
        isSaving = true
        defer { isSaving = false }
        if await onSave(buddies, publicBoard) {
            dismiss()
        } else {
            errorMessage = "Couldn't save. Try again."
        }
    }
}

#Preview("Not connected") {
    NavigationStack {
        ConnectAppleHealthView(
            service: PreviewHealthKitService(),
            repository: APIHealthSyncRepository(client: .fixtures(.regular)),
            userID: UUID()
        )
    }
}

#Preview("Unavailable") {
    NavigationStack {
        ConnectAppleHealthView(
            service: PreviewHealthKitService(isAvailable: false),
            repository: APIHealthSyncRepository(client: .fixtures(.regular)),
            userID: UUID()
        )
    }
}

#Preview("Leaderboard opt-in") {
    Text("Connect Apple Health")
        .sheet(isPresented: .constant(true)) {
            LeaderboardOptInSheet { _, _ in true }
        }
}
