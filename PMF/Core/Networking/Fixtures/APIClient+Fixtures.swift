//
//  APIClient+Fixtures.swift
//  PMF
//
//  Which client the repositories use. Today every route is answered by `FixtureServer`
//  from the bundled JSON. When the backend has a route, point `appData` at the real client
//  (the one `PMFApp` builds with the Supabase token provider); repositories don't change.
//

import Foundation

nonisolated extension APIClient {
    /// The client every repository uses by default.
    // TODO: (Backend) Switch to the real `APIClient` once the backend's routes exist (backend docs/contract/api-contract.md).
    static let appData: APIClient = .fixtures(FixtureServer.shared)

    /// A client whose requests are answered by `server` instead of the network.
    static func fixtures(_ server: FixtureServer) -> APIClient {
        APIClient(
            baseURL: URL(string: "https://fixtures.pmf.invalid")!,
            tokens: FixtureTokens(),
            transport: { request in try await server.respond(to: request) }
        )
    }

    /// A fresh fixture server for one scenario, with no delay. For previews and tests.
    static func fixtures(_ scenario: FixtureScenario) -> APIClient {
        .fixtures(FixtureServer(scenario: scenario, latency: .zero))
    }
}

/// Lets fixture requests through routes that need an account. Never used with the network.
nonisolated struct FixtureTokens: AccessTokenProvider {
    func accessToken() async throws -> String { "fixture-token" }
    func refreshedAccessToken() async throws -> String { "fixture-token" }
}
