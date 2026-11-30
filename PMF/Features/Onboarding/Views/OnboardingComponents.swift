//
//  OnboardingComponents.swift
//  PMF
//
//  Building blocks shared by the three onboarding pages.
//

import SwiftUI

/// One page: big title (and an optional line under it), the content scrolling, and the buttons
/// pinned at the bottom (above the keyboard when it is up).
struct OnboardingPage<Content: View, Actions: View>: View {
    let title: String
    var subtitle: String?
    let content: Content
    let actions: Actions

    init(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PMFSpacing.xl) {
                    VStack(alignment: .leading, spacing: PMFSpacing.s) {
                        Text(title)
                            .font(PMFFont.screenTitle)
                            .foregroundStyle(PMFColor.text)
                            .accessibilityAddTraits(.isHeader)
                        if let subtitle {
                            Text(subtitle)
                                .font(PMFFont.body)
                                .foregroundStyle(PMFColor.textSecondary)
                        }
                    }
                    content
                }
                .padding(.horizontal, PMFSpacing.l)
                .padding(.top, PMFSpacing.l)
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: PMFSpacing.m) {
                actions
            }
            .padding(.horizontal, PMFSpacing.l)
            .padding(.vertical, PMFSpacing.l)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

/// The top bar: Back on the left (not on the first page) and the progress in the middle.
struct OnboardingHeader: View {
    let step: OnboardingStep
    let canGoBack: Bool
    let onBack: () -> Void

    var body: some View {
        ZStack {
            OnboardingProgressView(step: step)
            HStack {
                if step.previous != nil {
                    PMFGlassIconButton(systemName: "chevron.left", action: onBack)
                        .disabled(!canGoBack)
                        .opacity(canGoBack ? 1 : 0.5)
                        .accessibilityLabel("Back")
                }
                Spacer()
            }
        }
        .padding(.horizontal, PMFSpacing.l)
        .padding(.top, PMFSpacing.s)
        .frame(height: 56)
    }
}

/// Three bars, one per page: the pages reached so far are filled and the current one is the
/// longest, with "Step 2 of 3" under them so the count never needs working out.
struct OnboardingProgressView: View {
    let step: OnboardingStep
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: PMFSpacing.xs) {
            HStack(spacing: PMFSpacing.xs) {
                ForEach(OnboardingStep.allCases, id: \.self) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? PMFColor.primary : PMFColor.tint)
                        .frame(width: item == step ? 32 : 16, height: 6)
                }
            }
            Text("Step \(step.number) of \(OnboardingStep.count)")
                .font(PMFFont.eyebrow)
                .foregroundStyle(PMFColor.textSecondary)
        }
        .animation(reduceMotion ? nil : .snappy, value: step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step.number) of \(OnboardingStep.count)")
    }
}

#Preview("Progress") {
    VStack(spacing: PMFSpacing.xl) {
        ForEach(OnboardingStep.allCases, id: \.self) { step in
            OnboardingHeader(step: step, canGoBack: true) {}
        }
    }
    .pmfScreenBackground()
}
