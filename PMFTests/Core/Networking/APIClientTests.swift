//
//  APIClientTests.swift
//  PMFTests
//
//  The client runs against a stub transport: no network, no backend.
//

import Foundation
import Testing
@testable import PMF

/// Answers requests from a list, in order, and keeps every request it got.
private final class StubTransport: @unchecked Sendable {
    struct Reply {
        var status: Int
        var body: String = ""
        var error: URLError?
    }

    private(set) var requests: [URLRequest] = []
    private var replies: [Reply]

    init(_ replies: [Reply]) {
        self.replies = replies
    }

    func send(_ request: URLRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        let reply = replies.isEmpty ? Reply(status: 500) : replies.removeFirst()
        if let error = reply.error { throw error }
        let response = HTTPURLResponse(
            url: request.url!, statusCode: reply.status, httpVersion: nil, headerFields: nil)!
        return (Data(reply.body.utf8), response)
    }
}

private final class StubTokens: AccessTokenProvider, @unchecked Sendable {
    var current = "token-1"
    var refreshed = "token-2"
    var error: Error?
    private(set) var refreshCount = 0

    func accessToken() async throws -> String {
        if let error { throw error }
        return current
    }

    func refreshedAccessToken() async throws -> String {
        refreshCount += 1
        if let error { throw error }
        return refreshed
    }
}

private struct Item: Decodable, Sendable, Equatable {
    let poolName: String
    let lastVerifiedAt: Date?
}

struct APIClientTests {
    private let base = URL(string: "http://localhost:8000")!
    private let tokens = StubTokens()
    private let meJSON = #"{"id": "2b7c1f0e-6a4d-4c1e-9a53-5f0d7c2e8b41", "email": "swimmer@example.com", "is_anonymous": false}"#

    private func client(_ transport: StubTransport, tokens: StubTokens? = nil) -> APIClient {
        APIClient(baseURL: base, tokens: tokens ?? self.tokens, transport: { try await transport.send($0) })
    }

    // MARK: Requests

    @Test func buildsTheRequest() {
        let api = APIClient(baseURL: base, tokens: nil)
        let endpoint = Endpoint<EmptyResponse>(
            .get, "/pools", query: [URLQueryItem(name: "borough", value: "RDPPAT")])

        let request = api.request(for: endpoint, token: "abc")

        #expect(request.url?.absoluteString == "http://localhost:8000/pools?borough=RDPPAT")
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer abc")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == nil)
    }

    @Test func jsonBodyUsesSnakeCase() throws {
        struct NewFavorite: Encodable { let poolId: Int }
        let api = APIClient(baseURL: base, tokens: nil)
        let endpoint = try Endpoint<EmptyResponse>.json(.post, "favorites", body: NewFavorite(poolId: 7))

        let request = api.request(for: endpoint, token: nil)

        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(String(data: request.httpBody ?? Data(), encoding: .utf8) == #"{"pool_id":7}"#)
    }

    @Test func sendsTheAccessToken() async throws {
        let transport = StubTransport([.init(status: 200, body: meJSON)])

        let me = try await client(transport).send(.me)

        #expect(me == MeResponse(
            id: UUID(uuidString: "2B7C1F0E-6A4D-4C1E-9A53-5F0D7C2E8B41")!,
            email: "swimmer@example.com",
            isAnonymous: false))
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer token-1")
    }

    @Test func publicRouteSendsNoToken() async throws {
        let transport = StubTransport([.init(status: 200, body: "{}")])
        let api = APIClient(baseURL: base, tokens: nil, transport: { try await transport.send($0) })

        _ = try await api.send(Endpoint<EmptyResponse>(.get, "pools", requiresAuth: false))

        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func signedInRouteWithoutAnAccountFailsEarly() async {
        let transport = StubTransport([])
        let api = APIClient(baseURL: base, tokens: nil, transport: { try await transport.send($0) })

        await #expect(throws: APIError.notSignedIn) { try await api.send(.me) }
        #expect(transport.requests.isEmpty)
    }

    // MARK: 401 handling

    @Test func expiredTokenIsRefreshedOnceAndRetried() async throws {
        let transport = StubTransport([.init(status: 401), .init(status: 200, body: meJSON)])

        _ = try await client(transport).send(.me)

        #expect(tokens.refreshCount == 1)
        #expect(transport.requests.map { $0.value(forHTTPHeaderField: "Authorization") }
            == ["Bearer token-1", "Bearer token-2"])
    }

    @Test func secondRefusalIsUnauthorized() async {
        let transport = StubTransport([.init(status: 401), .init(status: 401)])

        await #expect(throws: APIError.unauthorized) { try await client(transport).send(.me) }
        #expect(transport.requests.count == 2)
    }

    // MARK: Errors

    @Test func fastAPIDetailIsKept() async {
        let transport = StubTransport([.init(status: 404, body: #"{"detail": "Pool not found"}"#)])

        await #expect(throws: APIError.http(status: 404, code: nil, detail: "Pool not found")) {
            try await client(transport).send(.me)
        }
    }

    @Test func errorEnvelopeGivesTheCode() async {
        let body = #"{"code": "already_buddies", "detail": "You're already Swim Buddies.", "data": null, "fields": null}"#
        let transport = StubTransport([.init(status: 409, body: body)])

        await #expect(throws: APIError.http(status: 409, code: "already_buddies", detail: "You're already Swim Buddies.")) {
            try await client(transport).send(.me)
        }
    }

    @Test func envelopeFieldsAreJoined() {
        let body = #"{"code": "validation_error", "detail": "Invalid", "data": null, "fields": [{"path": "username", "message": "too short"}]}"#

        let parsed = APIClient.errorBody(from: Data(body.utf8))
        #expect(parsed.code == "validation_error")
        #expect(parsed.detail == "username: too short")
    }

    @Test func validationErrorsAreJoined() {
        let body = #"{"detail": [{"loc": ["body", "username"], "msg": "too short"}, {"msg": "bad"}]}"#

        #expect(APIClient.errorDetail(from: Data(body.utf8)) == "too short\nbad")
    }

    @Test func offlineIsReportedAsOffline() async {
        let transport = StubTransport([.init(status: 0, error: URLError(.notConnectedToInternet))])

        await #expect(throws: APIError.offline) { try await client(transport).send(.me) }
    }

    @Test func backendNotRunningIsReportedAsOffline() async {
        let transport = StubTransport([.init(status: 0, error: URLError(.cannotConnectToHost))])

        await #expect(throws: APIError.offline) { try await client(transport).send(.me) }
    }

    @Test func unexpectedJSONIsADecodingError() async {
        let transport = StubTransport([.init(status: 200, body: #"{"id": "not-a-uuid"}"#)])

        do {
            _ = try await client(transport).send(.me)
            Issue.record("Expected a decoding error")
        } catch let error as APIError {
            guard case .decoding = error else {
                Issue.record("Expected .decoding, got \(error)")
                return
            }
        } catch {
            Issue.record("Expected APIError, got \(error)")
        }
    }

    @Test func noContentDecodesToEmpty() async throws {
        let transport = StubTransport([.init(status: 204)])

        let result = try await client(transport).send(Endpoint<EmptyResponse>(.delete, "favorites/7"))

        #expect(result == EmptyResponse())
    }

    @Test func serverErrorsGetAGenericMessage() {
        #expect(APIError.http(status: 503, code: "unavailable", detail: "db down").message
            == "Pool My Finger is having trouble right now. Try again in a moment.")
        #expect(APIError.http(status: 409, code: "username_taken", detail: "Username taken").message == "Username taken")
    }

    // MARK: JSON

    @Test func decodesSnakeCaseAndPythonTimestamps() throws {
        let json = #"[{"pool_name": "Piscine Test A", "last_verified_at": "2026-11-18T23:32:01.840262Z"}, {"pool_name": "Piscine Test B", "last_verified_at": "2026-11-18T23:32:01+00:00"}, {"pool_name": "Piscine Test C", "last_verified_at": null}]"#

        let items = try JSONCoding.decoder.decode([Item].self, from: Data(json.utf8))

        let expected = Date(timeIntervalSince1970: 1_795_044_721)
        #expect(items.map(\.poolName) == ["Piscine Test A", "Piscine Test B", "Piscine Test C"])
        #expect(abs(items[0].lastVerifiedAt!.timeIntervalSince(expected) - 0.840) < 0.001)
        #expect(items[1].lastVerifiedAt == expected)
        #expect(items[2].lastVerifiedAt == nil)
    }

    @Test func rejectsANonDate() {
        #expect(JSONCoding.parseDate("yesterday") == nil)
    }
}
