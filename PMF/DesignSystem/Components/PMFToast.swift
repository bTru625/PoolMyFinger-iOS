//
//  PMFToast.swift
//  PMF
//
//  A short message that floats at the top of the screen for a few seconds: a confirmation
//  ("Password changed.") or a problem with what the user just tried ("That password is too
//  easy to guess."). It floats over the content, so nothing on the screen moves.
//

import SwiftUI

/// What a toast says, and whether it's good news or a problem.
struct PMFToastMessage: Equatable, Sendable {
    enum Style: Sendable { case success, error }

    var text: String
    var style: Style

    static func success(_ text: String) -> Self { Self(text: text, style: .success) }
    static func error(_ text: String) -> Self { Self(text: text, style: .error) }

    /// Problems stay up a little longer, so there's time to read what to fix.
    var duration: Duration { style == .error ? .seconds(5) : .seconds(3.5) }
}

extension View {
    /// Shows `message` as a toast at the top, then clears it. Tapping the toast dismisses
    /// it early. VoiceOver reads it out when it appears.
    func pmfToast(_ message: Binding<PMFToastMessage?>) -> some View {
        modifier(PMFToastModifier(message: message))
    }
}

private struct PMFToastModifier: ViewModifier {
    @Binding var message: PMFToastMessage?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let message {
                    PMFToast(message: message)
                        .padding(.horizontal, PMFSpacing.l)
                        .padding(.top, PMFSpacing.s)
                        .onTapGesture { self.message = nil }
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.35), value: message)
            // Restarts the timer for each new message.
            .task(id: message) {
                guard let shown = message else { return }
                AccessibilityNotification.Announcement(shown.text).post()
                try? await Task.sleep(for: shown.duration)
                if message == shown { message = nil }
            }
    }
}

/// The toast itself: an icon and the text on glass.
struct PMFToast: View {
    let message: PMFToastMessage

    var body: some View {
        HStack(spacing: PMFSpacing.s) {
            Image(systemName: message.style == .error
                  ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(message.style == .error ? PMFColor.accent : PMFColor.primary)
                .accessibilityHidden(true)
            Text(message.text)
                .font(PMFFont.secondary)
                .foregroundStyle(PMFColor.text)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.vertical, PMFSpacing.m)
        .pmfGlass(in: RoundedRectangle(cornerRadius: PMFRadius.button, style: .continuous),
                  interactive: false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}

#Preview {
    @Previewable @State var message: PMFToastMessage? = .success("Password changed. Other devices were logged out.")
    VStack(spacing: PMFSpacing.l) {
        Button("Success") { message = .success("Password changed.") }
        Button("Error") { message = .error("That password is too easy to guess. Try a longer one.") }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .pmfScreenBackground()
    .pmfToast($message)
}
