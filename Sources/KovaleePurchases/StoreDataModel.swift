import Foundation
import KovaleeFramework
import RevenueCat

// swiftlint:disable file_length
/// Errors thrown by the purchase APIs before a request reaches the store.
public enum KPurchaseError: Error, Sendable {
    /// The Kovalee SDK is not initialized.
    case initializationProblem

    /// RevenueCat is not configured yet.
    case rcNotYetInitialized

    /// The SDK is ready but produced no customer info.
    case customerInfoUnavailable
}

/// A container for the most recent customer info
public final class KCustomerInfo: AbstractCustomerInfo, Encodable {
    /// ``EntitlementInfos`` attached to this customer info.
    public let entitlements: KEntitlementInfos

    /// All *subscription* product identifiers with expiration dates in the future.
    public let activeSubscriptions: Set<String>

    /// All product identifiers purchases by the user regardless of expiration.
    public let allPurchasedProductIdentifiers: Set<String>

    /// Returns the latest expiration date of all products, nil if there are none.
    public let latestExpirationDate: Date?

    /// Returns all the non-subscription purchases a user has made.
    public let nonSubscriptions: [KNonSubscriptionTransaction]

    /// Every subscription record the customer has, keyed by product identifier.
    ///
    /// Unlike ``entitlements``, this is *not* collapsed per entitlement: RevenueCat resolves each
    /// entitlement to a single winning product, so two products granting the same entitlement
    /// surface as one ``KEntitlementInfo``. This dictionary keeps both records, which is what makes
    /// overlapping subscriptions (double billing, or a lifetime alongside a subscription) detectable.
    ///
    /// Ignored test purchases (see ``IgnoredTestPurchases``) are left out, as they are from
    /// ``activeSubscriptions``. An entitlement can still be active and name an ignored product
    /// when another purchase grants it, so its `productIdentifier` may have no record here.
    public let subscriptionsByProductIdentifier: [String: KSubscriptionInfo]

    /// Returns the fetch date of this CustomerInfo.
    public let requestDate: Date

    /// The date this user was first seen in RevenueCat.
    public let firstSeen: Date

    /// The original App User Id recorded for this user.
    public let originalAppUserId: String

    /**
     URL to manage the active subscription of the user.
     * If this user has an active iOS subscription, this will point to the App Store.
     * If the user has an active Play Store subscription it will point there.
     * If there are no active subscriptions it will be null.
     * If there are multiple for different platforms, it will point to the App Store.
     */
    public let managementURL: URL?

    /**
     * Returns the purchase date for the version of the application when the user bought the app.
     * Use this for grandfathering users when migrating to subscriptions.
     */
    public let originalPurchaseDate: Date?

    /// Whether the app is running against the sandbox store environment.
    ///
    /// Sourced from RevenueCat's runtime environment detector — independent of the per-record
    /// `isSandbox` flags on subscriptions and transactions, which describe where each purchase was
    /// originally made. Returns `false` when RevenueCat is not configured (unit tests, previews).
    public var isSandbox: Bool {
        Purchases.isConfigured ? Purchases.shared.isSandbox : false
    }

    public var activeEntitlements: Bool {
        !entitlements.active.isEmpty
    }

    public var isInTrialPeriod: Bool {
        entitlements.active.contains { $0.value.periodType == .trial }
    }

    public var nonSubscriptionProductIds: [String] {
        nonSubscriptions.map(\.productIdentifier)
    }

    /// Debug and TestFlight builds leave ignored test purchases out (see
    /// ``IgnoredTestPurchases``) of the entitlements, active subscriptions,
    /// per-product subscription records, non-subscription purchases, purchased
    /// product ids and latest expiration date.
    /// Production purchases are never left out.
    init(
        info: RevenueCat.CustomerInfo,
        ignoring ignoredProductIDs: Set<String> = IgnoredTestPurchases.productIDs
    ) {
        entitlements = KEntitlementInfos(entitlements: info.entitlements) {
            IgnoredTestPurchases.ignores($0, in: info, ignoring: ignoredProductIDs)
        }
        activeSubscriptions = info.activeSubscriptions.filter {
            !IgnoredTestPurchases.ignoresSubscription($0, in: info, ignoring: ignoredProductIDs)
        }
        allPurchasedProductIdentifiers = info.allPurchasedProductIdentifiers.filter {
            !IgnoredTestPurchases.ignoresProduct($0, in: info, ignoring: ignoredProductIDs)
        }
        let subscriptions = Array(info.subscriptionsByProductIdentifier.values)
        let keptSubscriptions = subscriptions.filter {
            !IgnoredTestPurchases.ignores($0, ignoring: ignoredProductIDs)
        }
        latestExpirationDate = keptSubscriptions.count == subscriptions.count
            ? info.latestExpirationDate
            : keptSubscriptions.compactMap(\.expiresDate).max()
        nonSubscriptions = info.nonSubscriptions
            .filter { !IgnoredTestPurchases.ignores($0, ignoring: ignoredProductIDs) }
            .map { KNonSubscriptionTransaction(transaction: $0) }
        subscriptionsByProductIdentifier = info.subscriptionsByProductIdentifier
            .filter { !IgnoredTestPurchases.ignores($0.value, ignoring: ignoredProductIDs) }
            .mapValues { KSubscriptionInfo(info: $0) }
        requestDate = info.requestDate
        firstSeen = info.firstSeen
        originalAppUserId = info.originalAppUserId
        managementURL = info.managementURL
        originalPurchaseDate = info.originalPurchaseDate
    }
}

/// This class contains all the entitlements associated to the user.
public final class KEntitlementInfos: NSObject, Encodable, Sendable {
    /**
     Dictionary of all EntitlementInfo (``EntitlementInfo``) objects (active and inactive) keyed by entitlement
     identifier. This dictionary can also be accessed by using an index subscript on ``EntitlementInfos``, e.g.
     `entitlementInfos["pro_entitlement_id"]`.
     */
    public let all: [String: KEntitlementInfo]

    /// Whether these entitlements were verified against RevenueCat's signature.
    ///
    /// RevenueCat runs in `.informational` verification mode by default, so this reports a real
    /// result rather than always being ``KVerificationResult/notRequested``.
    public let verification: KVerificationResult

    public subscript(key: String) -> KEntitlementInfo? {
        return all[key]
    }

    /// - Parameter isIgnored: whether an entitlement comes from an ignored test
    ///   purchase (see ``IgnoredTestPurchases``), so it is reported inactive.
    init(
        entitlements: RevenueCat.EntitlementInfos,
        isIgnored: (RevenueCat.EntitlementInfo) -> Bool = { _ in false }
    ) {
        all = entitlements.all.reduce(into: [String: KEntitlementInfo]()) { all, entitlement in
            all[entitlement.key] = KEntitlementInfo(
                info: entitlement.value,
                isIgnored: isIgnored(entitlement.value)
            )
        }
        // Falls back to `.notRequested` for cases added by future RevenueCat versions: a downgrade
        // loses detail but never claims verification that did not happen.
        verification = KVerificationResult(rawValue: entitlements.verification.rawValue) ?? .notRequested
    }
}

public extension KEntitlementInfos {
    /// Dictionary of active ``EntitlementInfo`` objects keyed by their identifiers.
    /// - Warning: this is equivalent to ``activeInAnyEnvironment``
    ///
    /// #### Related Symbols
    /// - ``activeInCurrentEnvironment``
    @objc var active: [String: KEntitlementInfo] {
        return activeInAnyEnvironment
    }

    /// Dictionary of active ``EntitlementInfo`` objects keyed by their identifiers.
    /// - Note: these can be active on any environment.
    ///
    /// #### Related Symbols
    /// - ``activeInCurrentEnvironment``
    @objc var activeInAnyEnvironment: [String: KEntitlementInfo] {
        return all.filter { $0.value.isActiveInAnyEnvironment }
    }
}

///  The EntitlementInfo object gives you access to all of the information about the status of a user entitlement.
public final class KEntitlementInfo: NSObject, Encodable, Sendable {
    /// The entitlement identifier configured in the RevenueCat dashboard
    public let identifier: String

    ///  True if the user has access to this entitlement
    public let isActive: Bool

    /// True if the underlying subscription is set to renew at the end of the billing period (``expirationDate``).
    public let willRenew: Bool

    /// The last period type this entitlement was in
    public let periodType: KPeriodType?

    /// The latest purchase or renewal date for the entitlement.
    public let latestPurchaseDate: Date?

    /// The first date this entitlement was purchased
    public let originalPurchaseDate: Date?

    /// The expiration date for the entitlement, can be `nil` for lifetime access.
    /// If the ``periodType`` is ``PeriodType/trial``, this is the trial expiration date.
    public let expirationDate: Date?

    /// The store where this entitlement was unlocked from
    public let store: KStore

    /// The product identifier that unlocked this entitlement
    public let productIdentifier: String

    /// False if this entitlement is unlocked via a production purchase
    public let isSandbox: Bool

    /// The date an unsubscribe was detected. Can be `nil`.
    /// - Note: Entitlement may still be active even if user has unsubscribed. Check the ``isActive`` property.
    public let unsubscribeDetectedAt: Date?

    /// The date a billing issue was detected. Can be `nil` if there is no billing issue or an issue has been resolved.
    /// - Note: Entitlement may still be active even if there is a billing issue.
    public let billingIssueDetectedAt: Date?

    /**
     Use this property to determine whether a purchase was made by the current user
     or shared to them by a family member. This can be useful for onboarding users who have had
     an entitlement shared with them, but might not be entirely aware of the benefits they now have.
     */
    public let ownershipType: KPurchaseOwnershipType

    /// - Parameter isIgnored: an ignored test purchase (see ``IgnoredTestPurchases``),
    ///   reported inactive.
    init(info: RevenueCat.EntitlementInfo, isIgnored: Bool = false) {
        identifier = info.identifier
        isActive = info.isActive && !isIgnored
        willRenew = info.willRenew
        periodType = KPeriodType(rawValue: info.periodType.rawValue)
        latestPurchaseDate = info.latestPurchaseDate
        originalPurchaseDate = info.originalPurchaseDate
        expirationDate = info.expirationDate
        store = KStore(rawValue: info.store.rawValue) ?? .unknownStore
        productIdentifier = info.productIdentifier
        isSandbox = info.isSandbox
        unsubscribeDetectedAt = info.unsubscribeDetectedAt
        billingIssueDetectedAt = info.billingIssueDetectedAt
        ownershipType = KPurchaseOwnershipType(rawValue: info.ownershipType.rawValue) ?? .unknown
    }
}

public extension KEntitlementInfo {
    /// True if the user has access to this entitlement in any environment.
    ///
    /// #### Related Symbols
    /// - ``isActiveInCurrentEnvironment``
    @objc var isActiveInAnyEnvironment: Bool {
        return isActive
    }
}

/// Information that represents a non-subscription purchase made by a user.
public final class KNonSubscriptionTransaction: NSObject, Encodable, Sendable {
    /// The product identifier.
    public let productIdentifier: String

    /// The date that App Store charged the user's account.
    public let purchaseDate: Date

    /// The unique identifier for the transaction.
    public let transactionIdentifier: String

    /// The store where this purchase was made.
    public let store: KStore

    /// False if this purchase was made in a production environment.
    public let isSandbox: Bool

    init(transaction: RevenueCat.NonSubscriptionTransaction) {
        productIdentifier = transaction.productIdentifier
        purchaseDate = transaction.purchaseDate
        transactionIdentifier = transaction.transactionIdentifier
        store = KStore(rawValue: transaction.store.rawValue) ?? .unknownStore
        isSandbox = transaction.isSandbox
    }
}

public enum KPeriodType: Int, Encodable, Sendable {
    /// If the entitlement is not under an introductory or trial period.
    case normal = 0

    /// If the entitlement is under a introductory price period.
    case intro = 1

    /// If the entitlement is under a trial period.
    case trial = 2

    /// If the entitlement is under a prepaid period (Google Play prepaid plans).
    case prepaid = 3
}

public enum KPurchaseOwnershipType: Int, Encodable, Sendable {
    case purchased = 0
    case familyShared = 1
    case unknown = 2
}

public enum KStore: Int, Encodable, Sendable {
    /// For entitlements granted via Apple App Store.
    case appStore = 0
    /// For entitlements granted via Apple Mac App Store.
    case macAppStore = 1

    /// For entitlements granted via Google Play Store.
    case playStore = 2

    /// For entitlements granted via Stripe
    case stripe = 3

    /// For entitlements granted via a promo in RevenueCat.
    case promotional = 4

    /// For entitlements granted via an unknown store.
    case unknownStore = 5

    /// For entitlements granted via the Amazon Store.
    case amazon = 6

    /// For entitlements granted via RC Billing
    case rcBilling = 7

    /// For entitlements granted via RevenueCat's External Purchases API.
    case external = 8

    /// For entitlements granted via Paddle.
    case paddle = 9

    /// For entitlements granted via a StoreKit configuration file (local testing / previews).
    case testStore = 10

    /// For entitlements granted via the Samsung Galaxy Store.
    case galaxy = 11
}

/// Whether a ``KEntitlementInfos`` payload was verified against RevenueCat's signature.
///
/// Raw values mirror `RevenueCat.VerificationResult` exactly. Note the ordering is *not*
/// sequential — `verifiedOnDevice` was added after `failed` — so these must not be renumbered.
public enum KVerificationResult: Int, Encodable, Sendable {
    /// No verification was requested.
    case notRequested = 0

    /// Verification succeeded on RevenueCat's servers.
    case verified = 1

    /// Verification failed. The data may have been tampered with.
    case failed = 2

    /// Verification succeeded on device.
    case verifiedOnDevice = 3
}

/// A single subscription record, as reported by RevenueCat for one product identifier.
///
/// Sourced from ``KCustomerInfo/subscriptionsByProductIdentifier``, which preserves one entry per
/// product rather than collapsing per entitlement.
public struct KSubscriptionInfo: Encodable, Sendable {
    /// Whether the subscription is currently active.
    public let isActive: Bool

    /// Whether the subscription will renew at the next billing period.
    ///
    /// A second active subscription with `willRenew == false` is already cancelled and simply
    /// running out its term — worth distinguishing from one that is genuinely double-billing.
    public let willRenew: Bool

    /// The store where this subscription was purchased.
    public let store: KStore

    /// How the customer got access — a `familyShared` subscription was not paid for twice.
    public let ownershipType: KPurchaseOwnershipType

    /// The date RevenueCat detected a refund of this subscription, if any.
    public let refundedAt: Date?

    /// False if this subscription was purchased in a production environment.
    public let isSandbox: Bool

    /// The date this subscription expires or expired. `nil` for subscriptions that never expire.
    public let expiresDate: Date?

    /// The current period type — a subscription still in ``KPeriodType/trial`` can be cancelled
    /// free of charge, which usually calls for different messaging.
    public let periodType: KPeriodType?

    /// The date the last subscription period started.
    public let purchaseDate: Date

    /// The price actually paid for this subscription, as reported by RevenueCat.
    ///
    /// `nil` when RevenueCat has no price on record (e.g. promotional grants, family-shared
    /// access, or older receipts). Not a substitute for store-product pricing and vice versa:
    /// this is what *was paid*, not the product's current price.
    public let price: KProductPaidPrice?

    /// The date RevenueCat detected that auto-renewal was turned off, if any.
    ///
    /// `willRenew == false` alone cannot distinguish a user cancellation from a billing problem —
    /// check this and ``billingIssuesDetectedAt`` to tell them apart.
    public let unsubscribeDetectedAt: Date?

    /// The date RevenueCat detected a billing issue, if any. Reset to `nil` once resolved.
    public let billingIssuesDetectedAt: Date?

    init(info: RevenueCat.SubscriptionInfo) {
        isActive = info.isActive
        willRenew = info.willRenew
        store = KStore(rawValue: info.store.rawValue) ?? .unknownStore
        ownershipType = KPurchaseOwnershipType(rawValue: info.ownershipType.rawValue) ?? .unknown
        refundedAt = info.refundedAt
        isSandbox = info.isSandbox
        expiresDate = info.expiresDate
        periodType = KPeriodType(rawValue: info.periodType.rawValue)
        purchaseDate = info.purchaseDate
        price = info.price.map { KProductPaidPrice($0) }
        unsubscribeDetectedAt = info.unsubscribeDetectedAt
        billingIssuesDetectedAt = info.billingIssuesDetectedAt
    }
}

/// The price paid for a purchase — amount and currency exactly as RevenueCat reports them.
public struct KProductPaidPrice: Encodable, Sendable {
    /// Amount paid, in ``currency``.
    public let amount: Double

    /// ISO 4217 currency code of ``amount``, passed through without validation.
    public let currency: String

    /// The price formatted for display, e.g. "$3.99", exactly as RevenueCat formats it.
    public let formatted: String

    init(_ price: RevenueCat.ProductPaidPrice) {
        amount = price.amount
        currency = price.currency
        formatted = price.formatted
    }
}

public class KProduct: Encodable {
    let identifier: String
    let isActive: Bool
    let willRenew: Bool

    let latestPurchaseDate: Date?
    let originalPurchaseDate: Date?
    let expirationDate: Date?

    let productIdentifier: String
    let isSandbox: Bool
    let unsubscribeDetectedAt: Date?
    let billingIssueDetectedAt: Date?

    init(entitlement: RevenueCat.EntitlementInfo) {
        identifier = entitlement.identifier
        isActive = entitlement.isActive
        willRenew = entitlement.willRenew
        latestPurchaseDate = entitlement.latestPurchaseDate
        originalPurchaseDate = entitlement.originalPurchaseDate
        expirationDate = entitlement.expirationDate
        productIdentifier = entitlement.productIdentifier
        isSandbox = entitlement.isSandbox
        unsubscribeDetectedAt = entitlement.unsubscribeDetectedAt
        billingIssueDetectedAt = entitlement.billingIssueDetectedAt
    }
}

public struct KOfferings: AbstractOfferings, Encodable {
    public let all: [String: KOffering]
    public var current: KOffering?

    init(_ offerings: RevenueCat.Offerings) {
        all = offerings.all.reduce(into: [String: KOffering]()) { all, offering in
            all[offering.key] = KOffering(offering: offering.value)
        }
        if let currentOffering = offerings.current {
            current = KOffering(offering: currentOffering)
        }
    }

    func returnOffering(withSubscriptionId subscriptionId: String) -> KPackage? {
        all.values.compactMap { offering in
            offering.availablePackages.first(where: { package in
                package.storeProduct.productIdentifier == subscriptionId
            })
        }.first
    }
}

/// An offering is a collection of ``Package``s, and they let you control which products
/// are shown to users without requiring an app update.
public class KOffering: AbstractOffering, Encodable {
    /// Unique identifier defined in RevenueCat dashboard.
    public let identifier: String

    /// Offering description defined in RevenueCat dashboard.
    public let serverDescription: String

    /// Array of ``Package`` objects available for purchase.
    public let availablePackages: [KPackage]

    /// Offering metadata defined in RevenueCat dashboard.
    public let metadata: [String: Any]

    /// Lifetime ``Package`` type configured in the RevenueCat dashboard, if available.
    public let lifetime: KPackage?

    /// Annual ``Package`` type configured in the RevenueCat dashboard, if available.
    public let annual: KPackage?

    /// Six month ``Package`` type configured in the RevenueCat dashboard, if available.
    public let sixMonth: KPackage?

    /// Three month ``Package`` type configured in the RevenueCat dashboard, if available.
    public let threeMonth: KPackage?

    /// Two month ``Package`` type configured in the RevenueCat dashboard, if available.
    public let twoMonth: KPackage?

    /// Monthly ``Package`` type configured in the RevenueCat dashboard, if available.
    public let monthly: KPackage?

    /// Weekly ``Package`` type configured in the RevenueCat dashboard, if available.
    public let weekly: KPackage?

    init(offering: RevenueCat.Offering) {
        identifier = offering.identifier
        serverDescription = offering.serverDescription
        availablePackages = offering.availablePackages.compactMap { KPackage(package: $0) }
        metadata = offering.metadata
        lifetime = KPackage(package: offering.lifetime)
        annual = KPackage(package: offering.annual)
        sixMonth = KPackage(package: offering.sixMonth)
        threeMonth = KPackage(package: offering.threeMonth)
        twoMonth = KPackage(package: offering.twoMonth)
        monthly = KPackage(package: offering.monthly)
        weekly = KPackage(package: offering.weekly)
    }

    enum CodingKeys: String, CodingKey {
        case identifier
        case serverDescription
        case availablePackages
        case metadata
        case lifetime
        case annual
        case sixMonth
        case threeMonth
        case twoMonth
        case monthly
        case weekly
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(identifier, forKey: .identifier)
        try container.encode(serverDescription, forKey: .serverDescription)
        try container.encode(availablePackages, forKey: .availablePackages)
        //        try container.encode(metadata, forKey: .metadata)
        try container.encode(lifetime, forKey: .lifetime)
        try container.encode(annual, forKey: .annual)
        try container.encode(sixMonth, forKey: .sixMonth)
        try container.encode(threeMonth, forKey: .threeMonth)
        try container.encode(twoMonth, forKey: .twoMonth)
        try container.encode(monthly, forKey: .monthly)
        try container.encode(weekly, forKey: .weekly)
    }
}

public extension KOffering {
    /**
     - Returns: the `metadata` value associated to `key` for the expected type,
     or `default` if not found, or it's not the expected type.
     */
    func getMetadataValue<T>(for key: String, default: T) -> T {
        guard let rawValue = metadata[key], let value = rawValue as? T else {
            return `default`
        }
        return value
    }
}

/// Packages help abstract platform-specific products by grouping equivalent products across iOS, Android, and web.
/// A package is made up of three parts: ``identifier``, ``packageType``, and underlying ``StoreProduct``.
public final class KPackage: Identifiable, AbstractPackage, Encodable {
    public var id: String {
        identifier
    }

    public var productIdentifier: String {
        storeProduct.productIdentifier
    }

    /// The identifier for this Package.
    public let identifier: String

    /// The type configured for this package.
    public let packageType: KPackageType

    /// The underlying ``storeProduct``
    public let storeProduct: KStoreProduct

    /// The identifier of the ``Offering`` containing this Package.
    public let offeringIdentifier: String

    /// The price of this product using ``StoreProduct/priceFormatter``.
    public let localizedPriceString: String

    /// The price of the ``StoreProduct/introductoryDiscount`` formatted using ``StoreProduct/priceFormatter``.
    /// - Returns: `nil` if there is no `introductoryDiscount`.
    public let localizedIntroductoryPriceString: String?

    public let rcPackage: any Sendable

    init?(package: RevenueCat.Package?) {
        guard let package else {
            return nil
        }
        identifier = package.identifier
        packageType = KPackageType(rawValue: package.packageType.rawValue) ?? .unknown
        storeProduct = KStoreProduct(package.storeProduct)
        offeringIdentifier = package.offeringIdentifier
        localizedPriceString = package.localizedPriceString
        localizedIntroductoryPriceString = package.localizedIntroductoryPriceString
        rcPackage = package
    }

    enum CodingKeys: String, CodingKey {
        case identifier
        case packageType
        case storeProduct
        case offeringIdentifier
        case localizedPriceString
        case localizedIntroductoryPriceString
        case rcPackage
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(identifier, forKey: .identifier)
        try container.encode(packageType, forKey: .packageType)
        try container.encode(storeProduct, forKey: .storeProduct)
        try container.encode(offeringIdentifier, forKey: .offeringIdentifier)
        try container.encode(localizedPriceString, forKey: .localizedPriceString)
        try container.encode(localizedIntroductoryPriceString, forKey: .localizedIntroductoryPriceString)
        //        try container.encode(rcPackage, forKey: .rcPackage)
    }

    required init() {
        identifier = "0"
        packageType = .unknown
        storeProduct = KStoreProduct.empty()
        offeringIdentifier = ""
        localizedPriceString = ""
        localizedIntroductoryPriceString = nil
        rcPackage = false
    }

    /// Generates an empty Package
    /// To use only for testing purposes
    public static func empty() -> KPackage {
        self.init()
    }

    public func getDuration() -> Int {
        guard
            let package = rcPackage as? RevenueCat.Package,
            let subscriptionPeriod = package.storeProduct.subscriptionPeriod
        else {
            return 0
        }

        switch subscriptionPeriod.unit {
        case .day:
            return 1
        case .month:
            return 30
        case .week:
            return 7
        case .year:
            return 365
        }
    }
}

/// Type that provides access to all of `StoreKit`'s product type's properties.
public struct KStoreProduct: AbstractStoreProduct, Encodable, Sendable {
    /// The type of product.
    public let productType: KProductType?

    /// The category of this product, whether a subscription or a one-time purchase.
    public let productCategory: KProductCategory?

    /// A description of the product.
    /// - Note: The title's language is determined by the storefront that the user's device is connected to,
    /// not the preferred language set on the device.
    public let localizedDescription: String

    /// The name of the product.
    public let localizedTitle: String

    /// The currency of the product's price.
    public let currencyCode: String?

    /// The decimal representation of the cost of the product, in local currency.
    public let price: Decimal

    /// The price of this product using ``priceFormatter``.
    public let localizedPriceString: String

    /// The string that identifies the product to the Apple App Store.
    public let productIdentifier: String

    /// A Boolean value that indicates whether the product is available for family sharing in App Store Connect.
    /// Check the value of `isFamilyShareable` to learn whether an in-app purchase is sharable with the family group.
    ///
    /// When displaying in-app purchases in your app, indicate whether the product includes Family Sharing
    /// to help customers make a selection that best fits their needs.
    ///
    /// Configure your in-app purchases to allow Family Sharing in App Store Connect.
    /// For more information about setting up Family Sharing, see Turn-on Family Sharing for in-app purchases.
    public let isFamilyShareable: Bool

    /// The identifier of the subscription group to which the subscription belongs.
    /// All auto-renewable subscriptions must be a part of a group.
    /// You create the group identifiers in App Store Connect.
    /// This property is `nil` if the product is not an auto-renewable subscription.
    public let subscriptionGroupIdentifier: String?

    /// Provides a `NumberFormatter`, useful for formatting the price for displaying.
    /// - Note: This creates a new formatter for every product, which can be slow.
    /// - Returns: `nil` for StoreKit 2 backed products if the currency code could not be determined.
    public let priceFormatter: NumberFormatter?

    /// The period details for products that are subscriptions.
    /// - Returns: `nil` if the product is not a subscription.
    public let subscriptionPeriod: KSubscriptionPeriod?

    /// The object containing introductory price information for the product.
    /// If you've set up introductory prices in App Store Connect, the introductory price property will be populated.
    /// This property is `nil` if the product has no introductory price.
    ///
    /// Before displaying UI that offers the introductory price,
    /// you must first determine if the user is eligible to receive it.
    public let introductoryDiscount: KStoreProductDiscount?

    /// An array of subscription offers available for the auto-renewable subscription.
    /// - Note: the current user may or may not be eligible for some of these.
    public let discounts: [KStoreProductDiscount]

    let product: RevenueCat.StoreProduct?

    init(_ product: RevenueCat.StoreProduct) {
        productType = KProductType(rawValue: product.productType.rawValue)
        productCategory = KProductCategory(rawValue: product.productCategory.rawValue)
        localizedDescription = product.localizedDescription
        localizedTitle = product.localizedTitle
        currencyCode = product.currencyCode
        price = product.price
        localizedPriceString = product.localizedPriceString
        productIdentifier = product.productIdentifier
        isFamilyShareable = product.isFamilyShareable
        subscriptionGroupIdentifier = product.subscriptionGroupIdentifier
        priceFormatter = product.priceFormatter
        if let period = product.subscriptionPeriod {
            subscriptionPeriod = KSubscriptionPeriod(period)
        } else {
            subscriptionPeriod = nil
        }
        introductoryDiscount = KStoreProductDiscount(product.introductoryDiscount)
        discounts = product.discounts.compactMap { KStoreProductDiscount($0) }
        self.product = product
    }

    enum CodingKeys: String, CodingKey {
        case productType
        case productCategory
        case localizedDescription
        case localizedTitle
        case currencyCode
        case price
        case localizedPriceString
        case productIdentifier
        case isFamilyShareable
        case subscriptionGroupIdentifier
        case priceFormatter
        case subscriptionPeriod
        case introductoryDiscount
        case discounts
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(productType, forKey: .productType)
        try container.encode(productCategory, forKey: .productCategory)
        try container.encode(localizedDescription, forKey: .localizedDescription)
        try container.encode(localizedTitle, forKey: .localizedTitle)
        try container.encode(currencyCode, forKey: .currencyCode)
        try container.encode(price, forKey: .price)
        try container.encode(localizedPriceString, forKey: .localizedPriceString)

        try container.encode(productIdentifier, forKey: .productIdentifier)
        try container.encode(isFamilyShareable, forKey: .isFamilyShareable)
        try container.encode(subscriptionGroupIdentifier, forKey: .subscriptionGroupIdentifier)

        try container.encode(subscriptionPeriod, forKey: .subscriptionPeriod)
        try container.encode(introductoryDiscount, forKey: .introductoryDiscount)
        try container.encode(discounts, forKey: .discounts)
    }

    private init() {
        productType = .consumable
        productCategory = .subscription
        localizedDescription = ""
        localizedTitle = ""
        currencyCode = nil
        price = 0
        localizedPriceString = ""
        productIdentifier = ""
        isFamilyShareable = false
        subscriptionGroupIdentifier = nil
        priceFormatter = nil
        subscriptionPeriod = nil
        introductoryDiscount = nil
        discounts = []
        product = nil
    }

    static func empty() -> Self {
        self.init()
    }
}

public extension KStoreProduct {
    /// Calculates the price of this subscription product per month.
    /// - Returns: `nil` if the product is not a subscription.
    var pricePerMonth: NSDecimalNumber? {
        subscriptionPeriod?.pricePerMonth(withTotalPrice: price) as NSDecimalNumber?
    }

    /// Calculates the price of this subscription product per year.
    /// - Returns: `nil` if the product is not a subscription.
    var pricePerYear: NSDecimalNumber? {
        subscriptionPeriod?.pricePerYear(withTotalPrice: price) as NSDecimalNumber?
    }

    var sk1Product: SK1Product? {
        product?.sk1Product
    }
}

public enum KProductCategory: Int, Encodable, Sendable {
    /// A non-renewable or auto-renewable subscription.
    case subscription
    /// A consumable or non-consumable in-app purchase.
    case nonSubscription
}

public enum KProductType: Int, Encodable, Sendable {
    /// A consumable in-app purchase.
    case consumable
    /// A non-consumable in-app purchase.
    case nonConsumable
    /// A non-renewing subscription.
    case nonRenewableSubscription
    /// An auto-renewable subscription.
    case autoRenewableSubscription
}

public struct KSubscriptionPeriod: Encodable, Sendable {
    /// The number of period units.
    public let value: Int
    /// The increment of time that a subscription period is specified in.
    public let unit: Unit

    public enum Unit: Int, Encodable, Sendable {
        /// A subscription period unit of a day.
        case day = 0
        /// A subscription period unit of a week.
        case week = 1
        /// A subscription period unit of a month.
        case month = 2
        /// A subscription period unit of a year.
        case year = 3
    }

    init(_ period: RevenueCat.SubscriptionPeriod) {
        value = period.value
        unit = Unit(rawValue: period.unit.rawValue) ?? .day
    }

    func pricePerMonth(withTotalPrice price: Decimal) -> Decimal {
        return pricePerPeriod(for: unitsPerMonth, totalPrice: price)
    }

    func pricePerYear(withTotalPrice price: Decimal) -> Decimal {
        return pricePerPeriod(for: unitsPerYear, totalPrice: price)
    }

    private var unitsPerMonth: Decimal {
        switch unit {
        case .day: return 1 / 30
        case .week: return 1 / 4
        case .month: return 1
        case .year: return 12
        }
    }

    private var unitsPerYear: Decimal {
        switch unit {
        case .day: return 1 / 365
        case .week: return 1 / 52.14 // Number of weeks in a year
        case .month: return 1 / 12
        case .year: return 1
        }
    }

    private func pricePerPeriod(for units: Decimal, totalPrice: Decimal) -> Decimal {
        let periods: Decimal = units * Decimal(value)

        return (totalPrice as NSDecimalNumber)
            .dividing(by: periods as NSDecimalNumber,
                      withBehavior: Self.roundingBehavior) as Decimal
    }

    private static let roundingBehavior = NSDecimalNumberHandler(
        roundingMode: .down,
        scale: 2,
        raiseOnExactness: false,
        raiseOnOverflow: false,
        raiseOnUnderflow: false,
        raiseOnDivideByZero: false
    )
}

public struct KStoreProductDiscount: Encodable, Sendable {
    public enum PaymentMode: Int, Encodable, Sendable {
        /// Price is charged one or more times
        case payAsYouGo = 0
        /// Price is charged once in advance
        case payUpFront = 1
        /// No initial charge
        case freeTrial = 2
    }

    public enum DiscountType: Int, Encodable, Sendable {
        /// Introductory offer
        case introductory = 0
        /// Promotional offer for subscriptions
        case promotional = 1
    }

    public var offerIdentifier: String?
    public var currencyCode: String?
    public var price: Decimal
    public var localizedPriceString: String
    public var paymentMode: PaymentMode?
    public var subscriptionPeriod: KSubscriptionPeriod
    public var numberOfPeriods: Int
    public var type: DiscountType?

    init?(_ discount: RevenueCat.StoreProductDiscount?) {
        guard let discount else {
            return nil
        }

        offerIdentifier = discount.offerIdentifier
        currencyCode = discount.currencyCode
        price = discount.price
        localizedPriceString = discount.localizedPriceString
        paymentMode = PaymentMode(rawValue: discount.paymentMode.rawValue)
        subscriptionPeriod = KSubscriptionPeriod(discount.subscriptionPeriod)
        numberOfPeriods = discount.numberOfPeriods
        type = DiscountType(rawValue: discount.type.rawValue)
    }
}

public enum KPackageType: Int, Encodable, Sendable {
    /// A package that was defined with an unknown identifier.
    case unknown = -2,
         /// A package that was defined with a custom identifier.
         custom,
         /// A package configured with the predefined lifetime identifier.
         lifetime,
         /// A package configured with the predefined annual identifier.
         annual,
         /// A package configured with the predefined six month identifier.
         sixMonth,
         /// A package configured with the predefined three month identifier.
         threeMonth,
         /// A package configured with the predefined two month identifier.
         twoMonth,
         /// A package configured with the predefined monthly identifier.
         monthly,
         /// A package configured with the predefined weekly identifier.
         weekly
}

public struct KStoreTransaction: AbstractStoreTransaction, Encodable, Sendable {
    public var productIdentifier: String
    public var purchaseDate: Date
    public var transactionIdentifier: String
    public var quantity: Int

    init?(transaction: RevenueCat.StoreTransaction?) {
        guard let transaction else {
            return nil
        }
        productIdentifier = transaction.productIdentifier
        purchaseDate = transaction.purchaseDate
        transactionIdentifier = transaction.transactionIdentifier
        quantity = transaction.quantity
    }
}

public struct KPurchaseResultData: AbstractPurchaseResultData, Encodable, Sendable {
    public var transaction: KStoreTransaction?
    public var customerInfo: KCustomerInfo
    public var userCancelled: Bool
    public var productId: String
    public var priceDecimal: Decimal
    public var currencyCode: String?
    public var hasFreeTrial: Bool
    public var subscriptionPeriodUnit: KPurchasePeriodUnit?
    /// Convenience accessor for the underlying StoreKit transaction identifier.
    public var transactionId: String? { transaction?.transactionIdentifier }
}

public enum KIntroEligibilityStatus: Int {
    case unknown = 0
    case ineligible
    case eligible
    case noIntroOfferExists
}

// swiftlint:enable file_length
