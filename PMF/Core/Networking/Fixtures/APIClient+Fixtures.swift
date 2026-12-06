//
//  APIClient+Fixtures.swift
//  PMF
//
//  Which client the repositories use. The app talks to the real backend (`APIClient.live`,
//  `API_BASE_URL` with the Supabase access token). SwiftUI previews and the unit tests use
//  `FixtureServer`, which answers the same routes from the bundled JSON, so they work offline.
//  Set the environment variable PMF_FIXTURES=1 in the scheme to run the app on fixtures.
//

import Foundation

nonisolated extension APIClient {
    /// The client every repository uses by default.
    static let appData: APIClient = AppDataSource.usesFixtures ? .fixtures(FixtureServer.shared) : .live

    /// The FastAPI backend at `API_BASE_URL`, with the signed-in user's access token
    /// (`AppAccessToken.shared`, which `PMFApp` connects to Supabase Auth).
    /// Keeps the pool schedules for offline use (`sendCached`, `ResponseCache.shared`).
    static let live = APIClient(
        baseURL: AppConfig.current.apiBaseURL, tokens: AppAccessToken.shared, cache: .shared
    )

    /// A client whose requests are answered by `server` instead of the network.
    static func fixtures(_ server: FixtureServer) -> APIClient {
        APIClient(
            baseURL: URL(string: "https://fixtures.pmf.invalid/v1")!,
            tokens: FixtureTokens(),
            transport: { request in try await server.respond(to: request) }
        )
    }

    /// A fresh fixture server for one scenario, with no delay. For previews and tests.
    static func fixtures(_ scenario: FixtureScenario) -> APIClient {
        .fixtures(FixtureServer(scenario: scenario, latency: .zero))
    }
}

/// Whether `APIClient.appData` answers from the fixtures instead of the backend.
nonisolated enum AppDataSource {
    static let usesFixtures: Bool = {
        let environment = ProcessInfo.processInfo.environment
        return environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
            || environment["XCTestConfigurationFilePath"] != nil
            || environment["XCTestBundlePath"] != nil
            || environment["PMF_FIXTURES"] == "1"
            || debugSwitch
    }()

    /// Profile > Feature Tester's "Use sample data" (development builds, from the next launch).
    private static var debugSwitch: Bool {
        #if DEBUG
        DebugDefaults.usesSampleData
        #else
        false
        #endif
    }
}

/// The access token for `APIClient.live`. `PMFApp` sets `provider` to the Supabase Auth
/// service at launch, so Core never imports the Auth feature.
nonisolated final class AppAccessToken: AccessTokenProvider, @unchecked Sendable {
    static let shared = AppAccessToken()

    private let lock = NSLock()
    private var _provider: (any AccessTokenProvider)?

    var provider: (any AccessTokenProvider)? {
        get { lock.withLock { _provider } }
        set { lock.withLock { _provider = newValue } }
    }

    func accessToken() async throws -> String {
        guard let provider else { throw APIError.notSignedIn }
        return try await provider.accessToken()
    }

    func refreshedAccessToken() async throws -> String {
        guard let provider else { throw APIError.notSignedIn }
        return try await provider.refreshedAccessToken()
    }
}

/// Lets fixture requests through routes that need an account. Never used with the network.
nonisolated struct FixtureTokens: AccessTokenProvider {
    func accessToken() async throws -> String { "fixture-token" }
    func refreshedAccessToken() async throws -> String { "fixture-token" }
}
