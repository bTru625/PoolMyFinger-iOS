//
//  ConsistencyTrackerCard.swift
//  PMF
//

import Charts
import SwiftUI

/// Consistency tracker on Home. Month (default): the in-app calendar, a rounded square per day
/// (logged swims `primary`, planned swims `primary` at half strength with their start time; a planned
/// day opens its swim). All Time: `AllTimeChartsView` (swims per month; time and distance graphs are
/// in My Swims).
struct ConsistencyTrackerCard: View {
    @Bindable var viewModel: HomeViewModel
    let now: Date
    /// A planned day was tapped: opens that swim's page.
    var onOpenSwim: (UUID) -> Void = { _ in }
    /// Landscape: the cells say more (pool, times, buddies, distance and time).
    var isWide = false
    /// The small clear button on a past, unlogged swim (wide cells): asks to delete it.
    var onClearPastSwim: (UUID) -> Void = { _ in }
    /// A past, unlogged planned swim was tapped: opens Log a swim with it picked.
    var onLogPastSwim: (UUID) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            PMFAccentSegmented(
                title: "View", options: ConsistencyTab.allCases, label: \.title,
                selection: $viewModel.trackerTab
            )

            switch viewModel.trackerTab {
            case .month:
                monthGrid(viewModel.month(containing: now))
            case .allTime:
                AllTimeChartsView(viewModel: viewModel, now: now)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pmfCard(padding: PMFSpacing.l)
    }

    // MARK: Month

    private func monthGrid(_ month: CalendarMonth) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: PMFSpacing.xs), count: 7)
        return VStack(alignment: .leading, spacing: PMFSpacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Text(month.monthStart.formatted(.dateTime.month(.wide).year()))
                    .font(PMFFont.body.weight(.semibold))
                    .foregroundStyle(PMFColor.text)
                Spacer()
                Text(swimDaysText(month.swimDayCount))
                    .font(PMFFont.secondary)
                    .foregroundStyle(PMFColor.textSecondary)
            }

            LazyVGrid(columns: columns, spacing: PMFSpacing.xs) {
                ForEach(Array(month.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(PMFColor.textSecondary)
                        .accessibilityHidden(true)
                }
                ForEach(Array(month.cells.enumerated()), id: \.offset) { _, cell in
                    if let cell {
                        dayCell(cell)
                    } else {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .accessibilityHidden(true)
                    }
                }
            }

            Divider().overlay(PMFColor.separator)

            VStack(spacing: PMFSpacing.xs) {
                totalRow("Total time", durationText(minutes: month.minutes))
                totalRow("Total distance", distanceText(metres: month.metres))
            }
        }
    }

    private func totalRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(PMFColor.textSecondary)
            Spacer()
            Text(value)
                .font(PMFFont.body.weight(.semibold))
                .foregroundStyle(PMFColor.text)
        }
        .font(PMFFont.body)
        .accessibilityElement(children: .combine)
    }

    /// "45 mins", "1 hr", "7 hrs 25 mins".
    private func durationText(minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        guard hours > 0 else { return mins == 1 ? "1 min" : "\(mins) mins" }
        let hoursPart = hours == 1 ? "1 hr" : "\(hours) hrs"
        return mins == 0 ? hoursPart : "\(hoursPart) \(mins) \(mins == 1 ? "min" : "mins")"
    }

    /// "12.4 km" (one decimal; "850 m" under a kilometre).
    private func distanceText(metres: Int) -> String {
        guard metres >= 1000 else { return "\(metres) m" }
        return "\((Double(metres) / 1000).formatted(.number.precision(.fractionLength(1)))) km"
    }

    /// A rounded square per day, the date number at the top right. A day with a logged swim is
    /// filled `primary` and, by the weekly goal, says the distance or time swum (nothing for a
    /// swims-per-week goal). A day with a planned swim is `primary` at half strength with the swim's
    /// start time under the number, and opens that swim. Today is outlined in the accent colour.
    @ViewBuilder
    private func dayCell(_ cell: CalendarDayCell) -> some View {
        // The square is fixed first and the content is laid over it, so what is inside (the Clear
        // button's row, say) can never make one cell taller than the others.
        let content = Color.clear.aspectRatio(1, contentMode: .fit).overlay {
          ZStack(alignment: isWide ? .topLeading : .topTrailing) {
            RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                .fill(fill(for: cell))
            if !cell.swam && !cell.hasPlannedSwim {
                RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                    .strokeBorder(PMFColor.textSecondary.opacity(0.35), lineWidth: 1)
            }
            if cell.isToday {
                RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                    .strokeBorder(PMFColor.accent, lineWidth: 2)
            }
            if isWide {
                wideContent(cell)
            } else {
            // The date number stays at the top right; anything under it (time, distance, start
            // time) is centred across the cell.
            VStack(spacing: 1) {
                Text("\(cell.day)")
                    .font(.caption2.weight(cell.isToday ? .bold : .regular))
                    .foregroundStyle(numberColor(for: cell))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, PMFSpacing.s)
                if let detail = detailText(for: cell) {
                    Text(detail)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(detailColor(for: cell))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.horizontal, 2)
                }
                Spacer(minLength: 0)
            }
            // The same margin around the date as the wide cells.
            .padding(.top, PMFSpacing.s)
            }
          }
          .clipShape(RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
        }

        if !cell.swam, let id = cell.plannedSwimID {
            content
                .contentShape(Rectangle())
                // A past swim that wasn't logged opens Log a swim with it picked; others open the swim.
                .onTapGesture { cell.plannedIsPast ? onLogPastSwim(id) : onOpenSwim(id) }
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(accessibilityDate(cell))
                .accessibilityValue(plannedAccessibility(cell))
                .accessibilityHint(cell.plannedIsPast ? "Opens Log a swim" : "Opens the swim")
                .accessibilityAction(named: "Delete swim") {
                    if cell.plannedIsPast { onClearPastSwim(id) }
                }
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityDate(cell))
                .accessibilityValue(cell.swam ? loggedAccessibility(cell) : "No swim")
        }
    }

    private func fill(for cell: CalendarDayCell) -> Color {
        if cell.swam { return PMFColor.primary }
        // A planned swim that is over and wasn't logged is much fainter than one still ahead.
        if cell.hasPlannedSwim { return PMFColor.primary.opacity(cell.plannedIsPast ? 0.1 : 0.5) }
        return .clear
    }

    /// Text on a logged day sits on solid primary; on a planned day it sits on a faded fill (50% or
    /// 30%), where the normal text colour reads better than `onPrimary`.
    private func numberColor(for cell: CalendarDayCell) -> Color {
        if cell.swam { return PMFColor.onPrimary }
        if cell.hasPlannedSwim { return PMFColor.text }
        return PMFColor.textSecondary.opacity(0.7)
    }

    private func detailColor(for cell: CalendarDayCell) -> Color {
        cell.swam ? PMFColor.onPrimary : PMFColor.text
    }

    // MARK: Wide (landscape) cells

    /// More in each cell, with a roomier margin around the date number: for a planned swim the
    /// pool, start and end and a Swim Buddies icon; for a logged day the pool, distance and time;
    /// for a past planned swim that wasn't logged the pool and times and a small clear button.
    private func wideContent(_ cell: CalendarDayCell) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .top) {
                // Swim Buddies coming: the icon sits top left, level with the date.
                if cell.plannedHasBuddies, !cell.swam {
                    Image(systemName: "person.2.fill")
                        .font(.footnote)
                        .foregroundStyle(detailColor(for: cell))
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                Text("\(cell.day)")
                    .font(.footnote.weight(cell.isToday ? .bold : .regular))
                    .foregroundStyle(numberColor(for: cell))
            }
            // Two rows are always kept for the pool name, so the rows under it line up from cell
            // to cell, with or without a pool. One size throughout; a long name ends in "…".
            Text(cell.swam ? (cell.loggedPoolName ?? " ") : (cell.plannedPoolName ?? " "))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(detailColor(for: cell))
                .lineLimit(2, reservesSpace: true)
                .truncationMode(.tail)
            // One row for the rest.
            Text(wideDataLine(cell))
                .font(.caption2)
                .foregroundStyle(detailColor(for: cell))
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
            if cell.plannedIsPast, !cell.swam, let id = cell.plannedSwimID {
                Button { onClearPastSwim(id) } label: {
                    Text("Clear")
                        .font(.caption2)
                        .foregroundStyle(PMFColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, PMFSpacing.s)
        .padding(.vertical, PMFSpacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Distance and time for a logged day, start and end for a planned swim.
    private func wideDataLine(_ cell: CalendarDayCell) -> String {
        if cell.swam {
            return [cell.metres > 0 ? distanceShort(cell.metres) : nil,
                    cell.minutes > 0 ? durationShort(cell.minutes) : nil]
                .compactMap { $0 }.joined(separator: " · ")
        }
        guard let start = cell.plannedStart, let end = cell.plannedEnd else { return " " }
        // Spaces dropped ("5:00PM–6:30PM") so the range fits on one row at this size.
        func short(_ date: Date) -> String {
            date.formatted(date: .omitted, time: .shortened)
                .replacingOccurrences(of: "\u{202F}", with: "")
                .replacingOccurrences(of: " ", with: "")
        }
        return short(start) + "–" + short(end)
    }

    /// Under the date: the logged distance or time (by the weekly goal; nothing for a swims goal or
    /// no goal), or the planned swim's start time.
    private func detailText(for cell: CalendarDayCell) -> String? {
        if cell.swam {
            switch viewModel.dashboard.weeklyGoal?.kind {
            case .distance: return cell.metres > 0 ? distanceShort(cell.metres) : nil
            case .duration: return cell.minutes > 0 ? durationShort(cell.minutes) : nil
            case .swims, nil: return nil
            }
        }
        if let start = cell.plannedStart {
            return start.formatted(date: .omitted, time: .shortened)
        }
        return nil
    }

    /// "850 m", "2.4 km".
    private func distanceShort(_ metres: Int) -> String {
        guard metres >= 1000 else { return "\(metres) m" }
        return "\((Double(metres) / 1000).formatted(.number.precision(.fractionLength(0...1)))) km"
    }

    /// "45m", "1h 5m".
    private func durationShort(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        guard hours > 0 else { return "\(mins)m" }
        return mins == 0 ? "\(hours)h" : "\(hours)h \(mins)m"
    }

    private func accessibilityDate(_ cell: CalendarDayCell) -> String {
        cell.date.formatted(.dateTime.month(.wide).day()) + (cell.isToday ? ", today" : "")
    }

    private func loggedAccessibility(_ cell: CalendarDayCell) -> String {
        var parts = ["Swam"]
        if cell.minutes > 0 { parts.append(durationText(minutes: cell.minutes)) }
        if cell.metres > 0 { parts.append(distanceText(metres: cell.metres)) }
        return parts.joined(separator: ", ")
    }

    private func plannedAccessibility(_ cell: CalendarDayCell) -> String {
        guard let start = cell.plannedStart else { return "Swim planned" }
        return "Swim planned at " + start.formatted(date: .omitted, time: .shortened)
    }

    private func swimDaysText(_ count: Int) -> String {
        count == 1 ? "1 swim day" : "\(count) swim days"
    }
}

#Preview("Month") {
    ScrollView {
        ConsistencyTrackerCard(viewModel: HomeViewModel(), now: Date())
            .padding()
    }
    .pmfScreenBackground()
}
