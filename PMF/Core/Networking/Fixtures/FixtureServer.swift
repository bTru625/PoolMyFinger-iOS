//
//  FixtureServer.swift
//  PMF
//
//  Stands in for the FastAPI backend in SwiftUI previews and the unit tests (the app itself
//  talks to the real backend, see `APIClient.appData`). It answers the same requests
//  `APIClient` sends (same paths, same JSON, the same `{code, detail}` errors) from the files
//  in `PMF/Resources/Fixtures`.
//
//  TEST DATA: every pool, swim and user in the fixtures is fictional ("Piscine Test ...",
//  "test_" usernames). The routes and their
//  shapes are the backend's contract (backend docs/contract/api-contract.md).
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
    /// The app's server when it runs on sample data. Development builds serve the set picked
    /// in Profile > Feature Tester.
    nonisolated static let shared: FixtureServer = {
        #if DEBUG
        FixtureServer(scenario: DebugDefaults.sampleScenario ?? .regular)
        #else
        FixtureServer()
        #endif
    }()

    private let files: [String: String]
    private let shift: FixtureShift
    private let dailyRequestLimit: Int
    private let latency: Duration
    /// Loaded (and date-shifted) files by resource name, changed by writes.
    private var store: [String: Any] = [:]
    private var requestsSentToday = 0
    /// The Swim Buddy rows the server creates get UUIDs like the backend's.
    private func newID() -> String { UUID().uuidString.lowercased() }
    /// The Google Calendar connection (GET /me/calendar/connection); nil when not connected.
    private var calendarConnection: [String: Any]?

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
        if scenario.startsWithCalendar {
            calendarConnection = [
                "google_account_email": "test_swimmer@example.com",
                "status": "active",
                "connected_at": Self.iso(now),
                "last_synced_at": NSNull(),
            ]
        }
    }

    /// Answers one request as the backend would: JSON body, status code, and the error
    /// envelope `{"code", "detail", "data", "fields"}`.
    func respond(to request: URLRequest) async throws -> (Data, URLResponse) {
        if latency > .zero {
            try await Task.sleep(for: latency)
        }
        guard let url = request.url else { throw URLError(.badURL) }
        var path = url.path.split(separator: "/").map(String.init)
        if path.first == "v1" { path.removeFirst() }
        var query: [String: String] = [:]
        for item in URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [] {
            query[item.name] = item.value
        }
        let reply: FixtureReply
        do {
            reply = try route(method: request.httpMethod ?? "GET", path: path, query: query, body: request.httpBody)
        } catch {
            reply = .error(500, "server_error")
        }
        guard let response = HTTPURLResponse(
            url: url, statusCode: reply.status, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        ) else { throw URLError(.badServerResponse) }
        return (reply.body, response)
    }

    // MARK: Routes

    private func route(method: String, path: [String], query: [String: String], body: Data?) throws -> FixtureReply {
        if let reply = try planningRoute(method: method, path: path, query: query, body: body) {
            return reply
        }
        // Catalog (public): GET /pools?days=N (the list, N dated days) and GET /pools/{id}
        // (the detail: 7 days, periods, opening hours, notes, upcoming).
        if method == "GET", Self.match("pools", path) != nil {
            let days = min(max(Int(query["days"] ?? "0") ?? 0, 0), 7)
            return try .json(list("pools").map { pool in
                var listed = pool
                for key in ["opening_hours", "periods", "notes", "upcoming"] { listed[key] = nil }
                listed["days"] = Array((pool["days"] as? [Any] ?? []).prefix(days))
                return listed
            })
        }
        if method == "GET", let params = Self.match("pools/:id", path) {
            guard let id = Int(params[0]) else { return .error(422, "validation_error") }
            guard let pool = try list("pools").first(where: { ($0["id"] as? Int) == id }) else {
                return .error(404, "not_found")
            }
            return try .json(pool)
        }

        // User data.
        if method == "GET", Self.match("me/profile", path) != nil {
            return try .json(resource("profile"))
        }
        if method == "PUT", Self.match("me/profile", path) != nil {
            return try saveProfile(body: body)
        }
        if method == "PATCH", Self.match("me/profile", path) != nil {
            // Applies only the keys sent (username, display name, time zone, the two
            // leaderboard opt-ins), like the backend.
            guard let changes = Self.object(from: body) else { return .error(422, "validation_error") }
            var profile = try resource("profile") as? [String: Any] ?? [:]
            for key in ["username", "display_name", "timezone", "on_leaderboards", "on_public_leaderboard"] {
                if let value = changes[key] { profile[key] = value }
            }
            store["profile"] = profile
            return try .json(profile)
        }
        if method == "GET", let params = Self.match("me/leaderboards/:board", path) {
            return try leaderboard(params[0])
        }
        if method == "PUT", let params = Self.match("me/health-workouts/:id", path) {
            return try importHealthWorkout(healthkitID: params[0], body: body)
        }
        if method == "GET", Self.match("me/swims", path) != nil {
            let swims = try list("swims").sorted { ($0["started_at"] as? String ?? "") > ($1["started_at"] as? String ?? "") }
            return try .json(Self.page(swims))
        }
        if method == "PUT", let params = Self.match("me/swims/:id", path) {
            guard let body, var swim = Self.object(from: body) else { return .error(422, "validation_error") }
            // Like the backend: read-only fields are ignored and filled in, and the totals
            // are worked out from the workout.
            let workout = swim["workout"] as? [String: Any] ?? ["version": 1, "items": [] as [Any]]
            let totals = Self.totals(of: workout)
            var swims = try list("swims")
            let index = swims.firstIndex(where: { Self.sameID($0["id"], params[0]) })
            swim["id"] = params[0].lowercased()
            swim["workout"] = workout
            swim["pool_name"] = NSNull()
            if let poolID = swim["pool_id"] as? Int {
                swim["pool_name"] = try list("pools").first { ($0["id"] as? Int) == poolID }?["name"] ?? NSNull()
            }
            for key in ["pool_id", "other_pool_name", "notes", "scheduled_swim_id"] where swim[key] == nil {
                swim[key] = NSNull()
            }
            swim["pool_length_meters"] = swim["pool_length_meters"] ?? 25
            let isHealthKit = index.flatMap { swims[$0]["is_health_kit"] as? Bool } ?? false
            swim["is_health_kit"] = isHealthKit
            // An Apple Health swim keeps Health's start, distance and time.
            if isHealthKit, let index {
                swim["started_at"] = swims[index]["started_at"]
                swim["healthkit_uuid"] = swims[index]["healthkit_uuid"]
                swim["total_meters"] = swims[index]["total_meters"]
                swim["total_seconds"] = swims[index]["total_seconds"]
            } else {
                swim["total_meters"] = totals.meters
                swim["total_seconds"] = totals.seconds
            }
            swim["updated_at"] = Self.iso(.now)
            if let index {
                swims[index] = swim
            } else {
                swims.append(swim)
            }
            store["swims"] = swims
            return try .json(swim, status: index == nil ? 201 : 200)
        }
        if method == "POST", Self.match("me/swims/totals", path) != nil {
            let totals = Self.totals(of: Self.object(from: body) ?? [:])
            return try .json(["total_meters": totals.meters, "total_seconds": totals.seconds])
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
            let swims = try list("planned_swims").sorted { ($0["starts_at"] as? String ?? "") < ($1["starts_at"] as? String ?? "") }
            return try .json(Self.page(swims))
        }
        if method == "GET", Self.match("me/goal", path) != nil {
            var current = try resource("goal") as? [String: Any] ?? [:]
            current["week_start"] = Self.thisWeekStart()
            current["value_achieved"] = try valueAchieved(goal: current["goal"] as? [String: Any])
            return try .json(current)
        }
        if method == "PUT", Self.match("me/goal", path) != nil {
            guard let body = Self.object(from: body), let type = body["type"] as? String else {
                return .error(422, "validation_error")
            }
            // Goals are a history: a change applies from next Monday, a first goal at once.
            var current = try resource("goal") as? [String: Any] ?? [:]
            let hasGoal = current["goal"] is [String: Any]
            let row: [String: Any] = [
                "id": body["id"] ?? newID(),
                "type": type,
                "goal_value": body["goal_value"] ?? NSNull(),
                "effective_at": Self.thisWeekStart(),
                "created_at": Self.iso(.now),
            ]
            let stored: Any = type == "no_goal" ? NSNull() : row
            if hasGoal { current["next_goal"] = stored } else { current["goal"] = stored }
            store["goal"] = current
            return try .json(row, status: 201)
        }
        if method == "GET", Self.match("me/goals", path) != nil {
            return try .json([] as [Any])
        }
        if method == "GET", Self.match("me/planned-swims/invites", path) != nil {
            return try .json([] as [Any])
        }
        if method == "GET", Self.match("me/notifications", path) != nil {
            // One open buddy_request notice per incoming request, like the backend writes
            // (2026-12-05); answering the request makes it go.
            let requests = try list("buddies")
                .filter { ($0["status"] as? String) == "pending_incoming" }
                .map { buddy -> [String: Any] in
                    let username = buddy["username"] as? String ?? ""
                    let name = (buddy["display_name"] as? String) ?? username
                    return [
                        "id": buddy["id"] ?? newID(),
                        "kind": "buddy_request",
                        "swim_id": NSNull(),
                        "on_date": NSNull(),
                        "message": "\(name) wants to be your Swim Buddy.",
                        "city_text": NSNull(),
                        "checked_at": NSNull(),
                        "data": ["buddy_id": buddy["id"] ?? NSNull(), "username": username,
                                 "display_name": buddy["display_name"] ?? NSNull()],
                        "created_at": buddy["since"] ?? Self.iso(.now),
                        "read_at": NSNull(),
                        "resolved_at": NSNull(),
                    ]
                }
                .sorted { ($0["created_at"] as? String ?? "") > ($1["created_at"] as? String ?? "") }
            return try .json(Self.page(requests))
        }
        if method == "POST", Self.match("me/notifications/read", path) != nil {
            return .noContent
        }
        if method == "GET", Self.match("me/cflo", path) != nil {
            return try .json(resource("cflo"))
        }
        if method == "DELETE", Self.match("me", path) != nil {
            return .noContent
        }
        if let reply = try buddyRoute(method: method, path: path, body: body) {
            return reply
        }
        return .error(404, "Not Found")
    }

    /// GET /me/leaderboards/{board}: a fictional board, refused (409 `not_on_board`) until the
    /// profile turned that board on, like the backend. Buddies: you in a mixed week (no badge)
    /// between two fully Apple Health buddies. Public: a top 20 with you pinned below it.
    private func leaderboard(_ board: String) throws -> FixtureReply {
        let profile = try resource("profile") as? [String: Any] ?? [:]
        let username = profile["username"] as? String ?? "test_swimmer"
        func row(_ rank: Int, _ name: String, _ meters: Int, _ health: Int, me: Bool = false) -> [String: Any] {
            ["rank": rank, "name": name, "distance_meters": meters, "health_kit_meters": health, "is_me": me]
        }
        let weeks = Calendar.backendWeeks
        let weekStart = WireFormat.dayString(weeks.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now, calendar: weeks)
        switch board {
        case "buddies":
            guard profile["on_leaderboards"] as? Bool == true else { return .error(409, "not_on_board") }
            let name = (profile["display_name"] as? String) ?? username
            return try .json([
                "board": "buddies", "week_start": weekStart, "me": NSNull(),
                "entries": [row(1, "Test Ana", 8_200, 8_200), row(2, name, 6_500, 1_500, me: true), row(3, "Test Ben", 2_100, 2_100)],
            ])
        case "public":
            guard profile["on_public_leaderboard"] as? Bool == true else { return .error(409, "not_on_board") }
            let top = (1...20).map { row($0, String(format: "test_swimmer_%02d", $0), 30_000 - $0 * 1_000, 30_000 - $0 * 1_000) }
            return try .json(["board": "public", "week_start": weekStart, "entries": top, "me": row(24, username, 6_000, 6_000, me: true)])
        default:
            return .error(422, "validation_error")
        }
    }

    /// PUT /me/health-workouts/{healthkit_uuid}: creates the locked Apple Health swim once per
    /// workout; the same workout again answers 200 with its swim, like the backend.
    private func importHealthWorkout(healthkitID: String, body: Data?) throws -> FixtureReply {
        guard let body = Self.object(from: body),
              let swimID = (body["swim_id"] as? String)?.lowercased(),
              let startedText = body["started_at"] as? String, let endedText = body["ended_at"] as? String,
              let started = Self.date(startedText), let ended = Self.date(endedText), ended > started,
              let meters = body["distance_meters"] as? Int, meters >= 0
        else { return .error(422, "validation_error") }
        var swims = try list("swims")
        if let existing = swims.first(where: { Self.sameID($0["healthkit_uuid"], healthkitID) }) {
            return try .json(Self.healthWorkout(existing, healthkitID: healthkitID))
        }
        if swims.contains(where: { Self.sameID($0["id"], swimID) }) { return .error(409, "id_conflict") }
        let swim: [String: Any] = [
            "id": swimID,
            "started_at": startedText,
            "pool_id": NSNull(), "pool_name": NSNull(), "other_pool_name": NSNull(),
            "pool_length_meters": 25,
            "notes": NSNull(),
            "is_health_kit": true,
            "healthkit_uuid": healthkitID.lowercased(),
            "scheduled_swim_id": NSNull(),
            "workout": ["version": 1, "items": [] as [Any]],
            "total_meters": meters,
            "total_seconds": Int(ended.timeIntervalSince(started)),
            "updated_at": Self.iso(.now),
        ]
        swims.append(swim)
        store["swims"] = swims
        return try .json(Self.healthWorkout(swim, healthkitID: healthkitID), status: 201)
    }

    nonisolated private static func healthWorkout(_ swim: [String: Any], healthkitID: String) -> [String: Any] {
        let started = (swim["started_at"] as? String).flatMap(date) ?? .now
        let seconds = swim["total_seconds"] as? Int ?? 0
        return [
            "healthkit_uuid": healthkitID.lowercased(),
            "swim_id": swim["id"] ?? NSNull(),
            "started_at": swim["started_at"] ?? NSNull(),
            "ended_at": iso(started.addingTimeInterval(TimeInterval(seconds))),
            "distance_meters": swim["total_meters"] ?? 0,
        ]
    }

    /// PUT /me/profile (onboarding's first step): saves the username and name, refusing a
    /// username another swimmer has (ignoring case) like the backend's unique index will.
    private func saveProfile(body: Data?) throws -> FixtureReply {
        guard let body = Self.object(from: body) else { return .error(422, "validation_error") }
        let username = (body["username"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !username.isEmpty else { return .error(422, "validation_error") }

        var profile = try resource("profile") as? [String: Any] ?? [:]
        let current = (profile["username"] as? String)?.lowercased()
        let others = try resource("fixture_users") as? [String: Any] ?? [:]
        if username.lowercased() != current, others[username.lowercased()] != nil {
            return .error(409, "username_taken")
        }

        profile["username"] = username
        profile["display_name"] = (body["display_name"] as? String).map { $0 as Any } ?? NSNull()
        if let timezone = body["timezone"] as? String { profile["timezone"] = timezone }
        store["profile"] = profile
        return try .json(profile)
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
            if username == me?.lowercased() { return .error(422, "cannot_add_yourself") }
            let users = try resource("fixture_users") as? [String: Any] ?? [:]
            guard let entry = users[username] else { return .error(404, "user_not_found") }

            var buddies = try list("buddies")
            if let index = buddies.firstIndex(where: { ($0["username"] as? String) == username }) {
                switch buddies[index]["status"] as? String {
                case "accepted": return .error(409, "already_buddies")
                case "pending_outgoing": return .error(409, "request_already_sent")
                case "pending_incoming":
                    // A request in the other direction accepts theirs (contract, 2026-11-27).
                    buddies[index]["status"] = "accepted"
                    buddies[index]["since"] = shift.timestamp(Date())
                    store["buddies"] = buddies
                    return try .json(buddies[index])
                // Blocked or declined by the signed-in user: asking them now starts over (the
                // backend reuses the row and swaps requester and addressee).
                default: buddies.remove(at: index)
                }
            }
            guard requestsSentToday < dailyRequestLimit else { return .error(429, "daily_limit_reached") }

            requestsSentToday += 1
            let request: [String: Any] = [
                "id": newID(),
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
        if method == "DELETE", let params = Self.match("me/buddies/:id/block", path) {
            // Unblocks: the row is gone and either person can ask again.
            store["buddies"] = try list("buddies").filter { !Self.sameID($0["id"], params[0]) }
            return .noContent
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

    // MARK: Plan a swim and Google Calendar

    /// Plannable dates, planned swims and series (create, change, cancel), and the calendar
    /// routes, as in the backend's contract. Planned swims keep integer ids here until the
    /// user-data ids move to UUIDs.
    private func planningRoute(
        method: String, path: [String], query: [String: String], body: Data?
    ) throws -> FixtureReply? {
        let calendar = WireFormat.montreal

        if method == "GET", let params = Self.match("pools/:id/slots/:slot/dates", path) {
            guard let poolID = Int(params[0]), let slotID = Int(params[1]),
                  let from = query["from"].flatMap({ WireFormat.day($0, calendar: calendar) }),
                  let to = query["to"].flatMap({ WireFormat.day($0, calendar: calendar) })
            else { return .error(422, "validation_error") }
            guard let dates = try plannableDates(poolID: poolID, slotID: slotID, from: from, to: to) else {
                return .error(404, "not_found")
            }
            return try .json(dates.map { WireFormat.dayString($0, calendar: calendar) })
        }

        if method == "PUT", let params = Self.match("me/planned-swims/:id", path) {
            guard let body = Self.object(from: body),
                  let slotIDs = body["slot_ids"] as? [Int], !slotIDs.isEmpty,
                  let startsAt = (body["starts_at"] as? String).flatMap(Self.date),
                  let endsAt = (body["ends_at"] as? String).flatMap(Self.date), endsAt > startsAt
            else { return .error(422, "validation_error") }
            var swims = try list("planned_swims")
            if let existing = swims.first(where: { Self.sameID($0["id"], params[0]) }) {
                return try .json(existing)
            }
            switch try check(slotIDs, startsAt: startsAt, against: swims) {
            case .failure(let failure): return failure.reply
            case .success(let owner):
                let swim = newPlannedSwim(id: params[0].lowercased(), poolID: owner.0, poolName: owner.1,
                                          slotIDs: slotIDs, startsAt: startsAt, endsAt: endsAt, seriesID: nil)
                swims.append(swim)
                store["planned_swims"] = swims
                return try .json(swim, status: 201)
            }
        }

        if method == "PUT", let params = Self.match("me/planned-series/:id", path) {
            guard let body = Self.object(from: body),
                  let slotIDs = body["slot_ids"] as? [Int], !slotIDs.isEmpty,
                  let first = (body["first_date"] as? String).flatMap({ WireFormat.day($0, calendar: calendar) }),
                  let start = (body["start_time"] as? String).flatMap(WireFormat.minutes(fromTime:)),
                  let end = (body["end_time"] as? String).flatMap(WireFormat.minutes(fromTime:)), end > start,
                  let owner = try poolOfSlot(slotIDs[0])
            else { return .error(422, "validation_error") }
            // Rows up to the earlier of the period's end and 12 weeks ahead (contract, series horizon).
            let horizon = calendar.date(byAdding: .day, value: 12 * 7 - 1, to: first) ?? first
            var datesBySlot: [Int: [Date]] = [:]
            for slotID in slotIDs {
                datesBySlot[slotID] = try plannableDates(poolID: owner.0, slotID: slotID, from: first, to: horizon) ?? []
            }
            let days = Set(datesBySlot.values.flatMap { $0 }).sorted()
            guard days.first == first else { return .error(422, "slot_not_on_date") }
            let seriesID = params[0].lowercased()
            var swims = try list("planned_swims")
            var created: [[String: Any]] = []
            for day in days {
                // A date missing one of the sessions keeps the ones that run (a shortened swim).
                let running = slotIDs.filter { datesBySlot[$0]?.contains(day) == true }
                guard !running.isEmpty, !running.contains(where: { isPlanned(slotID: $0, on: day, in: swims) }),
                      let startsAt = calendar.date(byAdding: .minute, value: start, to: day),
                      let endsAt = calendar.date(byAdding: .minute, value: end, to: day),
                      startsAt > .now
                else { continue }
                let swim = newPlannedSwim(id: UUID().uuidString.lowercased(), poolID: owner.0, poolName: owner.1,
                                          slotIDs: running, startsAt: startsAt, endsAt: endsAt, seriesID: seriesID)
                created.append(swim)
                swims.append(swim)
            }
            store["planned_swims"] = swims
            return try .json(created, status: 201)
        }

        if method == "PATCH", let params = Self.match("me/planned-swims/:id", path) {
            guard let body = Self.object(from: body) else { return .error(422, "validation_error") }
            var swims = try list("planned_swims")
            guard let index = swims.firstIndex(where: { Self.sameID($0["id"], params[0]) }) else {
                return .error(404, "not_found")
            }
            for key in ["starts_at", "ends_at"] {
                if let value = body[key] as? String { swims[index][key] = value }
            }
            store["planned_swims"] = swims
            return try .json(swims[index])
        }

        if method == "DELETE", let params = Self.match("me/planned-swims/:id", path) {
            // Already gone is fine too (contract: DELETE answers 204 either way).
            // `scope=future` also removes the later dates of its weekly repeat.
            let swims = try list("planned_swims")
            let target = swims.first { Self.sameID($0["id"], params[0]) }
            store["planned_swims"] = swims.filter { swim in
                if Self.sameID(swim["id"], params[0]) { return false }
                if query["scope"] == "future", let target, let series = target["series_id"] as? String,
                   (swim["series_id"] as? String) == series,
                   (swim["starts_at"] as? String ?? "") > (target["starts_at"] as? String ?? "") {
                    return false
                }
                return true
            }
            return .noContent
        }

        if method == "POST", Self.match("me/calendar/sync", path) != nil {
            return calendarConnection == nil ? .error(409, "calendar_not_connected") : .noContent
        }
        if method == "POST", let params = Self.match("me/planned-swims/:id/calendar/:action", path),
           ["restore", "dismiss"].contains(params[1]) {
            var swims = try list("planned_swims")
            guard let index = swims.firstIndex(where: { Self.sameID($0["id"], params[0]) }) else {
                return .error(404, "not_found")
            }
            swims[index]["calendar_state"] = params[1] == "restore" ? "synced" : "none"
            store["planned_swims"] = swims
            return try .json(swims[index])
        }

        if Self.match("me/calendar/connection", path) != nil {
            switch method {
            case "GET":
                guard let connection = calendarConnection else { return .error(404, "calendar_not_connected") }
                return try .json(connection)
            case "POST":
                guard let code = Self.object(from: body)?["code"] as? String, !code.isEmpty else {
                    return .error(422, "invalid_auth_code")
                }
                let connection: [String: Any] = [
                    "google_account_email": "test_swimmer@example.com",
                    "status": "active",
                    "connected_at": Self.iso(.now),
                    "last_synced_at": NSNull(),
                ]
                calendarConnection = connection
                return try .json(connection, status: 201)
            case "DELETE":
                calendarConnection = nil
                return .noContent
            default:
                return nil
            }
        }

        if method == "GET", Self.match("me/calendar/busy", path) != nil {
            guard calendarConnection != nil else { return .error(409, "calendar_not_connected") }
            guard let from = query["from"].flatMap(Self.date), let to = query["to"].flatMap(Self.date) else {
                return .error(422, "validation_error")
            }
            // Fictional busy times: 5:30–6:30 pm tomorrow and a week after, so a conflict shows.
            let today = calendar.startOfDay(for: .now)
            let busy: [[String: Any]] = [1, 8].compactMap { offset in
                guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                      let start = calendar.date(byAdding: .minute, value: 17 * 60 + 30, to: day),
                      let end = calendar.date(byAdding: .minute, value: 18 * 60 + 30, to: day),
                      start < to, end > from
                else { return nil }
                return ["start": Self.iso(start), "end": Self.iso(end)]
            }
            return try .json(busy)
        }

        return nil
    }

    /// The days from `from` to `to` (both included) the slot runs on: inside its period, not
    /// past, not its cancelled date, pool not closed. nil when the pool or slot is unknown.
    private func plannableDates(poolID: Int, slotID: Int, from: Date, to: Date) throws -> [Date]? {
        let calendar = WireFormat.montreal
        guard let pool = try list("pools").first(where: { ($0["id"] as? Int) == poolID }) else { return nil }
        for period in pool["periods"] as? [[String: Any]] ?? [] {
            for slot in period["slots"] as? [[String: Any]] ?? [] where (slot["id"] as? Int) == slotID {
                if pool["closure"] is [String: Any] { return [] }
                guard let weekday = (slot["weekday"] as? String).flatMap(WireFormat.dayOfWeek),
                      let periodStart = (period["valid_from"] as? String).flatMap({ WireFormat.day($0, calendar: calendar) })
                else { return [] }
                let periodEnd = (period["valid_until"] as? String).flatMap { WireFormat.day($0, calendar: calendar) }
                let cancelled = (slot["cancelled_on"] as? String).flatMap { WireFormat.day($0, calendar: calendar) }
                var day = max(calendar.startOfDay(for: from), periodStart, calendar.startOfDay(for: .now))
                let last = min(calendar.startOfDay(for: to), periodEnd ?? to)
                var dates: [Date] = []
                while day <= last {
                    if calendar.component(.weekday, from: day) == weekday, day != cancelled {
                        dates.append(day)
                    }
                    guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                    day = next
                }
                return dates
            }
        }
        return nil
    }

    private func poolOfSlot(_ slotID: Int) throws -> (Int, String)? {
        for pool in try list("pools") {
            let slots = (pool["periods"] as? [[String: Any]] ?? []).flatMap { $0["slots"] as? [[String: Any]] ?? [] }
            if slots.contains(where: { ($0["id"] as? Int) == slotID }),
               let id = pool["id"] as? Int, let name = pool["name"] as? String {
                return (id, name)
            }
        }
        return nil
    }

    /// One swim per user per session (contract: unique profile, slot and date).
    private func isPlanned(slotID: Int, on day: Date, in swims: [[String: Any]]) -> Bool {
        let calendar = WireFormat.montreal
        return swims.contains { swim in
            Self.slotIDs(of: swim).contains(slotID)
                && (swim["starts_at"] as? String).flatMap(Self.date).map { calendar.isDate($0, inSameDayAs: day) } == true
        }
    }

    /// The slot ids of a stored planned swim's parts.
    nonisolated private static func slotIDs(of swim: [String: Any]) -> [Int] {
        (swim["parts"] as? [[String: Any]] ?? []).compactMap { $0["slot_id"] as? Int }
    }

    /// Every session is a plannable session of one pool on that date, the sessions join
    /// (each next one 0 to 15 minutes after the previous one ends), none already planned,
    /// and the swim doesn't start in the past. Succeeds with the pool's id and name.
    private func check(
        _ slotIDs: [Int], startsAt: Date, against swims: [[String: Any]]
    ) throws -> Result<(Int, String), FixtureFailure> {
        let calendar = WireFormat.montreal
        let day = calendar.startOfDay(for: startsAt)
        if startsAt < .now { return .failure(FixtureFailure(.error(422, "starts_in_past"))) }
        var owner: (Int, String)?
        var times: [(Int, Int)] = []
        for slotID in slotIDs {
            guard let found = try poolOfSlot(slotID) else { return .failure(FixtureFailure(.error(422, "slot_not_found"))) }
            if let owner, owner.0 != found.0 { return .failure(FixtureFailure(.error(422, "parts_not_joined"))) }
            owner = found
            let dates = try plannableDates(poolID: found.0, slotID: slotID, from: day, to: day) ?? []
            guard dates.contains(day) else { return .failure(FixtureFailure(.error(422, "slot_not_on_date"))) }
            if isPlanned(slotID: slotID, on: day, in: swims) {
                return .failure(FixtureFailure(.error(409, "already_planned")))
            }
            if let slot = try slotRule(slotID),
               let start = (slot["start_time"] as? String).flatMap(WireFormat.minutes(fromTime:)),
               let end = (slot["end_time"] as? String).flatMap(WireFormat.minutes(fromTime:)) {
                times.append((start, end))
            }
        }
        for (earlier, later) in zip(times, times.dropFirst()) where !(0...15).contains(later.0 - earlier.1) {
            return .failure(FixtureFailure(.error(422, "parts_not_joined")))
        }
        guard let owner else { return .failure(FixtureFailure(.error(422, "validation_error"))) }
        return .success(owner)
    }

    /// A slot's weekly rule from the pool periods.
    private func slotRule(_ slotID: Int) throws -> [String: Any]? {
        for pool in try list("pools") {
            for period in pool["periods"] as? [[String: Any]] ?? [] {
                if let slot = (period["slots"] as? [[String: Any]] ?? []).first(where: { ($0["id"] as? Int) == slotID }) {
                    return slot
                }
            }
        }
        return nil
    }

    private func newPlannedSwim(
        id: String, poolID: Int, poolName: String, slotIDs: [Int], startsAt: Date, endsAt: Date, seriesID: String?
    ) -> [String: Any] {
        let status: [String: Any] = ["state": "on", "message": NSNull(), "checked_at": Self.iso(.now)]
        let parts: [[String: Any]] = slotIDs.enumerated().map { index, slotID in
            let audience = (try? slotRule(slotID))?["audience"] as? String ?? "everyone"
            return ["slot_id": slotID, "position": index, "audience": audience, "schedule_status": status]
        }
        return [
            "id": id,
            "parts": parts,
            "pool_id": poolID,
            "pool_name": poolName,
            "starts_at": Self.iso(startsAt),
            "ends_at": Self.iso(endsAt),
            "series_id": seriesID.map { $0 as Any } ?? NSNull(),
            "swimming_with": [] as [Any],
            "schedule_status": status,
            "calendar_state": calendarConnection == nil ? "none" : "synced",
        ]
    }

    nonisolated private static func iso(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }

    /// RFC 3339, with or without fractional seconds.
    nonisolated private static func date(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: text) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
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

    /// A paged list's answer, everything in one page.
    nonisolated private static func page(_ items: [[String: Any]]) -> [String: Any] {
        ["items": items, "next_cursor": NSNull()]
    }

    /// A workout's totals by the contract's rule: every repeat and round played out, rest
    /// counts toward time except a rest that ends the swim.
    nonisolated private static func totals(of workout: [String: Any]) -> (meters: Int, seconds: Int) {
        var steps: [(rest: Bool, meters: Int, seconds: Int)] = []
        func exercise(_ item: [String: Any], restAfter: Bool) {
            for _ in 0..<max(item["repeat_count"] as? Int ?? 1, 1) {
                steps.append((false, item["distance_meters"] as? Int ?? 0, item["duration_seconds"] as? Int ?? 0))
                if restAfter, let rest = item["rest_after_seconds"] as? Int, rest > 0 { steps.append((true, 0, rest)) }
            }
        }
        for item in workout["items"] as? [[String: Any]] ?? [] {
            switch item["type"] as? String {
            case "exercise":
                exercise(item, restAfter: true)
            case "rest":
                steps.append((true, 0, item["seconds"] as? Int ?? 0))
            case "set":
                for _ in 0..<max(item["rounds"] as? Int ?? 1, 1) {
                    for child in item["items"] as? [[String: Any]] ?? [] {
                        if child["type"] as? String == "rest" {
                            steps.append((true, 0, child["seconds"] as? Int ?? 0))
                        } else {
                            exercise(child, restAfter: false)
                        }
                    }
                }
            default:
                break
            }
        }
        while steps.last?.rest == true { steps.removeLast() }
        return (steps.reduce(0) { $0 + $1.meters }, steps.reduce(0) { $0 + $1.seconds })
    }

    /// This week's progress toward `goal`, in its unit, from the logged swims.
    private func valueAchieved(goal: [String: Any]?) throws -> Int {
        guard let goal, let type = goal["type"] as? String else { return 0 }
        let calendar = Calendar.backendWeeks
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now) else { return 0 }
        let thisWeek = try list("swims").filter {
            ($0["started_at"] as? String).flatMap(Self.date).map(week.contains) == true
        }
        switch type {
        case "frequency": return thisWeek.count
        case "distance_meters": return thisWeek.reduce(0) { $0 + ($1["total_meters"] as? Int ?? 0) }
        case "time_mins": return thisWeek.reduce(0) { $0 + ($1["total_seconds"] as? Int ?? 0) } / 60
        default: return 0
        }
    }

    /// The first day of this week in the app's calendar, "2026-11-22".
    nonisolated private static func thisWeekStart() -> String {
        let calendar = Calendar.backendWeeks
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
nonisolated enum FixtureScenario: String, CaseIterable, Sendable {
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

    /// Whether Google Calendar starts connected (the scenarios with a goal and history).
    var startsWithCalendar: Bool {
        switch self {
        case .regular, .distanceGoal, .durationGoal: true
        case .newUser, .noGoal, .empty: false
        }
    }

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

    /// The backend's error envelope. `code` is the contract's code; the fixtures repeat it
    /// as the English `detail`.
    static func error(_ status: Int, _ code: String) -> FixtureReply {
        let envelope: [String: Any] = ["code": code, "detail": code, "data": NSNull(), "fields": NSNull()]
        let body = (try? JSONSerialization.data(withJSONObject: envelope)) ?? Data()
        return FixtureReply(status: status, body: body)
    }

    static let noContent = FixtureReply(status: 204, body: Data())
}

/// A refusal from a fixture check, as an `Error` so it can sit in a `Result`.
nonisolated struct FixtureFailure: Error {
    let reply: FixtureReply
    init(_ reply: FixtureReply) { self.reply = reply }
}
