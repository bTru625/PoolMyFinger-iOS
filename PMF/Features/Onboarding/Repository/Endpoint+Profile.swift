//
//  Endpoint+Profile.swift
//  PMF
//
//  PUT /me/profile: creates the swimmer's profile (or updates it). The FRONTEND'S PROPOSAL:
//  the backend has no profile route yet (docs/api-fixtures.md). The username is no longer sent
//  at sign-up, so the profile row is created here, by onboarding's first step. The answer is the
//  same `ProfileDTO` as `GET /me/profile`.
//

import Foundation

/// PUT /me/profile body. The username is already trimmed and lower case.
nonisolated struct ProfileSaveDTO: Encodable, Sendable, Equatable {
    var username: String
    /// nil for no name: the app then shows the username.
    var displayName: String?
    /// IANA time zone of the phone, e.g. "America/Toronto".
    var timezone: String
}

nonisolated extension Endpoint where Response == ProfileDTO {
    /// 200 with the stored profile; 409 `username_taken` when another swimmer has the username
    /// (compared ignoring case); 422 when it breaks the username rules.
    static func saveMyProfile(_ profile: ProfileSaveDTO) throws -> Endpoint {
        try .json(.put, "me/profile", body: profile)
    }
}
