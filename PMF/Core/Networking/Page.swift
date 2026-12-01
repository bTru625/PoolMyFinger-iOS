//
//  Page.swift
//  PMF
//
//  Lists that grow with use (logged swims, planned swims, notifications) come as one page:
//  `{"items": [...], "next_cursor": null}` (contract section 1, "Lists"). The backend sends
//  everything in one page for now; `sendAll` follows `next_cursor` so paging can be switched
//  on without changing the app.
//

import Foundation

nonisolated struct Page<Item: Decodable & Sendable>: Decodable, Sendable {
    let items: [Item]
    let nextCursor: String?
}

nonisolated extension APIClient {
    /// Every item of a paged list, page after page. `endpoint` builds the request for a
    /// cursor (nil for the first page).
    func sendAll<Item>(_ endpoint: (String?) throws -> Endpoint<Page<Item>>) async throws -> [Item] {
        var items: [Item] = []
        var cursor: String?
        var pages = 0
        repeat {
            let page = try await send(try endpoint(cursor))
            items += page.items
            cursor = page.nextCursor
            pages += 1
        } while cursor != nil && pages < 100
        return items
    }
}

nonisolated extension Endpoint {
    /// Adds `?cursor=` when there is one.
    func cursor(_ cursor: String?) -> Endpoint {
        guard let cursor else { return self }
        var copy = self
        copy.query.append(URLQueryItem(name: "cursor", value: cursor))
        return copy
    }
}
