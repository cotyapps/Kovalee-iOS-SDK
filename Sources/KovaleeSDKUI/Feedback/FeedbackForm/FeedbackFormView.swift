#if os(iOS) || os(visionOS)
import SwiftUI

@available(iOS 17, *)
public struct FeedbackFormView: View {
    @Environment(\.locale) private var locale
    private let buttonCornerRadius: CGFloat
    @State private var viewModel: FeedbackFormViewModel

    public init(
        primaryColor: Color,
        secondaryColor: Color,
        backgroundColor: Color,
        secondaryBackgroundColor: Color,
        ctaColor: Color,
        selectedColor: Color,
        unselectedColor: Color,
        buttonCornerRadius: CGFloat = 16,
        initialStepIndex: Int = 0,
        appIcon: Image,
        choices: [String],
        choicesTitle: String,
        choicesSubtitle: String,
        notesTitle: String,
        notesSubtitle: String,
        notesPlaceholder: String,
        confirmationTitle: String,
        confirmationMessage: String,
        feedbackMetadata: FeedbackMetadata,
        onComplete: @escaping () -> Void,
        onChoicesButtonTapped: (() -> Void)? = nil,
        onNotesActionTapped: (() -> Void)? = nil
    ) {
        self.init(
            primaryColor: primaryColor,
            secondaryColor: secondaryColor,
            backgroundColor: backgroundColor,
            secondaryBackgroundColor: secondaryBackgroundColor,
            ctaColor: ctaColor,
            selectedColor: selectedColor,
            unselectedColor: unselectedColor,
            buttonCornerRadius: buttonCornerRadius,
            initialStepIndex: initialStepIndex,
            appIcon: appIcon,
            choices: choices,
            text: FeatureFeedbackText(
                choicesTitle: choicesTitle,
                choicesSubtitle: choicesSubtitle,
                notesTitle: notesTitle,
                notesSubtitle: notesSubtitle,
                notesPlaceholder: notesPlaceholder,
                confirmationTitle: confirmationTitle,
                confirmationMessage: confirmationMessage
            ),
            feedbackMetadata: feedbackMetadata,
            onComplete: onComplete,
            onChoicesButtonTapped: onChoicesButtonTapped,
            onNotesActionTapped: onNotesActionTapped
        )
    }

    public init(
        primaryColor: Color,
        secondaryColor: Color,
        backgroundColor: Color,
        secondaryBackgroundColor: Color,
        ctaColor: Color,
        selectedColor: Color,
        unselectedColor: Color,
        buttonCornerRadius: CGFloat = 16,
        initialStepIndex: Int = 0,
        appIcon: Image,
        choices: [String],
        text: FeatureFeedbackText,
        feedbackMetadata: FeedbackMetadata,
        onComplete: @escaping () -> Void,
        onChoicesButtonTapped: (() -> Void)? = nil,
        onNotesActionTapped: (() -> Void)? = nil
    ) {
        self.buttonCornerRadius = buttonCornerRadius
        let model = FeedbackFormViewModel(
            primaryColor: primaryColor,
            secondaryColor: secondaryColor,
            backgroundColor: backgroundColor,
            secondaryBackgroundColor: secondaryBackgroundColor,
            ctaColor: ctaColor,
            selectedColor: selectedColor,
            unselectedColor: unselectedColor,
            appIcon: appIcon,
            choices: choices,
            text: text,
            feedbackMetadata: feedbackMetadata,
            onComplete: onComplete,
            onChoicesButtonTapped: onChoicesButtonTapped,
            onNotesActionTapped: onNotesActionTapped
        )
        switch initialStepIndex {
        case 1: model.currentStep = .notes
        case 2: model.currentStep = .confirmation
        default: break
        }
        self._viewModel = State(initialValue: model)
    }

    public var body: some View {
        NavigationStack {
            Group {
                switch viewModel.currentStep {
                case .choices:
                    FeedbackChoicesView(
                        title: viewModel.text.choicesTitle,
                        subtitle: viewModel.text.choicesSubtitle,
                        choices: viewModel.choices,
                        titleColor: viewModel.primaryColor,
                        subtitleColor: viewModel.secondaryColor,
                        background: viewModel.backgroundColor,
                        cardBackground: viewModel.secondaryBackgroundColor,
                        ctaColor: viewModel.ctaColor,
                        selectedBackground: viewModel.ctaColor.opacity(0.06),
                        selectedText: viewModel.selectedColor,
                        unselectedText: viewModel.unselectedColor,
                        titleFont: .system(size: 30, weight: .bold),
                        subtitleFont: .system(size: 16, weight: .regular),
                        buttonFont: .headline.bold(),
                        buttonTitle: viewModel.text.nextButtonLabel ?? LocalizedStrings.featuresChoicesButton.resolved(in: locale),
                        buttonCornerRadius: buttonCornerRadius,
                        onSubmit: { selected in
                            viewModel.selectedChoices = Set(selected)
                            viewModel.onChoicesButtonTapped?()
                            viewModel.nextStep()
                        }
                    )
                case .notes:
                    FeedbackNotesView()
                case .confirmation:
                    FeedbackConfirmationView()
                }
            }
            .navigationBarBackButtonHidden(true)
            .animation(.easeInOut, value: viewModel.currentStep)
            .environment(viewModel)
        }
    }
}
#endif
