//
//  Endpoint.swift
//  PMF
//
//  One backend route, described as data: method, path, query, body, and the type the JSON
//  response decodes to. Features declare their own endpoints next to their repositories
//  (e.g. `extension Endpoint where Response == [PoolResponse]`), and `APIClient` sends them.
//

import Foundation

nonisolated enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

nonisolated struct Endpoint<Response: Decodable & Sendable>: Sendable {
    var method: HTTPMethod
    /// Relative to the API base URL, e.g. "me" or "pools/123".
    var path: String
    var query: [URLQueryItem]
    /// JSON body, already encoded with `JSONCoding.encoder`.
    var body: Data?
    /// Sends `Authorization: Bearer <access token>`. False only for public catalog routes.
    var requiresAuth: Bool

    init(
        _ method: HTTPMethod = .get,
        _ path: String,
        query: [URLQueryItem] = [],
        body: Data? = nil,
        requiresAuth: Bool = true
    ) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.requiresAuth = requiresAuth
    }

    /// An endpoint with a JSON body (snake_case keys, ISO 8601 dates).
    static func json<Body: Encodable>(
        _ method: HTTPMethod,
        _ path: String,
        body: Body,
        requiresAuth: Bool = true
    ) throws -> Endpoint {
        Endpoint(method, path, body: try JSONCoding.encoder.encode(body), requiresAuth: requiresAuth)
    }
}

/// The response type for routes that return nothing (204 No Content).
nonisolated struct EmptyResponse: Decodable, Sendable, Equatable {}
