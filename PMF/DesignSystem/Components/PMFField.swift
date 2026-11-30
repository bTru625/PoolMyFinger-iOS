//
//  PMFField.swift
//  PMF
//

import SwiftUI

/// A labelled input box in the app's style, with an optional message under it. Put the
/// `TextField` (or `SecureField`) inside; the box supplies the label, font, padding and border.
///
///     PMFField(label: "Username", hint: problem) {
///         TextField("Username", text: $username)
///     }
struct PMFField<Content: View>: View {
    let label: String
    /// Shown under the box when there is one (a validation message).
    var hint: String?
    /// Keeps the hint's line even when there's no hint, so what's below doesn't move as the
    /// hint comes and goes.
    var reservesHintSpace = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: PMFSpacing.xs) {
            Text(label)
                .font(PMFFont.secondary.weight(.semibold))
                .foregroundStyle(PMFColor.text)
            content
                .font(PMFFont.body)
                .padding(PMFSpacing.m)
                .background(
                    PMFColor.surface,
                    in: RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PMFRadius.chip, style: .continuous)
                        .strokeBorder(PMFColor.separator, lineWidth: 1)
                )
            if let hint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(PMFColor.textSecondary)
            } else if reservesHintSpace {
                Text(" ")
                    .font(.caption)
                    .accessibilityHidden(true)
            }
        }
    }
}

#Preview {
    VStack(spacing: PMFSpacing.l) {
        PMFField(label: "Name") {
            TextField("Name", text: .constant(""), prompt: Text("Optional"))
        }
        PMFField(label: "Username", hint: "Use 3 to 20 characters.") {
            TextField("Username", text: .constant("ab"))
        }
    }
    .padding()
    .pmfScreenBackground()
}
