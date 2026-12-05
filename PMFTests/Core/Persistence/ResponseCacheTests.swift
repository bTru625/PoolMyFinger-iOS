//
//  ResponseCacheTests.swift
//  PMFTests
//
//  The offline copy of the pool schedules and its ETag (decided 2026-12-05). The backend is a
//  stub transport; nothing reaches the network.
//

import Foundation
import Testing
@testable import PMF

/// A stub backend: answers each request with the next scripted reply and records the requests.
private final class StubBackend: @unchecked Sendable {
    enum Reply {
        case ok(String, etag: String?)
        case notModified
        case status(Int)
        case offline
    }

    private let lock = NSLock()
    private var replies: [Reply]
    private(set) var requests: [URLRequest] = []

    init(_ replies: [Reply]) { self.replies = replies }

    func transport(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let reply: Reply = lock.withLock {
            requests.append(request)
            return replies.removeFirst()
        }
        let url = request.url!
        switch reply {
        case .ok(let body, let etag):
            let headers = etag.map { ["ETag": $0] } ?? [:]
            return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: headers)!)
        case .notModified:
            return (Data(), HTTPURLResponse(url: url, statusCode: 304, httpVersion: nil, headerFields: nil)!)
        case .status(let code):
            return (Data(#"{"code": "test", "detail": "Test"}"#.utf8), HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil)!)
        case .offline:
            throw URLError(.notConnectedToInternet)
        }
    }
}

private struct Item: Decodable, Sendable, Equatable {
    let name: String
}

private extension Endpoint where Response == [Item] {
    static var items: Endpoint { Endpoint(.get, "pools", query: [URLQueryItem(name: "days", value: "7")], requiresAuth: false) }
}

struct ResponseCacheTests {
    private func client(_ backend: StubBackend, cache: ResponseCache) -> APIClient {
        APIClient(baseURL: URL(string: "https://test.invalid/v1")!, tokens: nil, cache: cache,
                  transport: { try await backend.transport($0) })
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "ResponseCacheTests-\(UUID().uuidString)")
    }

    @Test func anUnchangedListAnswers304AndKeepsTheSavedCopy() async throws {
        let backend = StubBackend([.ok(#"[{"name": "Piscine Test"}]"#, etag: "\"v1\""), .notModified])
        let api = client(backend, cache: ResponseCache(directory: nil))

        let first = try await api.sendCached(.items)
        let second = try await api.sendCached(.items)

        #expect(first.value == [Item(name: "Piscine Test")])
        #expect(second.value == first.value)
        #expect(second.savedAt == nil)
        #expect(backend.requests[0].value(forHTTPHeaderField: "If-None-Match") == nil)
        #expect(backend.requests[1].value(forHTTPHeaderField: "If-None-Match") == "\"v1\"")
        #expect(backend.requests[1].cachePolicy == .reloadIgnoringLocalCacheData)
    }

    @Test func offlineServesTheSavedCopyAndSaysWhy() async throws {
        let backend = StubBackend([.ok(#"[{"name": "Piscine Test"}]"#, etag: "\"v1\""), .offline, .status(503)])
        let api = client(backend, cache: ResponseCache(directory: nil))

        _ = try await api.sendCached(.items)
        let offline = try await api.sendCached(.items)
        let down = try await api.sendCached(.items)

        #expect(offline.value == [Item(name: "Piscine Test")])
        #expect(offline.savedAt != nil)
        #expect(offline.reason == .offline)
        #expect(down.savedAt != nil)
    }

    @Test func offlineWithNothingSavedFails() async {
        let api = client(StubBackend([.offline]), cache: ResponseCache(directory: nil))
        await #expect(throws: APIError.offline) { try await api.sendCached(.items) }
    }

    @Test func aRefusalIsNotHiddenBehindTheSavedCopy() async throws {
        let backend = StubBackend([.ok(#"[{"name": "Piscine Test"}]"#, etag: nil), .status(422)])
        let api = client(backend, cache: ResponseCache(directory: nil))
        _ = try await api.sendCached(.items)
        await #expect(throws: APIError.self) { try await api.sendCached(.items) }
    }

    @Test func theCopyIsKeptOnDiskForTheNextLaunch() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        _ = try await client(StubBackend([.ok(#"[{"name": "Piscine Test"}]"#, etag: "\"v2\"")]), cache: ResponseCache(directory: directory))
            .sendCached(.items)

        let relaunched = ResponseCache(directory: directory)
        let saved = await relaunched.entry(for: "pools?days=7")
        #expect(saved?.etag == "\"v2\"")
        let offline = try await client(StubBackend([.offline]), cache: relaunched).sendCached(.items)
        #expect(offline.value == [Item(name: "Piscine Test")])
    }

    @Test func withoutACacheEveryRequestIsFresh() async throws {
        let backend = StubBackend([.ok(#"[{"name": "Piscine Test"}]"#, etag: "\"v1\""), .ok("[]", etag: "\"v2\"")])
        let api = APIClient(baseURL: URL(string: "https://test.invalid/v1")!, tokens: nil,
                            transport: { try await backend.transport($0) })
        _ = try await api.sendCached(.items)
        let second = try await api.sendCached(.items)
        #expect(second.value.isEmpty)
        #expect(backend.requests[1].value(forHTTPHeaderField: "If-None-Match") == nil)
    }

    @Test func theKeyIsThePathAndQuery() {
        #expect(APIClient.cacheKey(for: Endpoint<[PoolDTO]>.pools()) == "pools?days=7")
    }
}
