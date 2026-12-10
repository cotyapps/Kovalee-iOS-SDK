#if os(iOS) || os(visionOS)
import Foundation
import Testing
@testable import KovaleeSDKUI

struct FeedbackLocalizationTests {
    @Test func founderDefaultsFollowThePresentationLocale() {
        guard #available(iOS 17, *) else { return }
        let copy = KovaleeUI.Configuration().founderFeedbackText
        let french = copy.localized(in: Locale(identifier: "fr"))
        let japanese = copy.localized(in: Locale(identifier: "ja"))

        #expect(french.cta == "Continuer")
        #expect(japanese.cta == "続ける")
        #expect(french.title == "Aidez-moi à améliorer l’app")
        #expect(!french.introText.isEmpty && french.introText != japanese.introText)
        #expect(!japanese.introText.isEmpty)
        #expect(french.successText == "Merci pour votre avis !")
        #expect(japanese.successText == "ご意見ありがとうございます！")
    }

    @Test func formAndSurveyActionsFollowThePresentationLocale() {
        guard #available(iOS 17, *) else { return }
        let french = Locale(identifier: "fr")
        let japanese = Locale(identifier: "ja")

        #expect(LocalizedStrings.submitButton.resolved(in: french) == "Envoyer")
        #expect(LocalizedStrings.submitButton.resolved(in: japanese) == "送信")
        #expect(LocalizedStrings.featuresChoicesButton.resolved(in: french) == "Suivant")
        #expect(LocalizedStrings.featuresChoicesButton.resolved(in: japanese) == "次へ")
        #expect(LocalizedStrings.errorRetryButton.resolved(in: french) == "Réessayer")
        #expect(LocalizedStrings.closeButton.resolved(in: japanese) == "閉じる")
    }

    @Test func partialFounderCopyKeepsOverridesAndLocalizesOmittedTitle() {
        guard #available(iOS 17, *) else { return }
        let copy = FeedbackText(cta: "Go", introText: "Tell me more", imageName: "photo", successText: "")
            .localized(in: Locale(identifier: "ja"))

        #expect(copy.title == "アプリの改善にご協力ください")
        #expect(copy.cta == "Go")
        #expect(copy.introText == "Tell me more")
        #expect(copy.successText.isEmpty)
    }

    @Test func countryMenuSortsByDisplayedNameAndPreservesEnglishNames() {
        guard #available(iOS 17, *) else { return }
        let german = Country.localizedCountries(in: Locale(identifier: "de"))
        let sample = german.filter { ["AT", "DE", "DK", "EE", "NO", "PL"].contains($0.code) }
        #expect(sample.map(\.code) == ["DK", "DE", "EE", "NO", "AT", "PL"])
        let english = Country.localizedCountries(in: Locale(identifier: "en-GB"))
        #expect(english.count == Country.supportedCountries.count)
        #expect(english.allSatisfy { $0.name == Country.country(using: $0.code)?.name })
    }
}
#endif
