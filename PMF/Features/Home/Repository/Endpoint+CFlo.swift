//
//  Endpoint+CFlo.swift
//  PMF
//
//  GET /me/cflo: the swimmer's weekly C.Flo scores (table `cflo`), oldest first. The app never calculates
//  C.Flo (CLAUDE.md section 3); where it is calculated is not decided. Shape from the draft
//  contract (backend docs/contract/api-contract.md). An empty list means no history yet.
//

import Foundation

nonisolated struct CFloWeekDTO: Decodable, Sendable, Equatable {
    /// The first day of the week the score is for, "2026-11-15".
    let weekStart: String
    /// nil while the week's score isn't worked out yet.
    let score: Int?
}

nonisolated extension Endpoint where Response == [CFloWeekDTO] {
    static func myCFlo(weeks: Int = 30) -> Endpoint {
        Endpoint(.get, "me/cflo", query: [URLQueryItem(name: "weeks", value: String(weeks))])
    }
}
