//
//  PlannedSwimMenu.swift
//  PMF
//
//  The long-press menu on Home's planned swims: edit (Plan a swim sheet), invite Swim
//  Buddies (H4), cancel (H3; a weekly repeat also offers "this and later", H5).
//

import SwiftUI

struct PlannedSwimActions {
    var edit: ((ScheduledSwim) -> Void)?
    var invite: ((ScheduledSwim) -> Void)?
    /// Asks before cancelling.
    var cancel: ((ScheduledSwim, PlannedSwimDeleteScope) -> Void)?
}

struct PlannedSwimMenuItems: View {
    let swim: ScheduledSwim
    let actions: PlannedSwimActions

    var body: some View {
        if let edit = actions.edit {
            Button("Edit swim", systemImage: "pencil") { edit(swim) }
        }
        if let invite = actions.invite {
            Button("Invite Swim Buddies", systemImage: "person.badge.plus") { invite(swim) }
        }
        if let cancel = actions.cancel {
            Button("Cancel swim", systemImage: "xmark.circle", role: .destructive) { cancel(swim, .this) }
            if swim.seriesID != nil {
                Button("Cancel this and later swims", systemImage: "calendar.badge.minus", role: .destructive) {
                    cancel(swim, .future)
                }
            }
        }
    }
}
