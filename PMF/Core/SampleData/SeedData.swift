//
//  SeedData.swift
//  PMF
//

import Foundation

/// TEST DATA for UI development. Pool names are fictional ("Piscine Test ...") and the
/// times are invented. Boroughs are real. Remove once the Supabase repository is wired up.
///
/// A few slots are computed from `now`, so a pool is always "Free swim now" and another
/// always has a "Next" time, whatever time you test at. Closures and changed days are also
/// relative to today. Coordinates are rough borough centres, not real pool locations, and
/// the City link is montreal.ca's home page because the pools are fictional.
enum PMFSeedData {
    static func pools(now: Date = Date(), calendar: Calendar = .current) -> [Pool] {
        let day: TimeInterval = 86_400
        let everyDay = Array(1...7)
        let weekdays = [2, 3, 4, 5, 6]
        let weekend = [1, 7]

        func t(_ hour: Int, _ minute: Int = 0) -> Int { hour * 60 + minute }

        func slots(_ days: [Int], _ start: Int, _ end: Int, _ audience: SwimmerType? = nil) -> [FreeSwimSlot] {
            days.map { FreeSwimSlot(dayOfWeek: $0, startMinutes: start, endMinutes: end, audience: audience) }
        }

        // Relative-to-now slots for today.
        let today = calendar.component(.weekday, from: now)
        let nowMinutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let liveSlot = FreeSwimSlot(
            dayOfWeek: today,
            startMinutes: max(0, nowMinutes - 30),
            endMinutes: min(1439, nowMinutes + 60),
            audience: nil
        )
        let soonStart = min(1380, nowMinutes + 40)
        let soonSlot = FreeSwimSlot(
            dayOfWeek: today,
            startMinutes: soonStart,
            endMinutes: min(1439, soonStart + 75),
            audience: .family
        )

        // Closures and changed days, relative to today (pool detail notices).
        let startOfToday = calendar.startOfDay(for: now)
        func inDays(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: days, to: startOfToday) ?? startOfToday
        }
        let cityPage = URL(string: "https://montreal.ca/")

        let pools: [Pool] = [
            Pool(
                name: "Piscine Test Ville-Marie",
                address: "100 Rue du Test",
                region: Region(name: "Ville-Marie"),
                types: [.indoor],
                slots: slots(everyDay, t(12), t(13, 30))
                    + slots(everyDay, t(17), t(18, 25), .adultsOnly),
                lastVerified: now - day,
                latitude: 45.5017,
                longitude: -73.5673,
                sourceURL: cityPage,
                exceptions: [
                    ScheduleException(date: inDays(1), kind: .closed, reason: "Maintenance"),
                    ScheduleException(date: inDays(3), startMinutes: t(12), endMinutes: t(13, 30),
                                      kind: .closed, reason: "Swim meet"),
                    ScheduleException(date: inDays(10), kind: .closed, reason: "Holiday"),
                ]
            ),
            Pool(
                name: "Piscine Test Plateau",
                address: "210 Avenue du Test",
                region: Region(name: "Le Plateau-Mont-Royal"),
                types: [.indoor],
                slots: slots(weekend, t(10), t(11, 30), .family),
                lastVerified: now - day,
                latitude: 45.5225,
                longitude: -73.5800,
                sourceURL: cityPage
            ),
            Pool(
                name: "Piscine Test Rosemont (extérieure)",
                address: "320 Boulevard du Test",
                region: Region(name: "Rosemont–La Petite-Patrie"),
                types: [.outdoor],
                slots: slots(everyDay, t(13), t(17)),
                lastVerified: now - 7 * day, // stale: more than 5 days
                latitude: 45.5430,
                longitude: -73.5880,
                sourceURL: cityPage
            ),
            Pool(
                name: "Aquacentre Test Côte-des-Neiges",
                address: "430 Chemin du Test",
                region: Region(name: "Côte-des-Neiges–Notre-Dame-de-Grâce"),
                types: [.indoor, .outdoor],
                slots: slots(weekdays, t(6, 30), t(8))
                    + slots(weekdays, t(20), t(21, 30), .seniors),
                lastVerified: now - 3 * day,
                latitude: 45.4930,
                longitude: -73.6290,
                sourceURL: cityPage
            ),
            Pool(
                name: "Piscine Test Villeray (nage en cours)",
                address: "540 Rue du Test Nord",
                region: Region(name: "Villeray–Saint-Michel–Parc-Extension"),
                types: [.indoor],
                slots: slots(weekdays, t(7), t(8, 30)) + [liveSlot],
                lastVerified: now - 2 * day,
                latitude: 45.5480,
                longitude: -73.6150,
                sourceURL: cityPage
            ),
            Pool(
                name: "Piscine Test Verdun (bientôt)",
                address: "650 Rue du Test Sud",
                region: Region(name: "Verdun"),
                types: [.indoor],
                slots: [soonSlot] + slots(weekend, t(14), t(15)),
                lastVerified: now - day,
                latitude: 45.4580,
                longitude: -73.5700,
                sourceURL: cityPage
            ),
            Pool(
                name: "Piscine Test Sud-Ouest",
                address: "760 Rue du Test Ouest",
                region: Region(name: "Le Sud-Ouest"),
                types: [.indoor],
                slots: slots([2, 4, 6], t(12), t(13), .allAges)
                    + slots([3, 5], t(19), t(20, 30), .allAges),
                lastVerified: now - 2 * day,
                latitude: 45.4780,
                longitude: -73.5800,
                sourceURL: cityPage
            ),
            Pool(
                name: "Piscine Test Ahuntsic (fermée)",
                address: "870 Avenue du Test Est",
                region: Region(name: "Ahuntsic-Cartierville"),
                types: [.outdoor],
                slots: [], // no free swim at all, and stale
                lastVerified: now - 9 * day
                // No location or City link: tests the fallbacks in pool detail.
            ),
            Pool(
                name: "Piscine Test Anjou",
                address: "980 Boulevard du Test",
                region: Region(name: "Anjou"),
                types: [.indoor],
                slots: slots(everyDay, t(9), t(10), .family)
                    + slots(everyDay, t(15, 30), t(17)),
                lastVerified: now - day,
                latitude: 45.6050,
                longitude: -73.5600,
                sourceURL: cityPage,
                exceptions: [
                    ScheduleException(date: inDays(2), startMinutes: t(9, 30), endMinutes: t(10),
                                      kind: .modified, reason: "Shorter session"),
                ]
            ),
            Pool(
                name: "Piscine Test LaSalle",
                address: "1090 Chemin du Test Sud",
                region: Region(name: "LaSalle"),
                types: [.indoor],
                slots: slots(weekdays, t(12), t(13), .adultsOnly)
                    + slots(weekend, t(8), t(9, 30)),
                lastVerified: now - 4 * day,
                latitude: 45.4300,
                longitude: -73.6300,
                sourceURL: cityPage
            ),
            Pool(
                name: "Piscine Test Hochelaga",
                address: "1200 Rue du Test Est",
                region: Region(name: "Mercier–Hochelaga-Maisonneuve"),
                types: [.indoor],
                slots: slots([7], t(13), t(15)),
                lastVerified: now - 2 * day,
                latitude: 45.5500,
                longitude: -73.5400,
                sourceURL: cityPage
            ),
            Pool(
                name: "Piscine Test Saint-Laurent",
                address: "1310 Boulevard du Test Nord",
                region: Region(name: "Saint-Laurent"),
                types: [.indoor],
                slots: slots(everyDay, t(21), t(22), .adultsOnly),
                lastVerified: now - day,
                latitude: 45.5070,
                longitude: -73.6930,
                sourceURL: cityPage
            ),
        ]
        // Stable ids, so a pool can be found again by id (Home's Next swim links to its pool).
        return pools.enumerated().map { index, pool in
            pool.with(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index + 1)) ?? pool.id)
        }
    }
}
