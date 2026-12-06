//
//  SwimBuddiesView.swift
//  PMF
//

import SwiftUI

/// P4. Incoming requests (Accept, Decline, Block), accepted buddies (Remove) and sent requests
/// (Cancel). "Add a Swim Buddy" (P5) opens from the toolbar.
struct SwimBuddiesView: View {
    @Bindable var viewModel: SwimBuddiesViewModel
    @State private var isShowingAdd = false
    @State private var buddyToRemove: SwimBuddy?
    @State private var requestToBlock: SwimBuddy?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                if !viewModel.incomingRequests.isEmpty {
                    ProfileSection(title: "Requests") {
                        ForEach(viewModel.incomingRequests) { request in
                            incomingRow(request)
                        }
                    }
                }

                ProfileSection(title: "Your Swim Buddies") {
                    if viewModel.acceptedBuddies.isEmpty {
                        emptyState
                    } else {
                        ForEach(viewModel.acceptedBuddies) { buddy in
                            buddyRow(buddy)
                        }
                    }
                }

                if !viewModel.outgoingRequests.isEmpty {
                    ProfileSection(title: "Sent") {
                        ForEach(viewModel.outgoingRequests) { request in
                            outgoingRow(request)
                        }
                    }
                }
            }
            .padding(PMFSpacing.l)
        }
        .navigationTitle("Swim Buddies")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isShowingAdd = true
                } label: {
                    Label("Add a Swim Buddy", systemImage: "person.badge.plus")
                }
            }
        }
        .sheet(isPresented: $isShowingAdd) {
            AddSwimBuddyView(viewModel: viewModel)
        }
        .refreshable { await viewModel.load() }
        .task {
            if !viewModel.hasLoaded { await viewModel.load() }
        }
        .alert(
            buddyToRemove.map { "Remove @\($0.username)?" } ?? "",
            isPresented: isPresented($buddyToRemove),
            presenting: buddyToRemove
        ) { buddy in
            Button("Remove", role: .destructive) {
                Task { await viewModel.remove(buddy) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Swims you already share stay in your plan, without the \"swimming with\" label.")
        }
        .alert(
            requestToBlock.map { "Block @\($0.username)?" } ?? "",
            isPresented: isPresented($requestToBlock),
            presenting: requestToBlock
        ) { request in
            Button("Block", role: .destructive) {
                Task { await viewModel.block(request) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Are you sure? They won't be able to send you requests, and they won't be told.")
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { viewModel.actionErrorMessage != nil },
                set: { if !$0 { viewModel.actionErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.actionErrorMessage ?? "")
        }
    }

    // MARK: - Rows

    private func incomingRow(_ request: SwimBuddy) -> some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            HStack(spacing: PMFSpacing.m) {
                identity(request, detail: "Wants to be your Swim Buddy")
                Spacer(minLength: PMFSpacing.s)
                Menu {
                    Button("Block @\(request.username)", systemImage: "hand.raised", role: .destructive) {
                        requestToBlock = request
                    }
                } label: {
                    moreIcon
                }
                .accessibilityLabel("More actions for @\(request.username)")
            }
            HStack(spacing: PMFSpacing.m) {
                Button("Decline") {
                    Task { await viewModel.decline(request) }
                }
                .buttonStyle(.pmfSecondary)
                Button("Accept") {
                    Task { await viewModel.accept(request) }
                }
                .buttonStyle(.pmfPrimary)
            }
        }
        .padding(PMFSpacing.l)
    }

    private func buddyRow(_ buddy: SwimBuddy) -> some View {
        HStack(spacing: PMFSpacing.m) {
            identity(buddy, detail: nil)
            Spacer(minLength: PMFSpacing.s)
            Menu {
                Button("Remove Swim Buddy", systemImage: "person.badge.minus", role: .destructive) {
                    buddyToRemove = buddy
                }
            } label: {
                moreIcon
            }
            .accessibilityLabel("More actions for @\(buddy.username)")
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.m)
    }

    private func outgoingRow(_ request: SwimBuddy) -> some View {
        HStack(spacing: PMFSpacing.m) {
            identity(request, detail: "Request sent")
            Spacer(minLength: PMFSpacing.s)
            Button("Cancel") {
                Task { await viewModel.remove(request) }
            }
            .font(PMFFont.chip)
            .foregroundStyle(PMFColor.primary)
            .accessibilityLabel("Cancel request to @\(request.username)")
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.m)
    }

    private func identity(_ buddy: SwimBuddy, detail: String?) -> some View {
        HStack(spacing: PMFSpacing.m) {
            ProfileAvatar(name: buddy.displayName ?? buddy.username)
            VStack(alignment: .leading, spacing: 2) {
                Text(buddy.displayName ?? "@\(buddy.username)")
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                if buddy.displayName != nil {
                    Text("@\(buddy.username)")
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
                if let detail {
                    Text(detail)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var moreIcon: some View {
        Image(systemName: "ellipsis")
            .font(.body.weight(.semibold))
            .foregroundStyle(PMFColor.primary)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text(viewModel.isLoading && !viewModel.hasLoaded
                 ? "Loading…"
                 : "No Swim Buddies yet. Add someone by their exact username, and once they accept you can plan swims together.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
            if viewModel.hasLoaded {
                Button("Add a Swim Buddy") { isShowingAdd = true }
                    .buttonStyle(.pmfSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PMFSpacing.l)
    }

    private func isPresented(_ item: Binding<SwimBuddy?>) -> Binding<Bool> {
        Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        )
    }
}

#Preview("With buddies") {
    NavigationStack {
        SwimBuddiesView(viewModel: SwimBuddiesViewModel())
    }
}

#Preview("Empty") {
    NavigationStack {
        SwimBuddiesView(viewModel: SwimBuddiesViewModel(repository: APISwimBuddyRepository(client: .fixtures(.empty))))
    }
}
