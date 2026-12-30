import Foundation
import KovaleeFramework

/// A type that describes how to configure ``Kovalee``
public struct Configuration {
    /// The type of environment
    ///
    /// ### Environment
    ///
    /// - ``development``
    /// - ``production``
    /// - ``test``
    public enum Environment: String {
        case development
        case production

        /// this should only be used for testing purposes
        case test
    }

    /// Configuration environment type
    public var environment: Environment
    /// Configuration log level
    public var logLevel: KovaleeFramework.LogLevel
    public var keysFileUrl: URL?
    public var alreadyIntegrated: Bool
    public var enableExperimentalFeature: Bool
    public var enableAmplitudeInDevelopment: Bool = false
    public var enableAmplitudeSessionReplay: Bool = false
    /// The app's own identifier for the current user, when it already has one at launch.
    ///
    /// When set, Amplitude and RevenueCat start with this identifier instead of one read from
    /// their own storage. This keeps the same user on a launch where that storage cannot be read,
    /// such as a background launch before the device has been unlocked.
    ///
    /// Pass the identifier the app already uses with ``Kovalee/setAmplitudeUserId(userId:)`` and
    /// ``Kovalee/setRevenueCatUserId(userId:)``, and read it from storage that is available at any
    /// time (a file written without file protection). RevenueCat does not link an identifier given
    /// here to an earlier anonymous customer, so keep calling ``Kovalee/setRevenueCatUserId(userId:)``
    /// the first time a user gets an identifier.
    public var userId: String?

    /// Creates a configuration with environment, keys file name, and log level.
    ///
    /// Keys file name is set to a default value of KovaleeKeys
    ///
    /// - Parameters:
    ///   - environment: The environment type
    ///   - keysFileName: The file name for the keys
    ///   - logLevel: The configuration log levels
    ///   - experimentalFeatureEnabled: enable any new experimental feature
    ///   - enableAmplitudeInDevelopment: enable Amplitude in development environment (default is false)
    ///   - enableAmplitudeSessionReplay: enable Amplitude Session Replay plugin (default is false)
    ///   - userId: the app's own identifier for the current user, see ``userId`` (default is nil)
    public init(
        environment: Environment,
        keysFileName: String = KovaleeConstants.keysFileName,
        logLevel: KovaleeFramework.LogLevel = .info,
        alreadyIntegrated: Bool = false,
        enableExperimentalFeature: Bool = false,
        enableAmplitudeInDevelopment: Bool = false,
        enableAmplitudeSessionReplay: Bool = false,
        userId: String? = nil
    ) {
        self.environment = environment
        self.userId = userId
        keysFileUrl = Bundle.main.url(
            forResource: keysFileName,
            withExtension: "json"
        )
        self.logLevel = logLevel
        self.alreadyIntegrated = alreadyIntegrated
        self.enableExperimentalFeature = enableExperimentalFeature
        self.enableAmplitudeInDevelopment = enableAmplitudeInDevelopment
        self.enableAmplitudeSessionReplay = enableAmplitudeSessionReplay
    }

    init(
        environment: Environment,
        fileUrl: URL?,
        logLevel: LogLevel = .info,
        alreadyIntegrated: Bool = false,
        enableExperimentalFeature: Bool = false,
        enableAmplitudeSessionReplay: Bool = false,
        userId: String? = nil
    ) {
        self.environment = environment
        self.userId = userId
        keysFileUrl = fileUrl
        self.logLevel = logLevel
        self.alreadyIntegrated = alreadyIntegrated
        self.enableExperimentalFeature = enableExperimentalFeature
        self.enableAmplitudeSessionReplay = enableAmplitudeSessionReplay
    }
}

extension Configuration {
    /// ``userId`` without surrounding whitespace, or nil when it is missing or blank.
    package var startingUserId: String? {
        guard let trimmed = userId?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

public extension Configuration {
    static func test(keysFileUrl: URL) -> Self {
        Self(environment: .test, fileUrl: keysFileUrl)
    }

    static var preview: Self {
        Self(environment: .test, fileUrl: nil)
    }

    static func currentLogLevel(fromRawValue logLevel: Int) -> LogLevel? {
        LogLevel(rawValue: logLevel)
    }
}
