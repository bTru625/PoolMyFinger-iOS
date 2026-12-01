//
//  AppConfig.swift
//  PMF
//
//  Settings the app reads from its Info.plist at launch. The values come from
//  Config/App.xcconfig and Config/Secrets.xcconfig (gitignored) through the build settings.
//

import Foundation

nonisolated struct AppConfig: Equatable, Sendable {
    /// The Supabase project URL, e.g. https://<project-ref>.supabase.co
    let supabaseURL: URL
    /// The publishable key (sb_publishable_...). Safe to ship in the app.
    let supabasePublishableKey: String
    /// The PMF backend (FastAPI) including its version, e.g. http://localhost:8000/v1 while developing.
    let apiBaseURL: URL

    enum Key {
        static let supabaseURL = "SupabaseURL"
        static let supabasePublishableKey = "SupabasePublishableKey"
        static let apiBaseURL = "APIBaseURL"
    }

    enum LoadError: Error, Equatable, CustomStringConvertible {
        case missing(key: String)
        case invalidURL(String)
        case secretKeyInApp
        case invalidAPIURL(String)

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
            case .invalidAPIURL(let value):
                return "APIBaseURL must be an https URL, or http to this Mac or the local "
                    + "network while developing (e.g. http://localhost:8000), got \"\(value)\"."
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

        let apiString = try value(for: Key.apiBaseURL, in: info)
        guard let apiURL = URL(string: apiString), isAllowedAPIURL(apiURL) else {
            throw LoadError.invalidAPIURL(apiString)
        }

        return AppConfig(supabaseURL: url, supabasePublishableKey: key, apiBaseURL: versioned(apiURL))
    }

    /// The app's routes live under `/v1` (contract section 1, "Versioning"). A base URL given
    /// without a path (http://localhost:8000) gets `/v1` added, so older settings keep working.
    static func versioned(_ url: URL) -> URL {
        let path = url.path().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return path.isEmpty ? url.appending(path: "v1") : url
    }

    /// https anywhere; plain http only to this Mac or the local network (development),
    /// which is also all that App Transport Security allows (NSAllowsLocalNetworking).
    private static func isAllowedAPIURL(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased(), !host.isEmpty else { return false }
        switch url.scheme {
        case "https":
            return true
        case "http":
            let localNames = ["localhost", "127.0.0.1", "::1"]
            let privatePrefixes = ["10.", "192.168."]
            return localNames.contains(host)
                || host.hasSuffix(".local")
                || privatePrefixes.contains(where: host.hasPrefix)
                || (16...31).contains(where: { host.hasPrefix("172.\($0).") })
        default:
            return false
        }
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
