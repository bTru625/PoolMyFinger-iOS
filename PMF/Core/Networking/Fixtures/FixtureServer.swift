//
//  FixtureServer.swift
//  PMF
//
//  Stands in for the FastAPI backend until its routes exist. It answers the same requests
//  `APIClient` would send (same paths, same JSON) from the files in `PMF/Resources/Fixtures`,
//  so repositories are written once against the real API and only the client changes when
//  the backend is ready (see `APIClient.appData`).
//
//  TEST DATA: every pool, swim and user in the fixtures is fictional ("Piscine Test ...",
//  "test_" usernames). `docs/api-fixtures.md` lists each route, which ones follow the
//  backend's contract and which ones the frontend is proposing.
//
//  Writes (log a swim, set a goal, buddy requests) change an in-memory copy, so they last
//  until the app is relaunched.
//

import Foundation

actor FixtureServer {
    /// The day the fixture files were written for. When a file is loaded, every date in it
    /// moves by (today − this day) and every weekday name moves with it, so "verified
    /// yesterday" stays yesterday and a slot's cancelled date stays on the slot's weekday.
    nonisolated static let referenceDay = "2026-11-22"

    /// The app's server: one in-memory copy, so a swim logged in My Swims shows on Home.
    nonisolated static let shared = FixtureServer()

    private let files: [String: String]
    private let shift: FixtureShift
    private let dailyRequestLimit: Int
    private let latency: Duration
    /// Loaded (and date-shifted) files by resource name, changed by writes.
    private var store: [String: Any] = [:]
    private var requestsSentToday = 0
    /// Ids for workout steps and buddy rows the server creates, above any in the fixtures.
    private var nextID = 1_000_000

    /// - Parameters:
    ///   - scenario: which files to serve (previews use the variants).
    ///   - now: "today" for the date shift.
    ///   - dailyRequestLimit: Swim Buddy requests allowed per day (the backend's limit is TBD).
    ///   - latency: a pause before each answer, like a network round trip.
    init(
        scenario: FixtureScenario = .regular,
        now: Date = .now,
        dailyRequestLimit: Int = 10,
        latency: Duration = .milliseconds(150)
    ) {
        files = scenario.files
        shift = FixtureShift(referenceDay: Self.referenceDay, now: now)
        self.dailyRequestLimit = dailyRequestLimit
        self.latency = latency
    }

    /// Answers one request as the backend would: JSON body, status code, FastAPI-style
    /// `{"detail": ...}` errors.
    func respond(to request: URLRequest) async throws -> (Data, URLResponse) {
        if latency > .zero {
            try await Task.sleep(for: latency)
        }
        guard let url = request.url else { throw URLError(.badURL) }
        let path = url.path.split(separator: "/").map(String.init)
        let reply: FixtureReply
        do {
            reply = try route(method: request.httpMethod ?? "GET", path: path, body: request.httpBody)
        } catch {
            reply = .error(500, "Fixture error: \(error)")
        }
        guard let response = HTTPURLResponse(
            url: url, statusCode: reply.status, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        ) else { throw URLError(.badServerResponse) }
        return (reply.body, response)
    }

    // MARK: Routes

    private func route(method: String, path: [String], body: Data?) throws -> FixtureReply {
        // Catalog (public): the backend's draft contract, GET /pools and GET /pools/{id}.
        if method == "GET", Self.match("pools", path) != nil {
            return try .json(resource("pools"))
        }
        if method == "GET", let params = Self.match("pools/:id", path) {
            guard let id = Int(params[0]) else { return .error(422, "pool_id must be an integer") }
            guard let pool = try list("pools").first(where: { ($0["id"] as? Int) == id }) else {
                return .error(404, "Pool not found")
            }
            return try .json(pool)
        }

        // User data (proposed by the frontend).
        if method == "GET", Self.match("me/profile", path) != nil {
            return try .json(resource("profile"))
        }
        if method == "GET", Self.match("me/swims", path) != nil {
            return try .json(resource("swims"))
        }
        if method == "PUT", let params = Self.match("me/swims/:id", path) {
            guard var swim = Self.object(from: body) else { return .error(422, "Expected a JSON object") }
            swim["id"] = params[0].lowercased()
            // Like the backend: new workout steps get an id, and a pool name comes from the catalog.
            swim["items"] = assigningIDs(swim["items"] as? [[String: Any]] ?? [])
            if let poolID = swim["pool_id"] as? Int {
                swim["pool_name"] = try list("pools").first { ($0["id"] as? Int) == poolID }?["name"]
            }
            var swims = try list("swims")
            if let index = swims.firstIndex(where: { Self.sameID($0["id"], params[0]) }) {
                swims[index] = swim
            } else {
                swims.append(swim)
            }
            store["swims"] = swims
            return try .json(swim)
        }
        if method == "DELETE", let params = Self.match("me/swims/:id", path) {
            var swims = try list("swims")
            guard let index = swims.firstIndex(where: { Self.sameID($0["id"], params[0]) }) else {
                return .error(404, "Swim not found")
            }
            swims.remove(at: index)
            store["swims"] = swims
            return .noContent
        }
        if method == "GET", Self.match("me/planned-swims", path) != nil {
            return try .json(resource("planned_swims"))
        }
        if method == "GET", Self.match("me/goal", path) != nil {
            return try .json(resource("goal"))
        }
        if method == "PUT", Self.match("me/goal", path) != nil {
            guard let body = Self.object(from: body) else { return .error(422, "Expected a JSON object") }
            // Replaces this week's row; it carries over to later weeks.
            var goal = body
            goal["week_start"] = Self.thisWeekStart()
            goal["value_achieved"] = NSNull()
            let stored: [String: Any] = ["goal": goal]
            store["goal"] = stored
            return try .json(stored)
        }
        if method == "GET", Self.match("me/cflo", path) != nil {
            return try .json(resource("cflo"))
        }
        if let reply = try buddyRoute(method: method, path: path, body: body) {
            return reply
        }
        return .error(404, "Not Found")
    }

    /// Swim Buddy routes, with the rules the app expects the backend to apply.
    private func buddyRoute(method: String, path: [String], body: Data?) throws -> FixtureReply? {
        if method == "GET", Self.match("me/buddies", path) != nil {
            // Requests the signed-in user declined are kept (to limit asking again) but not shown.
            return try .json(list("buddies").filter { ($0["status"] as? String) != "declined" })
        }
        if method == "POST", Self.match("me/buddies", path) != nil {
            let raw = Self.object(from: body)?["username"] as? String ?? ""
            let username = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let me = (try resource("profile") as? [String: Any])?["username"] as? String
            if username == me?.lowercased() { return .error(400, "cannot_add_yourself") }
            let users = try resource("fixture_users") as? [String: Any] ?? [:]
            guard let entry = users[username] else { return .error(404, "user_not_found") }

            var buddies = try list("buddies")
            if let index = buddies.firstIndex(where: { ($0["username"] as? String) == username }) {
                switch buddies[index]["status"] as? String {
                case "accepted": return .error(409, "already_buddies")
                case "pending_outgoing": return .error(409, "request_already_sent")
                case "pending_incoming": return .error(409, "request_pending_from_them")
                // Blocked or declined by the signed-in user: asking them now starts over (the
                // backend reuses the row and swaps requester and addressee).
                default: buddies.remove(at: index)
                }
            }
            guard requestsSentToday < dailyRequestLimit else { return .error(429, "daily_limit_reached") }

            requestsSentToday += 1
            nextID += 1
            let request: [String: Any] = [
                "id": nextID,
                "username": username,
                "display_name": (entry as? String).map { $0 as Any } ?? NSNull(),
                "status": "pending_outgoing",
                "since": shift.timestamp(Date()),
            ]
            buddies.append(request)
            store["buddies"] = buddies
            return try .json(request, status: 201)
        }
        if method == "POST", let params = Self.match("me/buddies/:id/:action", path) {
            var buddies = try list("buddies")
            guard let index = buddies.firstIndex(where: {
                Self.sameID($0["id"], params[0]) && ($0["status"] as? String) == "pending_incoming"
            }) else { return .error(404, "request_no_longer_available") }
            switch params[1] {
            case "accept":
                buddies[index]["status"] = "accepted"
                buddies[index]["since"] = shift.timestamp(Date())
                store["buddies"] = buddies
                return try .json(buddies[index])
            case "decline":
                buddies[index]["status"] = "declined"
                store["buddies"] = buddies
                return .noContent
            case "block":
                buddies[index]["status"] = "blocked"
                store["buddies"] = buddies
                return .noContent
            default:
                return .error(404, "Not Found")
            }
        }
        if method == "DELETE", let params = Self.match("me/buddies/:id", path) {
            var buddies = try list("buddies")
            guard let index = buddies.firstIndex(where: {
                Self.sameID($0["id"], params[0])
                    && ["accepted", "pending_outgoing"].contains($0["status"] as? String ?? "")
            }) else { return .error(404, "request_no_longer_available") }
            buddies.remove(at: index)
            store["buddies"] = buddies
            return .noContent
        }
        return nil
    }

    // MARK: Store

    /// A fixture file by resource name ("pools", "swims" ...), loaded once and date-shifted.
    private func resource(_ name: String) throws -> Any {
        if let cached = store[name] { return cached }
        let loaded = try FixtureFiles.json(named: files[name] ?? name, shift: shift)
        store[name] = loaded
        return loaded
    }

    private func list(_ name: String) throws -> [[String: Any]] {
        try resource(name) as? [[String: Any]] ?? []
    }

    // MARK: Helpers

    /// Gives every workout step without an id a new one, sets included.
    private func assigningIDs(_ items: [[String: Any]]) -> [[String: Any]] {
        items.map { item in
            var copy = item
            if !(copy["id"] is Int) {
                nextID += 1
                copy["id"] = nextID
            }
            if let children = copy["items"] as? [[String: Any]] {
                copy["items"] = assigningIDs(children)
            }
            return copy
        }
    }

    /// The first day of this week in the app's calendar, "2026-11-22".
    nonisolated private static func thisWeekStart() -> String {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        return WireFormat.dayString(start, calendar: calendar)
    }

    /// Matches "me/swims/:id" against the request path; returns the ":" parts in order.
    nonisolated private static func match(_ pattern: String, _ path: [String]) -> [String]? {
        let parts = pattern.split(separator: "/").map(String.init)
        guard parts.count == path.count else { return nil }
        var params: [String] = []
        for (part, value) in zip(parts, path) {
            if part.hasPrefix(":") {
                params.append(value)
            } else if part != value {
                return nil
            }
        }
        return params
    }

    nonisolated private static func object(from body: Data?) -> [String: Any]? {
        guard let body else { return nil }
        return (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
    }

    /// Integer ids, or UUIDs compared without case (Swift writes them upper case, the
    /// fixtures lower case).
    nonisolated private static func sameID(_ value: Any?, _ id: String) -> Bool {
        if let number = value as? Int { return String(number) == id }
        return (value as? String)?.lowercased() == id.lowercased()
    }
}

/// Which fixture files a server serves. Previews use the variants; the app uses `.regular`.
nonisolated enum FixtureScenario: Sendable {
    /// About 14 months of swims, planned swims, C.Flo history, a 5-swims goal, four buddies.
    case regular
    /// Like `regular`, with an 11 km weekly goal.
    case distanceGoal
    /// Like `regular`, with a 6-hour weekly goal.
    case durationGoal
    /// A 3-swims goal, two swims, no C.Flo history yet.
    case newUser
    /// No goal, no swims, nothing planned.
    case noGoal
    /// Nothing logged, planned or connected: no goal, swims, planned swims, C.Flo or buddies.
    case empty

    /// Resource name → the file this scenario serves in its place.
    var files: [String: String] {
        switch self {
        case .regular:
            [:]
        case .distanceGoal:
            ["goal": "goal_distance"]
        case .durationGoal:
            ["goal": "goal_duration"]
        case .newUser:
            ["goal": "goal_new_user", "cflo": "empty_list", "swims": "swims_new_user"]
        case .noGoal:
            ["goal": "goal_none", "cflo": "empty_list", "swims": "empty_list", "planned_swims": "empty_list"]
        case .empty:
            ["goal": "goal_none", "cflo": "empty_list", "swims": "empty_list", "planned_swims": "empty_list",
             "buddies": "empty_list"]
        }
    }
}

/// One answer from the fixture server.
nonisolated struct FixtureReply {
    let status: Int
    let body: Data

    static func json(_ object: Any, status: Int = 200) throws -> FixtureReply {
        FixtureReply(status: status, body: try JSONSerialization.data(withJSONObject: object, options: [.fragmentsAllowed]))
    }

    /// FastAPI's error shape: {"detail": "..."}.
    static func error(_ status: Int, _ detail: String) -> FixtureReply {
        let body = (try? JSONSerialization.data(withJSONObject: ["detail": detail])) ?? Data()
        return FixtureReply(status: status, body: body)
    }

    static let noContent = FixtureReply(status: 204, body: Data())
}
