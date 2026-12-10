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
    public var onChoicesButtonTapped: (@Sendable () -> Void)?
    public var onNotesActionTapped: (@Sendable () -> Void)?

    public init(
        style: KovaleeUIStyle = .default,
        text: FeatureFeedbackText,
        appIcon: Image,
        choices: [String],
        metadata: FeedbackMetadata,
        onChoicesButtonTapped: (@Sendable () -> Void)? = nil,
        onNotesActionTapped: (@Sendable () -> Void)? = nil
    ) {
        self.style = style
        self.text = text
        self.appIcon = appIcon
        self.choices = choices
        self.metadata = metadata
        self.onChoicesButtonTapped = onChoicesButtonTapped
        self.onNotesActionTapped = onNotesActionTapped
    }
}
#endif
