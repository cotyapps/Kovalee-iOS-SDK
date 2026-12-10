#if os(iOS) || os(visionOS)
import SwiftUI

@available(iOS 17, *)
struct LoaderOverlay: View {
    @Environment(\.locale) private var locale
    let primaryColor: Color
    let backgroundColor: Color

    var body: some View {
        ZStack {
            backgroundColor.opacity(0.8)
            VStack(spacing: 16) {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: primaryColor))
                    .scaleEffect(1.5)

                Text(LocalizedStrings.sendingMessage.resolved(in: locale))
                    .font(.headline)
                    .foregroundColor(primaryColor)
            }
        }
        .ignoresSafeArea()
    }
}
#endif
