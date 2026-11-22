//
//  PostalCodeLocator.swift
//  PMF
//
//  Turns the saved postal code (Profile > Preferences) into a map location, so pools can be
//  sorted by distance. Used by Log a swim's pool picker; Swim Times' distance sort can use it
//  later. The postal code is looked up with Apple Maps on the device; it is never sent to our
//  backend.
//

import CoreLocation
import MapKit

protocol PostalCodeLocator: Sendable {
    /// The postal code's location, or nil when it can't be found.
    func location(for postalCode: PostalCode) async throws -> CLLocation?
}

/// Looks up postal codes with MapKit's geocoder (iOS 26).
struct MapKitPostalCodeLocator: PostalCodeLocator {
    func location(for postalCode: PostalCode) async throws -> CLLocation? {
        guard let request = MKGeocodingRequest(addressString: "\(postalCode.value), QC, Canada") else {
            return nil
        }
        return try await request.mapItems.first?.location
    }
}

/// For previews and tests: always returns the same location (or none).
struct FixedPostalCodeLocator: PostalCodeLocator {
    var fixedLocation: CLLocation?

    func location(for postalCode: PostalCode) async throws -> CLLocation? {
        fixedLocation
    }
}
