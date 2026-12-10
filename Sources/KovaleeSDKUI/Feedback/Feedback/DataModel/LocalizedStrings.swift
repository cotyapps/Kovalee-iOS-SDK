#if os(iOS) || os(visionOS)
import Foundation

// MARK: - Localized Strings Helper
@available(iOS 17, *)
public enum LocalizedStrings {

    // MARK: - Intro View
    static let feedbackIntroTitle = LocalizedStringResource("feedback.intro.title", defaultValue: "Help me improve the app", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let feedbackIntroButton = LocalizedStringResource("feedback.intro.button", defaultValue: "Continue", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let feedbackIntroBody = LocalizedStringResource("feedback.intro.body", defaultValue: "What’s working well? What could I improve?", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let feedbackSuccessMessage = LocalizedStringResource("feedback.success.message", defaultValue: "Thanks for your feedback!", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))

    // MARK: - Form View
    static let feedbackTitle = LocalizedStringResource("feedback.title", defaultValue: "Provide feedback", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))

    // MARK: - Form Fields
    static let emailTitle = LocalizedStringResource("feedback.email.title", defaultValue: "Email address", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let emailPlaceholder = LocalizedStringResource("feedback.email.placeholder", defaultValue: "your@email.com", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let phoneTitle = LocalizedStringResource("feedback.phone.title", defaultValue: "Phone number (Optional)", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let phonePlaceholder = LocalizedStringResource("feedback.phone.placeholder", defaultValue: "Number without country code", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let messageTitle = LocalizedStringResource("feedback.message.title", defaultValue: "Your feedback", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let messagePlaceholder = LocalizedStringResource("feedback.message.placeholder", defaultValue: "Write your feedback...", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))

    // MARK: - Actions
    static let closeButton = LocalizedStringResource("feedback.close.button", defaultValue: "Close", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let submitButton = LocalizedStringResource("feedback.submit.button", defaultValue: "Submit", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let sendingMessage = LocalizedStringResource("feedback.sending.message", defaultValue: "Sending feedback...", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))

    // MARK: - Success
    static let successTitle = LocalizedStringResource("feedback.success.title", defaultValue: "Feedback received!", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let successButton = LocalizedStringResource("feedback.success.button", defaultValue: "OK", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))

    // MARK: - Error
    static let errorTitle = LocalizedStringResource("feedback.error.title", defaultValue: "Couldn't send feedback", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let errorMessage = LocalizedStringResource("feedback.error.message", defaultValue: "Something went wrong. Please check your connection and try again.", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let errorRetryButton = LocalizedStringResource("feedback.error.retry", defaultValue: "Try again", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let errorCancelButton = LocalizedStringResource("feedback.error.cancel", defaultValue: "Cancel", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))

    // MARK: - Features survey
    static let featuresChoicesButton = LocalizedStringResource("feedback.features.choices.button", defaultValue: "Next", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let featuresNotesFieldLabel = LocalizedStringResource("feedback.features.notes.fieldLabel", defaultValue: "Your feedback", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let featuresNotesButton = LocalizedStringResource("feedback.features.notes.button", defaultValue: "Send", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    static let featuresConfirmationButton = LocalizedStringResource("feedback.features.confirmation.button", defaultValue: "Close", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
}

@available(iOS 17, *)
extension LocalizedStringResource {
    func resolved(in locale: Locale) -> String {
        var resource = self
        resource.locale = locale
        return String(localized: resource)
    }
}
#endif
