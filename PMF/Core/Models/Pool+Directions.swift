//
//  Pool+Directions.swift
//  PMF
//

import Foundation

extension Pool {
    /// Apple Maps directions to the pool: by coordinates when known, otherwise by address.
    var directionsURL: URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        let destination: String
        if let latitude, let longitude {
            destination = "\(latitude),\(longitude)"
        } else {
            destination = "\(address), Montréal, QC"
        }
        components?.queryItems = [
            URLQueryItem(name: "daddr", value: destination),
            URLQueryItem(name: "q", value: name),
        ]
        return components?.url
    }
}
