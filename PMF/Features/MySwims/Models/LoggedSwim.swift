//
//  LoggedSwim.swift
//  PMF
//

import Foundation

/// One logged swim, reduced to what My Swims totals need.
// TODO: Replace with the real `SwimSession` model (manual swim log, CLAUDE.md section 8) when
// Log a swim (F5) is built; the totals can then sum its exercises.
struct LoggedSwim: Hashable, Sendable {
    var date: Date
    var minutes: Int
    var metres: Int
}

/// Totals over a period, for the My Swims summary cards.
struct SwimTotals: Hashable, Sendable {
    var swims = 0
    var minutes = 0
    var metres = 0

    init(swims: Int = 0, minutes: Int = 0, metres: Int = 0) {
        self.swims = swims
        self.minutes = minutes
        self.metres = metres
    }

    init(_ logged: [LoggedSwim]) {
        self.init(
            swims: logged.count,
            minutes: logged.reduce(0) { $0 + $1.minutes },
            metres: logged.reduce(0) { $0 + $1.metres }
        )
    }

    /// "1 session" / "3 sessions".
    var sessionsText: String {
        swims == 1 ? "1 session" : "\(swims.formatted()) sessions"
    }

    /// "135 mins".
    var minutesText: String {
        minutes == 1 ? "1 min" : "\(minutes.formatted(.number.grouping(.never))) mins"
    }

    /// "7:25 hrs" (hours:minutes).
    var hoursText: String {
        "\(minutes / 60):\(String(format: "%02d", minutes % 60)) hrs"
    }

    /// "4500 m".
    var metresText: String {
        "\(metres.formatted(.number.grouping(.never))) m"
    }

    /// "12.4 km" (one decimal).
    var kilometersText: String {
        let km = (Double(metres) / 1000).formatted(.number.precision(.fractionLength(1)))
        return "\(km) km"
    }
}
