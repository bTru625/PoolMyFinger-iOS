//
//  SlotCardView.swift
//  PMF
//

import SwiftUI

/// One free-swim slot on a specific date, as its own card (`PMFSlotCard`). Used by the
/// expanded section of a pool card and by pool detail. The chevron means pressing it opens
/// Plan a swim; the caller wraps it in the button that does that (guests get the plain card).
struct SlotCardView: View {
    let item: PoolDetailSlot
    var showsChevron = false

    var body: some View {
        PMFSlotCard(
            time: PMFTime.range(start: item.slot.startMinutes, end: item.slot.endMinutes),
            audience: item.slot.audience?.title,
            status: status,
            showsChevron: showsChevron
        )
    }

    private var status: PMFSlotCard.Status {
        switch item.state {
        case .upcoming: .none
        case .now: .now
        case .ended: .ended
        case .cancelled: .cancelled
        }
    }
}

#Preview("Slot cards") {
    let slot = FreeSwimSlot(dayOfWeek: 2, startMinutes: 17 * 60, endMinutes: 18 * 60, audience: .adultsOnly)
    let day = Calendar.current.startOfDay(for: Date())
    VStack(spacing: PMFSpacing.m) {
        SlotCardView(item: PoolDetailSlot(slot: slot, date: day, state: .upcoming), showsChevron: true)
        SlotCardView(item: PoolDetailSlot(slot: slot, date: day, state: .now), showsChevron: true)
        SlotCardView(item: PoolDetailSlot(slot: slot, date: day, state: .ended))
        SlotCardView(item: PoolDetailSlot(slot: slot, date: day, state: .cancelled))
    }
    .padding()
    .pmfScreenBackground()
}
