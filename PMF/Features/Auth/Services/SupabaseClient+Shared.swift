//
//  SupabaseClient+Shared.swift
//  PMF
//
//  The app's single Supabase client. It's only used for Supabase Auth: all app data goes
//  through the PMF backend API, which checks the access token this client provides.
//

import Foundation
import Supabase

extension SupabaseClient {
    /// The shared client, created on first use from `AppConfig.current`.
    ///
    /// The SDK stores the session in the Keychain and refreshes the access token by itself.
    nonisolated static let shared = SupabaseClient.make(config: .current)

    /// Builds a client for a given config (the app itself only uses `shared`).
    nonisolated static func make(config: AppConfig) -> SupabaseClient {
        SupabaseClient(
            supabaseURL: config.supabaseURL,
            supabaseKey: config.supabasePublishableKey,
            options: SupabaseClientOptions(
                // Emit the session saved in the Keychain right away at launch, even if
                // its access token has expired (the SDK then refreshes it). Without this
                // the SDK refreshes first, and an offline launch looks signed out.
                auth: .init(emitLocalSessionAsInitialSession: true)
            )
        )
    }
}
