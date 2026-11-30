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

    /// Answers one request as the backend would: JSON body, status code, FastAPI-style
    /// `{"detail": ...}` errors.
    func respond(to request: URLRequest) async throws -> (Data, URLResponse) {
        if latency > .zero {
            try await Task.sleep(for: latency)
        }
        guard let url = request.url else { throw URLError(.badURL) }
        let path = url.path.split(separator: "/").map(String.init)
        var query: [String: String] = [:]
        for item in URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [] {
            query[item.name] = item.value
        }
        let reply: FixtureReply
        do {
            reply = try route(method: request.httpMethod ?? "GET", path: path, query: query, body: request.httpBody)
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

    private func route(method: String, path: [String], query: [String: String], body: Data?) throws -> FixtureReply {
        if let reply = try planningRoute(method: method, path: path, query: query, body: body) {
            return reply
        }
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
        if method == "PUT", Self.match("me/profile", path) != nil {
            return try saveProfile(body: body)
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

    /// PUT /me/profile (onboarding's first step): saves the username and name, refusing a
    /// username another swimmer has (ignoring case) like the backend's unique index will.
    private func saveProfile(body: Data?) throws -> FixtureReply {
        guard let body = Self.object(from: body) else { return .error(422, "Expected a JSON object") }
        let username = (body["username"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !username.isEmpty else { return .error(422, "username_required") }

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

        if method == "PUT", Self.match("me/planned-swims/:id", path) != nil {
            guard let body = Self.object(from: body), let part = Self.part(body) else {
                return .error(422, "validation_error")
            }
            var swims = try removing(body["replaces_swim_id"], from: list("planned_swims"))
            switch try check([part], against: swims) {
            case .failure(let failure): return failure.reply
            case .success(let owner):
                let swim = newPlannedSwim(poolID: owner.0, poolName: owner.1, slotID: part.slotID,
                                          startsAt: part.startsAt, endsAt: part.endsAt, seriesID: nil, joinID: nil)
                swims.append(swim)
                store["planned_swims"] = swims
                return try .json(swim, status: 201)
            }
        }

        // Contract draft (2026-11-29): a swim across back-to-back sessions, one part each.
        if method == "PUT", let params = Self.match("me/planned-joins/:id", path) {
            guard let body = Self.object(from: body),
                  let rawParts = body["parts"] as? [[String: Any]], rawParts.count >= 2
            else { return .error(422, "validation_error") }
            let parts = rawParts.compactMap(Self.part).sorted { $0.startsAt < $1.startsAt }
            guard parts.count == rawParts.count else { return .error(422, "validation_error") }
            for (earlier, later) in zip(parts, parts.dropFirst()) {
                let gap = later.startsAt.timeIntervalSince(earlier.endsAt) / 60
                guard gap >= 0, gap <= 15, calendar.isDate(earlier.startsAt, inSameDayAs: later.startsAt) else {
                    return .error(422, "parts_not_joined")
                }
            }
            var swims = try removing(body["replaces_swim_id"], from: list("planned_swims"))
            switch try check(parts, against: swims) {
            case .failure(let failure): return failure.reply
            case .success(let owner):
                let joinID = params[0].lowercased()
                let created = parts.map {
                    newPlannedSwim(poolID: owner.0, poolName: owner.1, slotID: $0.slotID,
                                   startsAt: $0.startsAt, endsAt: $0.endsAt, seriesID: nil, joinID: joinID)
                }
                swims += created
                store["planned_swims"] = swims
                return try .json(created, status: 201)
            }
        }

        if method == "PUT", Self.match("me/planned-series/:id", path) != nil {
            guard let body = Self.object(from: body),
                  let first = (body["first_date"] as? String).flatMap({ WireFormat.day($0, calendar: calendar) })
            else { return .error(422, "validation_error") }
            // A joined repeat sends `parts`; otherwise the single slot's fields.
            let rawParts = body["parts"] as? [[String: Any]] ?? [body]
            let parts: [(slotID: Int, start: Int, end: Int)] = rawParts.compactMap { raw in
                guard let slotID = raw["slot_id"] as? Int,
                      let start = (raw["start_time"] as? String).flatMap(WireFormat.minutes(fromTime:)),
                      let end = (raw["end_time"] as? String).flatMap(WireFormat.minutes(fromTime:)), end > start
                else { return nil }
                return (slotID, start, end)
            }
            guard !parts.isEmpty, parts.count == rawParts.count,
                  let owner = try poolOfSlot(parts[0].slotID)
            else { return .error(422, "validation_error") }
            // Rows up to the earlier of the period's end and 12 weeks ahead (contract, series horizon).
            let horizon = calendar.date(byAdding: .day, value: 12 * 7 - 1, to: first) ?? first
            var datesByPart: [[Date]] = []
            for part in parts {
                datesByPart.append(try plannableDates(poolID: owner.0, slotID: part.slotID, from: first, to: horizon) ?? [])
            }
            let days = Set(datesByPart.flatMap { $0 }).sorted()
            guard days.first == first else { return .error(422, "slot_not_on_date") }
            nextID += 1
            let seriesID = nextID
            var swims = try list("planned_swims")
            var created: [[String: Any]] = []
            for day in days {
                // A date where a part's session doesn't run keeps the parts that do (decided
                // 2026-11-29); the backend also writes a joined_swim_shortened notice.
                let running = parts.indices.filter { datesByPart[$0].contains(day) }
                let joinID = running.count > 1 ? UUID().uuidString.lowercased() : nil
                for index in running {
                    let part = parts[index]
                    guard !isPlanned(slotID: part.slotID, on: day, in: swims),
                          let startsAt = calendar.date(byAdding: .minute, value: part.start, to: day),
                          let endsAt = calendar.date(byAdding: .minute, value: part.end, to: day),
                          startsAt > .now
                    else { continue }
                    let swim = newPlannedSwim(poolID: owner.0, poolName: owner.1, slotID: part.slotID,
                                              startsAt: startsAt, endsAt: endsAt, seriesID: seriesID, joinID: joinID)
                    created.append(swim)
                    swims.append(swim)
                }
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
            // `scope=join` removes every part of a joined swim (contract draft).
            let swims = try list("planned_swims")
            store["planned_swims"] = query["scope"] == "join"
                ? removing(params[0], from: swims)
                : swims.filter { !Self.sameID($0["id"], params[0]) }
            return .noContent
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
            (swim["slot_id"] as? Int) == slotID
                && (swim["status"] as? String) != "cancelled"
                && (swim["starts_at"] as? String).flatMap(Self.date).map { calendar.isDate($0, inSameDayAs: day) } == true
        }
    }

    /// The planned swims without the one with this id and, when it's part of a joined swim,
    /// the other parts too.
    private func removing(_ id: Any?, from swims: [[String: Any]]) -> [[String: Any]] {
        guard let id = id.map({ "\($0)" }), !id.isEmpty, !(id == "<null>") else { return swims }
        let joinID = swims.first { Self.sameID($0["id"], id) }?["join_id"] as? String
        return swims.filter { swim in
            if Self.sameID(swim["id"], id) { return false }
            if let joinID, (swim["join_id"] as? String) == joinID { return false }
            return true
        }
    }

    /// Every part is a plannable session of one pool, not already planned, not in the past.
    /// Succeeds with the pool's id and name.
    private func check(
        _ parts: [(slotID: Int, startsAt: Date, endsAt: Date)], against swims: [[String: Any]]
    ) throws -> Result<(Int, String), FixtureFailure> {
        let calendar = WireFormat.montreal
        var owner: (Int, String)?
        for part in parts {
            guard let found = try poolOfSlot(part.slotID) else { return .failure(FixtureFailure(.error(422, "slot_not_found"))) }
            if let owner, owner.0 != found.0 { return .failure(FixtureFailure(.error(422, "parts_not_joined"))) }
            owner = found
            if part.startsAt < .now { return .failure(FixtureFailure(.error(422, "starts_in_past"))) }
            let day = calendar.startOfDay(for: part.startsAt)
            let dates = try plannableDates(poolID: found.0, slotID: part.slotID, from: day, to: day) ?? []
            guard dates.contains(day) else { return .failure(FixtureFailure(.error(422, "slot_not_on_date"))) }
            if isPlanned(slotID: part.slotID, on: day, in: swims) {
                return .failure(FixtureFailure(.error(409, "already_planned")))
            }
        }
        guard let owner else { return .failure(FixtureFailure(.error(422, "validation_error"))) }
        return .success(owner)
    }

    nonisolated private static func part(_ raw: [String: Any]) -> (slotID: Int, startsAt: Date, endsAt: Date)? {
        guard let slotID = raw["slot_id"] as? Int,
              let startsAt = (raw["starts_at"] as? String).flatMap(date),
              let endsAt = (raw["ends_at"] as? String).flatMap(date),
              endsAt > startsAt
        else { return nil }
        return (slotID, startsAt, endsAt)
    }

    private func newPlannedSwim(
        poolID: Int, poolName: String, slotID: Int, startsAt: Date, endsAt: Date, seriesID: Int?, joinID: String?
    ) -> [String: Any] {
        nextID += 1
        var swim: [String: Any] = [
            "id": nextID,
            "pool_id": poolID,
            "pool_name": poolName,
            "slot_id": slotID,
            "starts_at": Self.iso(startsAt),
            "ends_at": Self.iso(endsAt),
            "status": "planned",
            "reminder_minutes_before": NSNull(),
            "series_id": NSNull(),
            "join_id": NSNull(),
            "swimming_with": [] as [Any],
        ]
        if let seriesID { swim["series_id"] = seriesID }
        if let joinID { swim["join_id"] = joinID }
        return swim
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

    /// FastAPI's error shape: {"detail": "..."}.
    static func error(_ status: Int, _ detail: String) -> FixtureReply {
        let body = (try? JSONSerialization.data(withJSONObject: ["detail": detail])) ?? Data()
        return FixtureReply(status: status, body: body)
    }

    static let noContent = FixtureReply(status: 204, body: Data())
}

/// A refusal from a fixture check, as an `Error` so it can sit in a `Result`.
nonisolated struct FixtureFailure: Error {
    let reply: FixtureReply
    init(_ reply: FixtureReply) { self.reply = reply }
}
