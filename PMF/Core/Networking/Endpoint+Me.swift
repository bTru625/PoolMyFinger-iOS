//
//  Endpoint+Me.swift
//  PMF
//
//  GET /me: who the backend thinks the access token belongs to. The first real call from
//  the app; it proves that sign-in, the token and the backend's check all line up.
//

import Foundation

nonisolated struct MeResponse: Decodable, Sendable, Equatable {
    let id: UUID
    let email: String?
    let isAnonymous: Bool
}

nonisolated extension Endpoint where Response == MeResponse {
    static var me: Endpoint { Endpoint(.get, "me") }
}
