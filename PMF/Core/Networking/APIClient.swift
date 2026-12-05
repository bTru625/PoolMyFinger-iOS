//
//  APIClient.swift
//  PMF
//
//  Sends `Endpoint`s to the FastAPI backend (CLAUDE.md section 8: the app talks to the
//  backend only). Every route that needs an account gets `Authorization: Bearer <token>`
//  from the Supabase session. If the backend answers 401, the client refreshes the token
//  once and retries; a second 401 is reported as `.unauthorized`.
//

import Foundation
import OSLog
import SwiftUI

nonisolated struct APIClient: Sendable {
    /// Performs one HTTP request. `URLSession` in the app; a stub in tests.
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    let baseURL: URL
    private let tokens: (any AccessTokenProvider)?
    private let transport: Transport
    /// Where `sendCached` keeps saved answers; nil sends every request fresh (fixtures, tests).
    private let cache: ResponseCache?
    private static let log = Logger(subsystem: "PMF", category: "api")

    init(
        baseURL: URL,
        tokens: (any AccessTokenProvider)?,
        cache: ResponseCache? = nil,
        transport: @escaping Transport = { try await URLSession.shared.data(for: $0) }
    ) {
        self.baseURL = baseURL
        self.tokens = tokens
        self.cache = cache
        self.transport = transport
    }

    /// An answer that may be the saved copy.
    nonisolated struct Cached<Response: Sendable>: Sendable {
        let value: Response
        /// nil when the backend answered (or confirmed the saved copy with 304); otherwise when
        /// the saved copy shown instead was last confirmed.
        let savedAt: Date?
        /// Why the saved copy was shown (offline, the backend didn't answer).
        let reason: APIError?
    }

    /// For routes with an ETag (the pool catalog): sends the saved copy's ETag as
    /// If-None-Match, saves a new answer, and serves the saved copy when the backend can't be
    /// reached. Without a cache it is `send`.
    func sendCached<Response>(_ endpoint: Endpoint<Response>) async throws -> Cached<Response> {
        guard let cache else {
            return Cached(value: try await send(endpoint), savedAt: nil, reason: nil)
        }
        let key = Self.cacheKey(for: endpoint)
        let served = try await cache.serve(key) { etag in
            try await self.fetchConditionally(endpoint, etag: etag)
        }
        do {
            let value = try JSONCoding.decoder.decode(Response.self, from: served.body)
            return Cached(value: value, savedAt: served.savedAt, reason: served.reason)
        } catch {
            // A saved copy the app can no longer read (its model changed): forget it.
            await cache.remove(key)
            if let reason = served.reason { throw reason }
            throw APIError.decoding(String(describing: error))
        }
    }

    /// "pools?days=7": the path and query, one saved copy per URL.
    static func cacheKey<Response>(for endpoint: Endpoint<Response>) -> String {
        let path = endpoint.path.trimmingPrefix("/")
        guard !endpoint.query.isEmpty else { return String(path) }
        let query = endpoint.query.map { "\($0.name)=\($0.value ?? "")" }.joined(separator: "&")
        return "\(path)?\(query)"
    }

    /// One conditional GET: 304 → `.notModified`, 2xx → the body and its ETag, anything else
    /// thrown like `send` does.
    private func fetchConditionally<Response>(
        _ endpoint: Endpoint<Response>, etag: String?
    ) async throws -> ResponseCache.Fetched {
        var headers = ["Cache-Control": "no-cache"]
        if let etag { headers["If-None-Match"] = etag }
        var token = endpoint.requiresAuth ? try await currentToken(refresh: false) : nil
        var (data, response) = try await perform(endpoint, token: token, headers: headers)
        if response.statusCode == 401, endpoint.requiresAuth {
            token = try await currentToken(refresh: true)
            (data, response) = try await perform(endpoint, token: token, headers: headers)
        }
        switch response.statusCode {
        case 304:
            return .notModified
        case 200..<300:
            return .modified(data, etag: response.value(forHTTPHeaderField: "ETag"))
        default:
            _ = try decode(endpoint, data: data, response: response)
            throw APIError.http(status: response.statusCode, code: nil, detail: nil)
        }
    }

    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        var token = endpoint.requiresAuth ? try await currentToken(refresh: false) : nil
        var (data, response) = try await perform(endpoint, token: token)

        if response.statusCode == 401, endpoint.requiresAuth {
            // The token may have expired between the check and the request: refresh once.
            token = try await currentToken(refresh: true)
            (data, response) = try await perform(endpoint, token: token)
        }

        return try decode(endpoint, data: data, response: response)
    }

    // MARK: Steps

    func request<Response>(for endpoint: Endpoint<Response>, token: String?) -> URLRequest {
        var url = baseURL.appending(path: endpoint.path.trimmingPrefix("/"))
        if !endpoint.query.isEmpty {
            url.append(queryItems: endpoint.query)
        }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = endpoint.method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body = endpoint.body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func perform<Response>(
        _ endpoint: Endpoint<Response>, token: String?, headers: [String: String] = [:]
    ) async throws -> (Data, HTTPURLResponse) {
        var request = request(for: endpoint, token: token)
        if !headers.isEmpty {
            // The app keeps its own copy: URLSession's cache must not answer for the backend.
            request.cachePolicy = .reloadIgnoringLocalCacheData
            for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }
        }
        do {
            let (data, response) = try await transport(request)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.transport("Not an HTTP response")
            }
            return (data, http)
        } catch let error as URLError {
            Self.log.notice(
                "\(endpoint.method.rawValue, privacy: .public) \(endpoint.path, privacy: .public) failed: \(error.code.rawValue, privacy: .public)"
            )
            throw Self.isOffline(error) ? APIError.offline : APIError.transport(error.localizedDescription)
        }
    }

    private func decode<Response>(
        _ endpoint: Endpoint<Response>, data: Data, response: HTTPURLResponse
    ) throws -> Response {
        switch response.statusCode {
        case 200..<300:
            if Response.self == EmptyResponse.self, data.isEmpty || response.statusCode == 204 {
                return EmptyResponse() as! Response
            }
            do {
                return try JSONCoding.decoder.decode(Response.self, from: data)
            } catch {
                Self.log.error(
                    "\(endpoint.path, privacy: .public): unexpected JSON: \(String(describing: error), privacy: .public)"
                )
                throw APIError.decoding(String(describing: error))
            }
        case 401:
            throw APIError.unauthorized
        default:
            let body = Self.errorBody(from: data)
            Self.log.error(
                "\(endpoint.method.rawValue, privacy: .public) \(endpoint.path, privacy: .public) → \(response.statusCode, privacy: .public): \(body.code ?? "-", privacy: .public) \(body.detail ?? "-", privacy: .public)"
            )
            throw APIError.http(status: response.statusCode, code: body.code, detail: body.detail)
        }
    }

    private func currentToken(refresh: Bool) async throws -> String {
        guard let tokens else { throw APIError.notSignedIn }
        do {
            return refresh ? try await tokens.refreshedAccessToken() : try await tokens.accessToken()
        } catch let error as URLError where Self.isOffline(error) {
            throw APIError.offline
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.notSignedIn
        }
    }

    // MARK: Helpers

    /// The backend's error envelope (contract section 1):
    /// `{"code": "already_buddies", "detail": "You're already Swim Buddies.", "data": null,
    /// "fields": [{"path", "message"}] | null}`. Validation messages are added to `detail`.
    /// Also reads FastAPI's plain `{"detail": "..."}` and `{"detail": [{"msg"}]}`.
    static func errorBody(from data: Data) -> (code: String?, detail: String?) {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (nil, nil)
        }
        let code = object["code"] as? String
        var detail = object["detail"] as? String
        if let items = object["detail"] as? [[String: Any]] {
            let messages = items.compactMap { $0["msg"] as? String }
            detail = messages.isEmpty ? nil : messages.joined(separator: "\n")
        }
        if let fields = object["fields"] as? [[String: Any]], !fields.isEmpty {
            let messages = fields.compactMap { field -> String? in
                guard let message = field["message"] as? String else { return nil }
                let path = field["path"] as? String ?? ""
                return path.isEmpty ? message : "\(path): \(message)"
            }
            if !messages.isEmpty { detail = messages.joined(separator: "\n") }
        }
        return (code, detail)
    }

    /// The error text alone (kept for callers that only show a message).
    static func errorDetail(from data: Data) -> String? {
        errorBody(from: data).detail
    }

    private static func isOffline(_ error: URLError) -> Bool {
        [.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost,
         .cannotFindHost, .dataNotAllowed].contains(error.code)
    }
}

extension APIClient {
    /// For previews: nobody signed in, nothing listening at the address.
    static let preview = APIClient(baseURL: URL(string: "http://localhost:8000/v1")!, tokens: nil)
}

extension EnvironmentValues {
    /// The app's backend client. `PMFApp` sets the real one.
    @Entry var apiClient: APIClient = .preview
}
