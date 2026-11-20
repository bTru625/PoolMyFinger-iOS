//
//  PreferencesView.swift
//  PMF
//

import SwiftUI

/// P3. Appearance, metres or lengths, and a default postal code. Everything here is saved on
/// the phone only, so guests get the same screen.
struct PreferencesView: View {
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(DistanceUnit.storageKey) private var distanceUnit: DistanceUnit = .metres
    @AppStorage(PostalCode.storageKey) private var savedPostalCode = ""

    @State private var postalCodeText = ""
    @State private var postalCodeMessage: PostalCodeMessage?
    @FocusState private var isPostalCodeFocused: Bool

    private enum PostalCodeMessage: Equatable {
        case saved
        case removed
        case invalid
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PMFSpacing.l) {
                appearanceCard
                //distanceCard
                postalCodeCard
            }
            .padding(PMFSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Preferences")
        .navigationBarTitleDisplayMode(.inline)
        .pmfScreenBackground()
        .onAppear { postalCodeText = savedPostalCode }
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Appearance")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            Picker("Appearance", selection: $appearance) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)
            Text("System follows your phone's light or dark setting.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    /*
    private var distanceCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Distance")
                .font(.headline)
                .foregroundStyle(PMFColor.text)
            Picker("Distance", selection: $distanceUnit) {
                ForEach(DistanceUnit.allCases) { unit in
                    Text(unit.title).tag(unit)
                }
            }
            .pickerStyle(.segmented)
            Text("One length is the length of the pool: 25 m unless you change it when you log a swim.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .pmfCard(padding: PMFSpacing.l)
    }
     */

    private var postalCodeCard: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.m) {
            Text("Default postal code")
                .font(.headline)
                .foregroundStyle(PMFColor.text)

            TextField("e.g. H2X 1Y4", text: $postalCodeText)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .textContentType(.postalCode)
                .submitLabel(.done)
                .focused($isPostalCodeFocused)
                .onSubmit(savePostalCode)
                .onChange(of: postalCodeText) { _, _ in
                    if postalCodeMessage == .invalid { postalCodeMessage = nil }
                }
                .padding(.horizontal, PMFSpacing.m)
                .padding(.vertical, PMFSpacing.m)
                .background(PMFColor.tint, in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous))
                .accessibilityLabel("Default postal code")

            if let postalCodeMessage {
                Label(messageText(postalCodeMessage), systemImage: messageIcon(postalCodeMessage))
                    .font(PMFFont.secondary)
                    .foregroundStyle(postalCodeMessage == .invalid ? Color.red : PMFColor.primary)
            }

            Text("Used to sort pools by distance. Saved on this phone only.")
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.textSecondary)

            HStack(spacing: PMFSpacing.m) {
                if !savedPostalCode.isEmpty {
                    Button("Remove", action: removePostalCode)
                        .buttonStyle(.pmfSecondary)
                }
                Button("Save", action: savePostalCode)
                    .buttonStyle(.pmfPrimary)
                    .disabled(postalCodeText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .pmfCard(padding: PMFSpacing.l)
    }

    private func savePostalCode() {
        guard let postalCode = PostalCode(postalCodeText) else {
            postalCodeMessage = .invalid
            return
        }
        savedPostalCode = postalCode.value
        postalCodeText = postalCode.value
        postalCodeMessage = .saved
        isPostalCodeFocused = false
    }

    private func removePostalCode() {
        savedPostalCode = ""
        postalCodeText = ""
        postalCodeMessage = .removed
        isPostalCodeFocused = false
    }

    private func messageText(_ message: PostalCodeMessage) -> String {
        switch message {
        case .saved:   "Saved."
        case .removed: "Removed."
        case .invalid: "Enter a Canadian postal code, like H2X 1Y4."
        }
    }

    private func messageIcon(_ message: PostalCodeMessage) -> String {
        switch message {
        case .saved, .removed: "checkmark.circle"
        case .invalid:         "exclamationmark.circle"
        }
    }
}

#Preview {
    NavigationStack {
        PreferencesView()
    }
}
