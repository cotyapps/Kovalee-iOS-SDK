#if os(iOS) || os(visionOS)
import Foundation
import SwiftUI

@available(iOS 17, *)
@MainActor
@Observable
class FeedbackFormViewModel {
    enum Step {
        case choices
        case notes
        case confirmation
    }

    // Step management
    var currentStep: Step = .choices

    // Form data
    var selectedChoices: Set<String> = []
    var notes: String = ""

    // UI properties
    var primaryColor: Color
    var secondaryColor: Color
    var backgroundColor: Color
    var secondaryBackgroundColor: Color
    var selectedColor: Color
    var unselectedColor: Color
    var ctaColor: Color
    var appIcon: Image
    var choices: [String]
    var onComplete: () -> Void

    let text: FeatureFeedbackText
    var feedbackMetadata: FeedbackMetadata
    var onChoicesSubmitted: (([String]) -> Void)?
    var legacyOnChoicesButtonTapped: (() -> Void)?
    var onNotesActionTapped: (() -> Void)?

    init(
        primaryColor: Color,
        secondaryColor: Color,
        backgroundColor: Color,
        secondaryBackgroundColor: Color,
        ctaColor: Color,
        selectedColor: Color,
        unselectedColor: Color,
        appIcon: Image,
        choices: [String],
        text: FeatureFeedbackText,
        feedbackMetadata: FeedbackMetadata,
        onComplete: @escaping () -> Void,
        onChoicesSubmitted: (([String]) -> Void)? = nil,
        legacyOnChoicesButtonTapped: (() -> Void)? = nil,
        onNotesActionTapped: (() -> Void)? = nil
    ) {
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor
        self.backgroundColor = backgroundColor
        self.secondaryBackgroundColor = secondaryBackgroundColor
        self.selectedColor = selectedColor
        self.unselectedColor = unselectedColor
        self.ctaColor = ctaColor
        self.appIcon = appIcon
        self.choices = choices
        self.text = text
        self.feedbackMetadata = feedbackMetadata
        self.onComplete = onComplete
        self.onChoicesSubmitted = onChoicesSubmitted
        self.legacyOnChoicesButtonTapped = legacyOnChoicesButtonTapped
        self.onNotesActionTapped = onNotesActionTapped
    }

    func selectChoice(_ choice: String) {
        if selectedChoices.contains(choice) {
            selectedChoices.remove(choice)
        } else {
            selectedChoices.insert(choice)
        }
    }

    /// Stores the choices the user validated and notifies the host app.
    func submitChoices(_ selected: [String]) {
        selectedChoices = Set(selected)
        // Reported in the order the choices are displayed, so the host gets a stable
        // list. A choice listed twice by the host is still reported once.
        var reported = Set<String>()
        let ordered = choices.filter { selectedChoices.contains($0) && reported.insert($0).inserted }
        onChoicesSubmitted?(ordered)
        legacyOnChoicesButtonTapped?()
        nextStep()
    }

    func nextStep() {
        switch currentStep {
        case .choices:
            currentStep = .notes
        case .notes:
            currentStep = .confirmation
        case .confirmation:
            break
        }
    }

    func reset() {
        currentStep = .choices
        selectedChoices = []
        notes = ""
    }
}
#endif
