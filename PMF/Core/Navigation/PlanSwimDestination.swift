//
//  PlanSwimDestination.swift
//  PMF
//

import SwiftUI

/// Builds the Plan a swim sheet for a `PlanSwimPresentation` (a pressed slot, nothing chosen,
/// or a planned swim to edit). RootView sets it to the Planner feature's `PlanSwimView`, so
/// Swim Times, pool detail and Home open it without importing Planner. `onSaved` gets the
/// confirmation to show ("Swim planned").
struct PlanSwimDestination: Sendable {
    let make: @MainActor @Sendable (PlanSwimPresentation, @escaping @MainActor (String) -> Void) -> AnyView

    @MainActor
    func callAsFunction(
        _ presentation: PlanSwimPresentation,
        onSaved: @escaping @MainActor (String) -> Void
    ) -> AnyView {
        make(presentation, onSaved)
    }
}

extension EnvironmentValues {
    /// Default used by previews that don't set one.
    @Entry var planSwimDestination = PlanSwimDestination { presentation, _ in
        AnyView(Text(presentation.request.map { "Plan a swim at \($0.pool.name)" } ?? "Plan a swim"))
    }
}

extension View {
    /// Shows the Plan a swim sheet (full height) while `item` is set, and a toast here once a
    /// swim is saved. `onSaved` runs after a save, e.g. to reload the screen's swims.
    func planSwimSheet(
        item: Binding<PlanSwimPresentation?>,
        onSaved: @escaping @MainActor () -> Void = {}
    ) -> some View {
        modifier(PlanSwimSheetModifier(item: item, onSaved: onSaved))
    }
}

private struct PlanSwimSheetModifier: ViewModifier {
    @Binding var item: PlanSwimPresentation?
    let onSaved: @MainActor () -> Void

    @Environment(\.planSwimDestination) private var destination
    @State private var toast: PMFToastMessage?

    func body(content: Content) -> some View {
        content
            .sheet(item: $item) { presentation in
                destination(presentation) { message in
                    toast = .success(message)
                    onSaved()
                }
                // Always full height for now (decided 2026-11-29).
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
            .pmfToast($toast)
    }
}
