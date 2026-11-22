//
//  PoolPickerSheet.swift
//  PMF
//

import SwiftUI

/// Picks the pool for a logged swim (F5). A search field sits at the top; from two letters it
/// shows only the matching pools. Otherwise: the swimmer's pools, the five closest to their
/// postal code, then all pools (`PoolPickerList`). "Other pool" is for a pool not in the list.
struct PoolPickerSheet: View {
    let list: (String) -> PoolPickerList
    let selection: SwimLocation?
    let onPickPool: (Pool) -> Void
    let onPickOther: () -> Void
    let onClear: () -> Void

    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let current = list(query)
        NavigationStack {
            List {
                ForEach(current.sections) { section in
                    Section(section.kind.title) {
                        if section.pools.isEmpty {
                            Text("No pools match \u{201C}\(query.trimmingCharacters(in: .whitespaces))\u{201D}.")
                                .font(PMFFont.secondary)
                                .foregroundStyle(PMFColor.textSecondary)
                        }
                        ForEach(section.pools) { pool in
                            poolRow(pool)
                        }
                    }
                }

                Section {
                    Button {
                        onPickOther()
                        dismiss()
                    } label: {
                        row(title: "Other pool", subtitle: nil, isSelected: isOtherSelected)
                    }
                    if selection != nil {
                        Button("No pool", role: .destructive) {
                            onClear()
                            dismiss()
                        }
                    }
                }
            }
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search pool names"
            )
            .autocorrectionDisabled()
            .navigationTitle("Pool")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var isOtherSelected: Bool {
        if case .other = selection { return true }
        return false
    }

    private func poolRow(_ pool: Pool) -> some View {
        Button {
            onPickPool(pool)
            dismiss()
        } label: {
            row(title: pool.name, subtitle: pool.region.name, isSelected: selection?.poolID == pool.id)
        }
    }

    private func row(title: String, subtitle: String?, isSelected: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PMFFont.body)
                    .foregroundStyle(PMFColor.text)
                if let subtitle {
                    Text(subtitle)
                        .font(PMFFont.secondary)
                        .foregroundStyle(PMFColor.textSecondary)
                }
            }
            Spacer(minLength: PMFSpacing.s)
            if isSelected {
                Image(systemName: "checkmark")
                    .foregroundStyle(PMFColor.primary)
                    .accessibilityLabel("Selected")
            }
        }
        .contentShape(Rectangle())
    }
}

#Preview {
    let pools = PMFSeedData.pools()
    return Color.clear.sheet(isPresented: .constant(true)) {
        PoolPickerSheet(
            list: { query in
                PoolPickerList(pools: pools, usedPoolIDs: [pools[0].id], origin: nil, query: query)
            },
            selection: nil,
            onPickPool: { _ in },
            onPickOther: {},
            onClear: {}
        )
    }
}
