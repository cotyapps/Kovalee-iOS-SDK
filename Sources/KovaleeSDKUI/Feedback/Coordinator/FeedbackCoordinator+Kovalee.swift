#if os(iOS) || os(visionOS)
import KovaleePurchases
import KovaleeSDK
import SwiftUI

@available(iOS 17, *)
public extension FeedbackMetadata {
    /// Builds feedback metadata from the live Kovalee SDK state — RevenueCat user id,
    /// Amplitude user id, and premium status — so hosts don't hand-wire it.
    @MainActor static func fromKovalee() async -> FeedbackMetadata {
        let isPremium = (try? await Kovalee.isUserPremium()) ?? false
        return FeedbackMetadata(
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            rcUserId: Kovalee.revenueCatUserId(),
            amplitudeUserId: Kovalee.getAmplitudeUserId() ?? "",
            subscriptionStatus: isPremium ? "premium" : "free"
        )
    }
}

@available(iOS 17, *)
public extension FeedbackCoordinator {
    /// Presents the founder (free-form) feedback flow using ``KovaleeUI/configuration``.
    @MainActor func showFounder(showBackButton: Bool = true) {
        Task { @MainActor in
            let metadata = await FeedbackMetadata.fromKovalee()
            showFounder(
                UserFeedbackConfiguration(
                    feedbackText: KovaleeUI.configuration.founderFeedbackText,
                    feedbackStyle: KovaleeUI.configuration.style,
                    feedbackMetadata: metadata
                ),
                showBackButton: showBackButton
            )
        }
    }

    /// Presents the multi-choice feature survey using ``KovaleeUI/configuration``.
    ///
    /// - Parameters:
    ///   - onChoicesSubmitted: called when the user validates the choices step, with the
    ///     choices they selected.
    ///   - onNotesActionTapped: called when the user sends the notes step.
    // Disfavored so a call with a single unlabeled trailing closure keeps resolving to
    // the deprecated overload, as it did before, instead of being ambiguous in Swift 5.
    @_disfavoredOverload
    @MainActor func showFeatures(
        onChoicesSubmitted: (@Sendable ([String]) -> Void)? = nil,
        onNotesActionTapped: (@Sendable () -> Void)? = nil
    ) {
        presentFeatures(
            onChoicesSubmitted: onChoicesSubmitted,
            legacyOnChoicesButtonTapped: nil,
            onNotesActionTapped: onNotesActionTapped
        )
    }

    @available(*, deprecated, message: "Use onChoicesSubmitted, which receives the selected choices.")
    @MainActor func showFeatures(
        onChoicesButtonTapped: (@Sendable () -> Void)?,
        onNotesActionTapped: (@Sendable () -> Void)? = nil
    ) {
        presentFeatures(
            onChoicesSubmitted: nil,
            legacyOnChoicesButtonTapped: onChoicesButtonTapped,
            onNotesActionTapped: onNotesActionTapped
        )
    }
}

@available(iOS 17, *)
private extension FeedbackCoordinator {
    @MainActor func presentFeatures(
        onChoicesSubmitted: (@Sendable ([String]) -> Void)?,
        legacyOnChoicesButtonTapped: (@Sendable () -> Void)?,
        onNotesActionTapped: (@Sendable () -> Void)?
    ) {
        Task { @MainActor in
            let metadata = await FeedbackMetadata.fromKovalee()
            guard let featureFeedbackText = KovaleeUI.configuration.featureFeedbackText else {
                assertionFailure("""
                    KovaleeUI.configuration.featureFeedbackText must be set before calling showFeatures().
                    Set it once at app launch, e.g.:
                    KovaleeUI.configuration.featureFeedbackText = FeatureFeedbackText(
                        choicesTitle: "What do you want next?",
                        choicesSubtitle: "Help us shape the app.",
                        notesTitle: "Anything Else?",
                        notesSubtitle: "Share any other thoughts.",
                        notesPlaceholder: "Type here…",
                        confirmationTitle: "Feedback Received",
                        confirmationMessage: "Thanks for your input."
                    )
                    """)
                return
            }
            var configuration = FeatureFeedbackConfiguration(
                style: KovaleeUI.configuration.style,
                text: featureFeedbackText,
                appIcon: KovaleeUI.configuration.appIcon,
                choices: KovaleeUI.configuration.feedbackChoices,
                metadata: metadata,
                onChoicesSubmitted: onChoicesSubmitted,
                onNotesActionTapped: onNotesActionTapped
            )
            configuration.legacyOnChoicesButtonTapped = legacyOnChoicesButtonTapped
            showFeatures(configuration)
        }
    }
}
#endif
