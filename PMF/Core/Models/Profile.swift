//
//  Profile.swift
//  PMF
//

import Foundation

/// The signed-in swimmer. One per Supabase Auth user; the username is unique and chosen at sign-up.
struct Profile: Identifiable, Hashable, Sendable {
    let id: UUID
    /// Unique, chosen at sign-up (A2). Swim Buddies add each other by this exact username.
    var username: String
    var email: String
    var displayName: String?
    /// IANA time zone identifier, e.g. "America/Toronto".
    var timezone: String

    init(
        id: UUID = UUID(),
        username: String,
        email: String,
        displayName: String? = nil,
        timezone: String
    ) {
        self.id = id
        self.username = username
        self.email = email
        self.displayName = displayName
        self.timezone = timezone
    }

    /// For greetings: the first word of the display name, or the username when there's no name.
    var firstName: String {
        let first = displayName?
            .split(whereSeparator: \.isWhitespace)
            .first
            .map(String.init)
        if let first, !first.isEmpty { return first }
        return username
    }

    /// What to call the user on screen: their display name, or their username.
    var nameForDisplay: String {
        if let displayName, !displayName.isEmpty { return displayName }
        return username
    }
}
