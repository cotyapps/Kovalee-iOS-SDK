#if os(iOS) || os(visionOS)
import SwiftUI

@available(iOS 17, *)
struct FeedbackConfirmationView: View {
    @Environment(\.locale) private var locale
    @Environment(FeedbackFormViewModel.self) private var viewModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 24) {
                viewModel.appIcon
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 24))

                VStack(spacing: 12) {
                    Text(viewModel.text.confirmationTitle)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(viewModel.primaryColor)

                    Text(viewModel.text.confirmationMessage)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(viewModel.secondaryColor)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 20)

            Spacer()

            Button(action: viewModel.onComplete) {
                Text(viewModel.text.closeButtonLabel ?? LocalizedStrings.featuresConfirmationButton.resolved(in: locale))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(viewModel.ctaColor.isLight ? .black : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(viewModel.ctaColor)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .background(viewModel.backgroundColor)
    }
}
#endif
