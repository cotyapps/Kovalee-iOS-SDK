import Foundation
import KovaleeSDK
import Testing

/// The user ID an app passes at launch is what Amplitude and RevenueCat start with, so a blank
/// one must never reach them: RevenueCat would treat it as a real customer.
@Suite("Starting user ID")
struct StartingUserIdTests {
    @Test("No ID is passed along when the app gives none")
    func missing() {
        #expect(Configuration(environment: .test).startingUserId == nil)
    }

    @Test("A blank ID counts as no ID", arguments: ["", "   ", "\n\t"])
    func blank(userId: String) {
        #expect(Configuration(environment: .test, userId: userId).startingUserId == nil)
    }

    @Test("An ID is passed along without surrounding whitespace")
    func trimmed() {
        #expect(Configuration(environment: .test, userId: " user-42\n").startingUserId == "user-42")
    }

    @Test("An ID set after creation is used too")
    func setLater() {
        var configuration = Configuration(environment: .test)
        configuration.userId = "user-42"
        #expect(configuration.startingUserId == "user-42")
    }
}
