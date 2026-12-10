#if os(iOS) || os(visionOS)
import SwiftUI

@available(iOS 17, *)
public struct FeatureFeedbackText: Sendable {
    public var choicesTitle: String
    public var choicesSubtitle: String
    public var notesTitle: String
    public var notesSubtitle: String
    public var notesPlaceholder: String
    public var confirmationTitle: String
    public var confirmationMessage: String
    public var nextButtonLabel: String?
    public var sendButtonLabel: String?
    public var closeButtonLabel: String?
    public var retryButtonLabel: String?
    public var cancelButtonLabel: String?

    public init(
        choicesTitle: String,
        choicesSubtitle: String,
        notesTitle: String,
        notesSubtitle: String,
        notesPlaceholder: String,
        confirmationTitle: String,
        confirmationMessage: String,
        nextButtonLabel: String? = nil,
        sendButtonLabel: String? = nil,
        closeButtonLabel: String? = nil,
        retryButtonLabel: String? = nil,
        cancelButtonLabel: String? = nil
    ) {
        self.choicesTitle = choicesTitle
        self.choicesSubtitle = choicesSubtitle
        self.notesTitle = notesTitle
        self.notesSubtitle = notesSubtitle
        self.notesPlaceholder = notesPlaceholder
        self.confirmationTitle = confirmationTitle
        self.confirmationMessage = confirmationMessage
        self.nextButtonLabel = nextButtonLabel
        self.sendButtonLabel = sendButtonLabel
        self.closeButtonLabel = closeButtonLabel
        self.retryButtonLabel = retryButtonLabel
        self.cancelButtonLabel = cancelButtonLabel
    }
}

@available(iOS 17, *)
public struct FeatureFeedbackConfiguration: Sendable {
    public var style: KovaleeUIStyle
    public var text: FeatureFeedbackText
    public var appIcon: Image
    public var choices: [String]
    public var metadata: FeedbackMetadata
    /// Called when the user validates the choices step, with the choices they
    /// selected, in the order they are listed in ``choices``.
    ///
    /// If the deprecated ``onChoicesButtonTapped`` is also set, both are called.
    public var onChoicesSubmitted: (@Sendable ([String]) -> Void)?
    public var onNotesActionTapped: (@Sendable () -> Void)?

    @available(*, deprecated, message: "Use onChoicesSubmitted, which receives the selected choices.")
    public var onChoicesButtonTapped: (@Sendable () -> Void)? {
        get { legacyOnChoicesButtonTapped }
        set { legacyOnChoicesButtonTapped = newValue }
    }

    // Storage for the deprecated callback, so the SDK can still call it without
    // tripping the deprecation warning itself.
    var legacyOnChoicesButtonTapped: (@Sendable () -> Void)?

    // Disfavored so a call with a single unlabeled trailing closure keeps resolving to
    // the deprecated overload, as it did before, instead of being ambiguous in Swift 5.
    @_disfavoredOverload
    public init(
        style: KovaleeUIStyle = .default,
        text: FeatureFeedbackText,
        appIcon: Image,
        choices: [String],
        metadata: FeedbackMetadata,
        onChoicesSubmitted: (@Sendable ([String]) -> Void)? = nil,
        onNotesActionTapped: (@Sendable () -> Void)? = nil
    ) {
        self.style = style
        self.text = text
        self.appIcon = appIcon
        self.choices = choices
        self.metadata = metadata
        self.onChoicesSubmitted = onChoicesSubmitted
        self.onNotesActionTapped = onNotesActionTapped
    }

    @available(*, deprecated, message: "Use onChoicesSubmitted, which receives the selected choices.")
    public init(
        style: KovaleeUIStyle = .default,
        text: FeatureFeedbackText,
        appIcon: Image,
        choices: [String],
        metadata: FeedbackMetadata,
        onChoicesButtonTapped: (@Sendable () -> Void)?,
        onNotesActionTapped: (@Sendable () -> Void)? = nil
    ) {
        self.init(
            style: style,
            text: text,
            appIcon: appIcon,
            choices: choices,
            metadata: metadata,
            onNotesActionTapped: onNotesActionTapped
        )
        legacyOnChoicesButtonTapped = onChoicesButtonTapped
    }
}
#endif
