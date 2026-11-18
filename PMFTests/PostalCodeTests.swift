//
//  PostalCodeTests.swift
//  PMFTests
//

import Testing
@testable import PMF

struct PostalCodeTests {
    @Test(arguments: ["H2X 1Y4", "h2x1y4", "H2X-1Y4", "  h2x 1y4  "])
    func acceptsValidCodesAndFormatsThem(text: String) {
        #expect(PostalCode(text)?.value == "H2X 1Y4")
    }

    @Test(arguments: [
        "",          // empty
        "H2X 1Y",    // too short
        "H2X 1Y45",  // too long
        "12345",     // US ZIP
        "HHX 1Y4",   // letter where a digit goes
        "H2X 1YY",   // letter where a digit goes
        "D2X 1Y4",   // D is never used
        "H2X 1O4",   // O where a digit goes
        "W2X 1Y4",   // W is never the first letter
        "Z2X 1Y4",   // Z is never the first letter
        "É2X 1Y4",   // not ASCII
    ])
    func rejectsInvalidCodes(text: String) {
        #expect(PostalCode(text) == nil)
    }
}
