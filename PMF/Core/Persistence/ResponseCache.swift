//
//  ResponseCache.swift
//  PMF
//
//  Saved backend answers for offline use, with their ETag (backend docs/contract/api-contract.md,
//  section 1, "Catalog caching"). Only the pool schedules use it (GET /pools?days=7, decided
//  2026-12-05): the app shows the saved copy, asks again with If-None-Match (304 when nothing
//  changed), and keeps showing the saved copy when the phone is offline.
//
//  Saved in Application Support (iOS doesn't purge it under storage pressure, unlike Caches).
//  The catalog is public, so the copy is kept after signing out.
//

import Foundation

actor ResponseCache {
    /// One saved answer: the raw JSON body, its ETag, and when the backend last confirmed it.
    nonisolated struct Entry: Codable, Equatable, Sendable {
        var etag: String?
        var savedAt: Date
        var body: Data
    }

    /// What asking the backend gave.
    nonisolated enum Fetched: Sendable {
        case modified(Data, etag: String?)
        case notModified
    }

    /// A body to decode, and when it was saved if it's the saved copy rather than a fresh answer.
    nonisolated struct Served: Sendable {
        var body: Data
        /// nil for a fresh or confirmed answer; the saved copy's date when it was served instead.
        var savedAt: Date?
        /// Why the saved copy was served (offline, the backend didn't answer ...).
        var reason: APIError?
    }

    /// The app's cache, in Application Support/ResponseCache.
    nonisolated static let shared = ResponseCache(directory: defaultDirectory)

    nonisolated private static var defaultDirectory: URL? {
        try? FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appending(path: "ResponseCache", directoryHint: .isDirectory)
    }

    /// nil keeps the copies in memory only (tests).
    private let directory: URL?
    private var memory: [String: Entry] = [:]
    /// One request per key at a time: Swim Times, Plan a swim and Log a swim can ask together.
    private var inFlight: [String: Task<Served, Error>] = [:]

    init(directory: URL?) {
        self.directory = directory
    }

    /// The fresh answer, or the saved copy when the backend can't be reached. `fetch` gets the
    /// saved ETag (nil when there is no copy) to send as If-None-Match.
    func serve(_ key: String, fetch: @escaping @Sendable (String?) async throws -> Fetched) async throws -> Served {
        if let running = inFlight[key] {
            return try await running.value
        }
        let task = Task { try await self.refresh(key, fetch: fetch) }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        return try await task.value
    }

    func entry(for key: String) -> Entry? {
        if let saved = memory[key] { return saved }
        guard let url = fileURL(for: key),
              let data = try? Data(contentsOf: url),
              let saved = try? JSONDecoder().decode(Entry.self, from: data)
        else { return nil }
        memory[key] = saved
        return saved
    }

    /// Forgets a saved copy (e.g. one that no longer decodes after an app update).
    func remove(_ key: String) {
        memory[key] = nil
        if let url = fileURL(for: key) { try? FileManager.default.removeItem(at: url) }
    }

    // MARK: Private

    private func refresh(_ key: String, fetch: @Sendable (String?) async throws -> Fetched) async throws -> Served {
        let saved = entry(for: key)
        do {
            switch try await fetch(saved?.etag) {
            case .modified(let body, let etag):
                save(Entry(etag: etag, savedAt: .now, body: body), for: key)
                return Served(body: body)
            case .notModified:
                guard var saved else { throw APIError.decoding("304 without a saved copy") }
                saved.savedAt = .now
                save(saved, for: key)
                return Served(body: saved.body)
            }
        } catch let error as APIError where Self.servesSavedCopy(for: error) {
            guard let saved else { throw error }
            return Served(body: saved.body, savedAt: saved.savedAt, reason: error)
        }
    }

    /// Offline, a network failure or a backend error (5xx): the saved copy is better than nothing.
    /// A refusal (4xx) or a decoding problem is not hidden.
    nonisolated static func servesSavedCopy(for error: APIError) -> Bool {
        switch error {
        case .offline, .transport: true
        case .http(let status, _, _): status >= 500
        case .notSignedIn, .unauthorized, .decoding: false
        }
    }

    private func save(_ entry: Entry, for key: String) {
        memory[key] = entry
        guard let url = fileURL(for: key), let directory else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(entry) {
            try? data.write(to: url, options: .atomic)
        }
    }

    /// "pools?days=7" → "pools_days_7.json".
    private func fileURL(for key: String) -> URL? {
        let name = String(key.map { $0.isLetter || $0.isNumber ? $0 : "_" })
        return directory?.appending(path: name + ".json")
    }
}
