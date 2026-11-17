//
//  AppConfig.swift
//  PMF
//
//  Settings the app reads from its Info.plist at launch. The values come from
//  Config/Secrets.xcconfig (gitignored) through the build settings.
//

import Foundation

nonisolated struct AppConfig: Equatable, Sendable {
    /// The Supabase project URL, e.g. https://<project-ref>.supabase.co
    let supabaseURL: URL
    /// The publishable key (sb_publishable_...). Safe to ship in the app.
    let supabasePublishableKey: String

    enum Key {
        static let supabaseURL = "SupabaseURL"
        static let supabasePublishableKey = "SupabasePublishableKey"
    }

    enum LoadError: Error, Equatable, CustomStringConvertible {
        case missing(key: String)
        case invalidURL(String)
        case secretKeyInApp

        var description: String {
            switch self {
            case .missing(let key):
                return "\(key) is not set. Copy Config/Secrets.example.xcconfig to "
                    + "Config/Secrets.xcconfig, fill it in, then build again."
            case .invalidURL(let value):
                return "SupabaseURL must be an https URL like https://<project-ref>.supabase.co, "
                    + "got \"\(value)\". In xcconfig files, write https:/$()/... ."
            case .secretKeyInApp:
                return "SupabasePublishableKey is a secret key (sb_secret_...). Secret keys "
                    + "bypass Row Level Security and must never ship in the app: use the "
                    + "publishable key (sb_publishable_...)."
            }
        }
    }

    /// Reads and checks the values from an Info.plist dictionary.
    static func load(from info: [String: Any]) throws -> AppConfig {
        let urlString = try value(for: Key.supabaseURL, in: info)
        guard let url = URL(string: urlString), url.scheme == "https", url.host != nil else {
            throw LoadError.invalidURL(urlString)
        }

        let key = try value(for: Key.supabasePublishableKey, in: info)
        guard !key.hasPrefix("sb_secret_") else {
            throw LoadError.secretKeyInApp
        }

        return AppConfig(supabaseURL: url, supabasePublishableKey: key)
    }

    /// The app's config, from the main bundle. Stops the app with a clear message when
    /// the setup is missing, since nothing that talks to Supabase can work without it.
    static let current: AppConfig = {
        do {
            return try load(from: Bundle.main.infoDictionary ?? [:])
        } catch {
            fatalError("App config: \(error)")
        }
    }()

    /// A trimmed, non-empty string. An unset build setting leaves the plist value empty,
    /// and an unexpanded one leaves "$(NAME)": both count as missing.
    private static func value(for key: String, in info: [String: Any]) throws -> String {
        let raw = (info[key] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, !raw.hasPrefix("$(") else {
            throw LoadError.missing(key: key)
        }
        return raw
    }
}
