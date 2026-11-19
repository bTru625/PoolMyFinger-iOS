//
//  JSONCoding.swift
//  PMF
//
//  How the app reads and writes the backend's JSON. FastAPI (Pydantic) uses snake_case
//  keys and ISO 8601 timestamps such as "2026-11-18T23:32:01.840262Z"; Swift uses
//  camelCase and `Date`. Only the boundary converts, so models stay plain Swift.
//

import Foundation

nonisolated enum JSONCoding {
    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = parseDate(text) else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "Not an ISO 8601 date: \(text)")
            }
            return date
        }
        return decoder
    }()

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    /// Accepts ISO 8601 timestamps with or without fractional seconds, any number of
    /// fraction digits (Python writes microseconds), and either "Z" or "+00:00".
    static func parseDate(_ text: String) -> Date? {
        let trimmed = trimmingFraction(text)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: trimmed) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: trimmed)
    }

    /// "…01.840262Z" becomes "…01.840Z": the formatters only read milliseconds.
    private static func trimmingFraction(_ text: String) -> String {
        guard let dot = text.firstIndex(of: "."),
              let end = text[dot...].firstIndex(where: { !$0.isNumber && $0 != "." })
        else { return text }
        let digits = text[text.index(after: dot)..<end]
        guard digits.count > 3 else { return text }
        return String(text[...dot]) + digits.prefix(3) + text[end...]
    }
}
