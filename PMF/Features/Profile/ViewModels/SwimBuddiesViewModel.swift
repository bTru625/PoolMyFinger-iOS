//
//  SwimBuddiesViewModel.swift
//  PMF
//

import SwiftUI

/// Drives Swim Buddies (P4) and Add a Swim Buddy (P5). ProfileView owns it so the
/// Swim Buddies row can show the number of incoming requests.
@MainActor
@Observable
final class SwimBuddiesViewModel {
    private(set) var buddies: [SwimBuddy] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    /// Set when an action fails; the screen shows it in an alert.
    var actionErrorMessage: String?

    private let repository: SwimBuddyRepository

    init(repository: SwimBuddyRepository = APISwimBuddyRepository()) {
        self.repository = repository
    }

    /// Accepted buddies, alphabetical.
    var acceptedBuddies: [SwimBuddy] { sorted(.accepted) }
    /// Requests the signed-in user can accept, decline or block, newest first.
    var incomingRequests: [SwimBuddy] { buddies.filter { $0.status == .pendingIncoming }.sorted { $0.since > $1.since } }
    /// Requests the signed-in user sent that haven't been answered, alphabetical.
    var outgoingRequests: [SwimBuddy] { sorted(.pendingOutgoing) }
    /// Drives the badge on the Profile row.
    var incomingRequestCount: Int { incomingRequests.count }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            buddies = try await repository.fetchBuddies()
            hasLoaded = true
        } catch {
            actionErrorMessage = "Couldn't load your Swim Buddies. Pull to try again."
        }
    }

    /// Forgets the signed-in user's buddies, e.g. after signing out.
    func reset() {
        buddies = []
        hasLoaded = false
        actionErrorMessage = nil
    }

    /// Sends a request. Throws a `SwimBuddyError` the Add screen shows under the field.
    @discardableResult
    func sendRequest(to rawUsername: String) async throws -> SwimBuddy {
        let username = Self.normalizedUsername(rawUsername)
        guard !username.isEmpty else { throw SwimBuddyError.userNotFound }
        let request = try await repository.sendRequest(toUsername: username)
        // Asking someone who had already asked accepts their request: that row changes.
        buddies.removeAll { $0.id == request.id || $0.username == request.username }
        buddies.append(request)
        return request
    }

    func accept(_ buddy: SwimBuddy) async {
        await perform {
            let accepted = try await self.repository.accept(buddy.id)
            self.replace(accepted)
        }
    }

    func decline(_ buddy: SwimBuddy) async {
        await perform {
            try await self.repository.decline(buddy.id)
            self.buddies.removeAll { $0.id == buddy.id }
        }
    }

    func block(_ buddy: SwimBuddy) async {
        await perform {
            try await self.repository.block(buddy.id)
            // Blocked users aren't listed.
            self.buddies.removeAll { $0.id == buddy.id }
        }
    }

    /// Removes an accepted buddy or cancels a sent request.
    func remove(_ buddy: SwimBuddy) async {
        await perform {
            try await self.repository.remove(buddy.id)
            self.buddies.removeAll { $0.id == buddy.id }
        }
    }

    /// Trims spaces and a leading "@", and lowercases: usernames match case-insensitively.
    static func normalizedUsername(_ raw: String) -> String {
        var username = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if username.hasPrefix("@") { username.removeFirst() }
        return username.lowercased()
    }

    private func sorted(_ status: SwimBuddy.Status) -> [SwimBuddy] {
        buddies
            .filter { $0.status == status }
            .sorted { $0.username.localizedCaseInsensitiveCompare($1.username) == .orderedAscending }
    }

    private func replace(_ buddy: SwimBuddy) {
        if let index = buddies.firstIndex(where: { $0.id == buddy.id }) {
            buddies[index] = buddy
        }
    }

    private func perform(_ action: () async throws -> Void) async {
        do {
            try await action()
        } catch {
            actionErrorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Something went wrong. Try again."
        }
    }
}
