import Foundation
import KovaleeFramework
import KovaleeSDK

#if canImport(FirebaseCore)
    import FirebaseCore
#endif
#if canImport(FirebaseRemoteConfig)
    import FirebaseRemoteConfig
#endif
#if canImport(FirebaseAnalytics)
    import FirebaseAnalytics
#endif

actor FirebaseWrapperImpl: RemoteConfigurationManager, Manager {
    // Concurrent callers (e.g. abTestValue() racing with fetchCurrentOffering(),
    // which itself calls abTestValue() internally) would otherwise issue overlapping
    // RemoteConfig.fetchAndActivate() requests; Firebase cancels the in-flight one
    // and the losing call resolves with nil. We coalesce overlapping fetches into a
    // single shared Task so concurrent callers all observe the same outcome.
    private var inFlightFetch: InFlightFetch?
    private var fetchGeneration: Int = 0
    private var lastFinishedFetch: FinishedFetch?

    // A caller that gets an empty value retries shortly after (the framework's
    // abTestValue waits 300 ms). A fetch started this soon after the previous one
    // ended is treated as that retry and shares the previous deadline.
    private static let retryWindow: TimeInterval = 1

    // Timeout the app asked for with setFetchTimeout. Firebase's own `fetchTimeout`
    // only bounds the Remote Config HTTP request: the Installations token it needs
    // first, and a caller retrying after an empty result, are not covered. So the
    // same value is also used as one deadline for everything that waits on a fetch.
    // `nil` (never set) keeps the historical behaviour: wait for Firebase.
    private nonisolated let fetchTimeout = LockedValue<Double?>(nil)

    // Caches the launch override after the first read so repeat calls to
    // value(forKey:) within the same launch return the same value, even after
    // AbTestOverride.consume() has cleared the persisted entry.
    private var cachedAbTestOverride: String?

    init(keys: KovaleeKeys.Firebase) {
        if !keys.configuredInApp {
            #if canImport(FirebaseCore)
                FirebaseApp.configure()
            #endif
        }

        // Firebase is now configured (either above, or by the host app when
        // `configuredInApp`). Signal listeners — e.g. RevenueCat attribution — that
        // the Firebase app-instance ID is readable, so it can be forwarded to
        // RevenueCat before any purchase rather than only after the first
        // CustomerInfo update.
        NotificationCenter.default.post(name: .kovaleeFirebaseConfigured, object: nil)
    }

    nonisolated func setFetchTimeout(_ timeout: Double) {
        #if canImport(FirebaseRemoteConfig)
            // Firebase silently replaces a timeout of zero or less with its 60 s default.
            guard timeout.isFinite, timeout > 0 else {
                KLogger.error("❌ Ignoring Remote Config fetch timeout \(timeout): it must be a positive number of seconds")
                return
            }

            // `configSettings` returns a fresh copy on every read, so mutating it in
            // place is silently dropped. The copy has to be assigned back.
            let remoteConfig = RemoteConfig.remoteConfig()
            let settings = remoteConfig.configSettings
            settings.fetchTimeout = timeout
            remoteConfig.configSettings = settings

            fetchTimeout.set(timeout)
        #endif
    }

    nonisolated func setDataCollectionEnabled(_ enabled: Bool) {
        #if canImport(FirebaseAnalytics)
            Analytics.setAnalyticsCollectionEnabled(enabled)
        #endif
    }

    /// Firebase Advanced Consent Mode: updates the advertising consent types once the ATT
    /// decision is known. Analytics collection stays on (so ODM keeps capturing de-identified
    /// signals at launch); only the ad-related consents move. `analytics_storage` is left at the
    /// app's Info.plist default (GOOGLE_ANALYTICS_DEFAULT_ALLOW_ANALYTICS_STORAGE).
    nonisolated func setAdvertisingConsentGranted(_ granted: Bool) {
        #if canImport(FirebaseAnalytics)
            let status: ConsentStatus = granted ? .granted : .denied
            Analytics.setConsent([
                .adStorage: status,
                .adUserData: status,
                .adPersonalization: status,
            ])
        #endif
    }

    nonisolated func setDefaultValues(_ values: [String: Any]) {
        #if canImport(FirebaseRemoteConfig)
            RemoteConfig.remoteConfig().setDefaults(values as? [String: NSObject])
        #endif
    }

    func fetchAndActivateRemoteConfig() async {
        #if canImport(FirebaseRemoteConfig)
            let fetch = inFlightFetch ?? startFetch()

            guard let timeout = fetchTimeout.get() else {
                await fetch.task.value
                return
            }

            // The deadline is counted from `deadlineStart`, not from this call. A caller
            // that retries after the deadline returns at once instead of waiting a
            // second full timeout, whether the first fetch is still running or has ended.
            let remaining = timeout - (ProcessInfo.processInfo.systemUptime - fetch.deadlineStart)
            guard remaining > 0 else {
                KLogger.debug("🛰️ Remote config fetch still running past its \(timeout)s deadline, not waiting")
                return
            }
            if await !Self.wait(for: fetch.task, atMost: remaining) {
                KLogger.error("❌ Remote config fetch exceeded \(timeout)s, continuing without it. It keeps running in the background")
            }
        #endif
    }

    private struct InFlightFetch {
        let task: Task<Void, Never>
        let deadlineStart: TimeInterval
    }

    private struct FinishedFetch {
        let deadlineStart: TimeInterval
        let finishedAt: TimeInterval
    }

    #if canImport(FirebaseRemoteConfig)
    private func startFetch() -> InFlightFetch {
        fetchGeneration += 1
        let generation = fetchGeneration
        let task = Task { [weak self] in
            await Self.performFetchAndActivate()
            await self?.fetchFinished(generation: generation)
        }
        let fetch = InFlightFetch(task: task, deadlineStart: deadlineStart(now: ProcessInfo.processInfo.systemUptime))
        inFlightFetch = fetch
        return fetch
    }

    /// A retry keeps the deadline of the fetch it follows; anything else starts a new one.
    private func deadlineStart(now: TimeInterval) -> TimeInterval {
        guard
            let timeout = fetchTimeout.get(),
            let last = lastFinishedFetch,
            now - last.finishedAt < Self.retryWindow,
            // Bounds the chain, so callers polling in a loop get a fresh deadline again.
            now < last.deadlineStart + timeout + Self.retryWindow
        else {
            return now
        }
        return last.deadlineStart
    }

    // The fetch can outlive every caller that waited on it, so it clears itself.
    private func fetchFinished(generation: Int) {
        guard generation == fetchGeneration, let fetch = inFlightFetch else { return }
        lastFinishedFetch = FinishedFetch(
            deadlineStart: fetch.deadlineStart,
            finishedAt: ProcessInfo.processInfo.systemUptime
        )
        inFlightFetch = nil
    }

    private static let longestWait: TimeInterval = 24 * 60 * 60

    /// Waits for `task`, but no longer than `seconds`. The task is never cancelled.
    /// - Returns: `true` when the task finished in time.
    private static func wait(for task: Task<Void, Never>, atMost seconds: TimeInterval) async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let once = ResumeOnce(continuation)
            let timer = Task {
                // Capped so a huge but finite timeout can't overflow the UInt64 conversion.
                let nanoseconds = UInt64(min(seconds, Self.longestWait) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanoseconds)
                once.resume(returning: false)
            }
            Task {
                await task.value
                once.resume(returning: true)
                timer.cancel()
            }
        }
    }
    #endif

    #if canImport(FirebaseRemoteConfig)
    private static func performFetchAndActivate() async {
        do {
            let remoteConfig = RemoteConfig.remoteConfig()
            try await remoteConfig.ensureInitialized()

            let activated = try await remoteConfig.fetchAndActivate()
            KLogger.debug("🛰️ Remote config activated: \(activated)")
            // Note: `.error` can be returned when the most recently fetched config
            // is already activated by the host app (see firebase-ios-sdk#3586). In
            // that case the values remain readable via `configValue(forKey:)`, so
            // we don't treat this status as fatal.

            let keys = remoteConfig.allKeys(from: RemoteConfigSource.remote)
            KLogger.debug("🛰️ Found remote config keys: [\(keys.joined(separator: ","))]")
        } catch {
            KLogger.error("❌ Got an error fetching remote values \(error)")
        }
    }
    #endif

    func value(forKey key: String) async throws -> Data {
        #if canImport(FirebaseRemoteConfig)
            // Launch-override interception: when the debug panel has queued a one-shot
            // override for the AB test key, return it here instead of fetching from
            // RemoteConfig. The binary stores whatever this method returns as the
            // "fetched" value, so the override persists across launches without
            // racing the binary's own setAbTestValue gate.
            if key == Kovalee.abTestKey {
                if let cached = cachedAbTestOverride {
                    KLogger.debug("🧪 [value(forKey:)] returning cached AB test override: \(cached)")
                    return Data(cached.utf8)
                }
                if let override = AbTestOverride.consume() {
                    cachedAbTestOverride = override
                    KLogger.debug("🧪 [value(forKey:)] consuming AB test override: \(override)")
                    return Data(override.utf8)
                }
            }

            KLogger.debug("🛰️ [value(forKey:)] fetching \(key) from Firebase")
            await fetchAndActivateRemoteConfig()
            KLogger.debug("🛰️ initialization complete")

            let data = RemoteConfig.remoteConfig().configValue(forKey: key).dataValue
            let asString = String(data: data, encoding: .utf8) ?? "<binary>"
            KLogger.debug("🛰️ [value(forKey:)] Firebase returned \(key) = \(asString)")
            return data
        #else
            return Data()
        #endif
    }
}

/// This class provides a wrapper for Remote Config parameter values, with methods to get parameter
/// values as different data types.
public class RemoteConfigValue {
    /// Gets the value as a string.
    public var value: String?

    /// Gets the value as a Data object.
    public var dataValue: Data

    /// Gets the value as a number value.
    public var numberValue: Double? {
        guard let value else {
            return nil
        }
        return Double(value)
    }

    /// Gets the value as a boolean.
    public var boolValue: Bool? {
        guard let value else {
            return nil
        }

        return value.boolValue
    }

    init(data: Data) {
        value = String(data: data, encoding: .utf8)
        dataValue = data
    }

    #if canImport(FirebaseRemoteConfig)
        init(config: FirebaseRemoteConfig.RemoteConfigValue) {
            value = String(data: config.dataValue, encoding: .utf8)
            dataValue = config.dataValue
        }
    #endif
}

extension String {
    var boolValue: Bool {
        return (self as NSString).boolValue
    }
}

/// A value guarded by a lock, for state shared with `nonisolated` entry points.
private final class LockedValue<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func get() -> Value {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ newValue: Value) {
        lock.lock()
        defer { lock.unlock() }
        value = newValue
    }
}

/// Resumes a continuation exactly once, whichever of several racing tasks gets there first.
private final class ResumeOnce<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Never>?

    init(_ continuation: CheckedContinuation<Value, Never>) {
        self.continuation = continuation
    }

    func resume(returning value: Value) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(returning: value)
    }
}
