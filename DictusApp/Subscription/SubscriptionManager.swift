// DictusApp/Subscription/SubscriptionManager.swift
// StoreKit 2 subscription management: product fetch, purchase, restore, transaction listener.
import Foundation
import StoreKit
import DictusCore

// `PremiumFlags` moved to DictusCore so DictusKeyboard can read the same flag
// (#241): the keyboard panel has a Pro entry point too, and an app-target
// constant is invisible to the extension.

/// Manages all StoreKit 2 interactions for the Dictus Pro subscription.
///
/// WHY @MainActor:
/// StoreKit 2 purchase() returns on the calling actor. Since SwiftUI views
/// observe @Published properties, keeping everything on MainActor avoids
/// cross-actor data races and explicit DispatchQueue.main.async calls.
///
/// WHY a single class for all StoreKit logic:
/// Dictus sells three plans — a subscription group with monthly and yearly,
/// plus a lifetime non-consumable outside it (#350). A single manager handles
/// product fetch, purchase, restore, and transaction listening for all three.
/// No need for abstraction layers: the lifetime needs no special entitlement
/// path, see `updateProStatus()`.
@MainActor
final class SubscriptionManager: ObservableObject {
    @Published private(set) var products: [Product] = []
    @Published private(set) var purchaseState: PurchaseState = .idle

    /// What the user owns, for the Pro hub's subscriber block (#216): the lifetime,
    /// and the auto-renewable plan with its renewal date. `nil` until the first
    /// entitlement scan of this launch lands, so the hub can wait rather than guess.
    ///
    /// Refreshed by every scan, alongside `isPaid`, so a renewal, a cancellation made
    /// in Apple's sheet or a refund moves it without the hub asking.
    @Published private(set) var ownership: ProOwnership?

    /// The transaction the hub's "Request a refund" opens Apple's sheet for, or nil
    /// for no button (#1224). Decided by `ProRefund.transactionToRefund`: a paid
    /// subscription or the lifetime, never a free trial or a revoked purchase.
    /// Published by the same scans as `ownership`, so a refund that revokes the
    /// purchase takes the button away with Pro.
    @Published private(set) var refundableTransactionID: UInt64?

    /// Identifiers live in `DictusCore.ProProductID`, which the DictusCore test
    /// suite checks against the local StoreKit configuration — this target has
    /// no tests of its own and an identifier typo is unrecoverable (#215).
    /// PaywallView looks products up by ID (never by array index, since
    /// StoreKit's fetch order is unspecified) to preselect the yearly plan.
    private let productIDs = ProProductID.all

    var monthlyProduct: Product? { products.first { $0.id == ProProductID.monthly } }
    var yearlyProduct: Product? { products.first { $0.id == ProProductID.yearly } }
    var lifetimeProduct: Product? { products.first { $0.id == ProProductID.lifetime } }

    private var transactionListener: Task<Void, Never>?

    /// Listens to the subscription group's status changes (#216). See
    /// `listenForStatusUpdates()`.
    private var statusListener: Task<Void, Never>?

    /// The re-read running after Apple's Manage subscription sheet closed, if any.
    private var manageSheetRecheck: Task<Void, Never>?

    private let proStatus: ProStatusManager

    /// Numbers overlapping entitlement scans so only the latest publishes (#216).
    private var scanGenerations = ProScanGeneration()

    /// The launch's product fetch and entitlement scan. Kept so a test can wait for it
    /// to finish before buying, and know any later change came from another scan.
    private(set) var launchScan: Task<Void, Never>?

    /// - Parameter listensForUpdates: `false` only in tests (#900), so that the
    ///   `Transaction.updates` and subscription status listeners cannot unlock Pro and
    ///   only an explicit scan can. The app uses the default on every normal launch,
    ///   and `false` only as the unit-test host (`DictusApp.isUnitTestHost`).
    /// - Parameter scansAtLaunch: `false` only for the app's own manager when the app
    ///   is the unit-test host (`DictusApp.isUnitTestHost`), so that nothing calls
    ///   StoreKit before the test's `SKTestSession` exists. A normal launch always uses
    ///   the default.
    init(proStatus: ProStatusManager, listensForUpdates: Bool = true, scansAtLaunch: Bool = true) {
        self.proStatus = proStatus
        // Start listening IMMEDIATELY at init — before any view renders.
        // WHY: If user purchased on another device or subscription renewed
        // while the app was killed, Transaction.updates delivers those
        // transactions on next launch. Missing them = stale Pro status.
        if listensForUpdates {
            transactionListener = listenForTransactions()
            statusListener = listenForStatusUpdates()
        }
        // Products first, then the entitlement scan (passive, no sign-in prompt).
        // WHY in that order: the scan's grace-period check reads the subscription
        // status through a loaded product, and run in parallel it could find none
        // and leave a subscriber in grace period unpaid until the next event.
        // `loadProducts()` never throws, so the scan runs even when the fetch fails.
        guard scansAtLaunch else { return }
        launchScan = Task {
            await loadProducts()
            await updateProStatus()
        }
    }

    deinit {
        transactionListener?.cancel()
        statusListener?.cancel()
        manageSheetRecheck?.cancel()
    }

    // MARK: - Public API

    /// Fetch subscription products from App Store / StoreKit Config.
    ///
    /// Safe to call repeatedly: PaywallView retries on appear when the launch
    /// fetch came back empty (e.g. store not ready during cold start).
    func loadProducts() async {
        do {
            // Sort by ascending price so array order is deterministic —
            // Product.products(for:) returns results in unspecified order.
            products = try await Product.products(for: productIDs)
                .sorted { $0.price < $1.price }
            // An unknown product ID returns an empty array WITHOUT throwing —
            // the signature of a missing StoreKit configuration. Log it so the
            // dead "..." CTA is diagnosable from exported logs.
            if products.isEmpty {
                PersistentLog.log(.subscriptionError(
                    action: "loadProducts",
                    error: "empty result (StoreKit configuration missing or product ID unknown)"
                ))
            } else if products.count != productIDs.count {
                // A partial result is just as silent and harder to notice: the
                // missing plan's row simply does not render, and the paywall
                // looks intentional. One product can fail alone — mistyped,
                // still Waiting for Review, or not cleared for the storefront —
                // while the others resolve. Name the absent ones: that is the
                // whole diagnosis, and it is invisible from the screen (#350).
                let missing = productIDs.subtracting(products.map(\.id)).sorted()
                PersistentLog.log(.subscriptionError(
                    action: "loadProducts",
                    error: "missing product IDs: \(missing.joined(separator: ", "))"
                ))
            }
        } catch {
            PersistentLog.log(.subscriptionError(action: "loadProducts", error: LoggedError.domainAndCode(error)))
        }
    }

    /// Buys `product`, unless a purchase or a restore is already under way.
    ///
    /// - Returns: whether the purchase started.
    func startPurchase(_ product: Product) -> Bool {
        start { await self.purchase(product) }
    }

    /// Restores purchases, unless a purchase or a restore is already under way. Contacts
    /// Apple servers: only call from an explicit user tap.
    ///
    /// - Returns: whether the restore started.
    func startRestore() -> Bool {
        start { await self.restorePurchases() }
    }

    /// The one way into `.purchasing`, one operation at a time (#1351): the paywall that
    /// started an operation takes the next final state for its own, so two of them
    /// overlapping would lose a thank-you.
    ///
    /// WHY the state is set here and not in the task: two taps can land before the first
    /// task runs. WHY the operation returns its final state: it cannot end without one, so
    /// `.purchasing` never outlives it and the buttons come back.
    ///
    /// Not private only so a test can start an operation it controls.
    func start(_ operation: @escaping @MainActor () async -> PurchaseState) -> Bool {
        guard purchaseState != .purchasing else { return false }
        purchaseState = .purchasing
        Task { purchaseState = await operation() }
        return true
    }

    /// Purchase the Pro subscription. Returns the state it ends in.
    ///
    /// WHY separate purchaseState enum:
    /// The paywall CTA button shows different states (loading spinner, error).
    /// Using an enum makes the view layer's switch statement exhaustive.
    private func purchase(_ product: Product) async -> PurchaseState {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                Self.logStoreKit(action: "purchaseSucceeded", details: Self.describe(transaction))
                await updateProStatus()
                await transaction.finish()
                return .success
            case .userCancelled:
                Self.logStoreKit(action: "purchaseCancelled", details: "product=\(product.id)")
                return .idle
            case .pending:
                Self.logStoreKit(action: "purchasePending", details: "product=\(product.id)")
                return .pending
            @unknown default:
                Self.logStoreKit(action: "purchaseUnknownResult", details: "product=\(product.id)")
                return .idle
            }
        } catch {
            let nsError = error as NSError
            PersistentLog.log(.subscriptionError(
                action: "purchase",
                error: LoggedError.domainAndCode(error),
                product: product.id,
                domain: nsError.domain,
                code: nsError.code
            ))
            return .failed(error.localizedDescription)
        }
    }

    /// Restore purchases — contacts Apple servers. Returns the state it ends in.
    ///
    /// WHY not called on launch:
    /// AppStore.sync() may trigger a sign-in prompt. Only invoke from
    /// the "Restore purchases" button tap to avoid unexpected prompts.
    private func restorePurchases() async -> PurchaseState {
        do {
            try await AppStore.sync()
            await updateProStatus()
            // `isPaid` and not `isProActive` (#593): during the reverse trial Pro is
            // already active, and a restore that found nothing would otherwise
            // celebrate a purchase that does not exist.
            return proStatus.isPaid ? .success : .idle
        } catch {
            PersistentLog.log(.subscriptionError(action: "restore", error: LoggedError.domainAndCode(error)))
            return .failed(error.localizedDescription)
        }
    }

    /// Logs how Apple's offer code sheet closed (#787).
    ///
    /// WHY no status refresh here: the sheet's result only says whether it closed
    /// cleanly, not whether a code was redeemed. A redeemed code produces a
    /// transaction, which StoreKit delivers through `Transaction.updates`, so
    /// `listenForTransactions()` refreshes the entitlement as it does for a renewal.
    ///
    /// WHY a cancellation is not an error: closing the sheet with its cross comes back
    /// as `StoreKitError.userCancelled`, and was logged as `subscriptionError` (device
    /// log, 2026-11-05). `OfferCodeSheetOutcome` tells a close from a real failure.
    func offerCodeSheetClosed(_ result: Result<Void, Error>) {
        let failure: NSError?
        switch result {
        case .success: failure = nil
        case .failure(let error): failure = error as NSError
        }
        let outcome = OfferCodeSheetOutcome.classify(errorDomain: failure?.domain, code: failure?.code ?? 0)
        if let logResult = outcome.logResult {
            Self.logStoreKit(action: "offerCodeSheetClosed", details: "result=\(logResult)")
        } else if let failure {
            PersistentLog.log(.subscriptionError(
                action: "offerCodeRedemption",
                error: LoggedError.domainAndCode(failure),
                domain: failure.domain,
                code: failure.code
            ))
        }
    }

    /// Re-reads ownership after Apple's Manage subscription sheet closed (#216).
    ///
    /// WHY more than one read: switching auto-renew off in the sheet produces no
    /// transaction, and on device (iOS 27.0.1 sandbox, 2026-10-02) the renewal info
    /// StoreKit returned right after the sheet closed still said it would renew: the
    /// hub kept "Renews on" until the sheet was opened and closed a second time.
    /// `listenForStatusUpdates()` is the event source for that change; this is its
    /// bounded backstop, `ProOwnershipRecheck.delays` (about ten seconds), stopping at
    /// the first read that differs from the one before the sheet closed. Each read is
    /// logged, so a device log shows which of the two delivered the cancellation.
    func recheckAfterManageSheet() {
        manageSheetRecheck?.cancel()
        let before = ownership
        manageSheetRecheck = Task { [weak self] in
            for (index, delay) in ProOwnershipRecheck.delays.enumerated() {
                try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
                guard let self, !Task.isCancelled else { return }
                await self.updateProStatus()
                let settled = ProOwnershipRecheck.isSettled(before: before, after: self.ownership)
                Self.logStoreKit(
                    action: "manageSheetRecheck",
                    details: "attempt=\(index + 1)/\(ProOwnershipRecheck.delays.count) settled=\(settled) willAutoRenew=\(self.ownership?.subscription?.willAutoRenew.map(String.init) ?? "unknown")"
                )
                if settled { return }
            }
        }
    }

    /// Re-reads the entitlements, called when the app comes back to the foreground (#900).
    ///
    /// WHY on top of `Transaction.updates` and the launch scan: a purchase made outside
    /// the app (an offer code redeemed through a link or the App Store) while the app
    /// sat in the background was only picked up by the next launch or the next event.
    /// Same scan as everywhere else, so there stays one place that decides `isPaid`; an
    /// overlap with the launch scan is resolved by `ProScanGeneration`.
    func refreshEntitlements() async {
        await updateProStatus()
    }

    /// Reset purchaseState to idle — called by PaywallView after dismissing error alerts.
    func resetState() {
        purchaseState = .idle
    }

    // MARK: - Private

    /// Listen for transaction updates (renewals, refunds, family sharing changes).
    ///
    /// WHY Task.detached:
    /// Transaction.updates is an AsyncSequence that runs indefinitely.
    /// Using Task.detached ensures it doesn't inherit the caller's actor
    /// context, preventing potential deadlocks. We hop back to MainActor
    /// for status updates via the @MainActor class annotation.
    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                switch result {
                case .verified(let transaction):
                    Self.logStoreKit(action: "transactionUpdate", details: Self.describe(transaction))
                case .unverified(let transaction, let error):
                    Self.logStoreKit(action: "transactionUpdate", details: "UNVERIFIED \(transaction.productID) error=\(error)")
                }
                if let transaction = try? result.payloadValue {
                    await self?.updateProStatus()
                    await transaction.finish()
                }
            }
        }
    }

    /// Listen for subscription status changes, renewal info included (#216).
    ///
    /// WHY on top of `Transaction.updates`: turning auto-renew off or on, in the
    /// Manage subscription sheet or in the App Store, changes the renewal info without
    /// creating a transaction, so the transaction listener never hears of it. This is
    /// StoreKit's own event for that change. Each delivery triggers a full scan
    /// rather than patching `ownership` from the one status received, so there stays
    /// one place that decides what the user owns.
    private func listenForStatusUpdates() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await status in Product.SubscriptionInfo.Status.updates {
                let renews = (try? status.renewalInfo.payloadValue)?.willAutoRenew
                Self.logStoreKit(
                    action: "subscriptionStatusUpdate",
                    details: "state=\(status.state.rawValue) willAutoRenew=\(renews.map(String.init) ?? "unknown")"
                )
                await self?.updateProStatus()
            }
        }
    }

    /// Scan current entitlements to determine Pro status.
    ///
    /// WHY Transaction.currentEntitlements instead of storing expiry dates:
    /// StoreKit 2 manages all subscription state internally. currentEntitlements
    /// returns only active, non-revoked transactions. No manual expiry tracking needed.
    ///
    /// WHY no filter on product type: currentEntitlements also yields the
    /// lifetime non-consumable, so owning it grants Pro through this same loop
    /// with no code of its own (#350). Restore lands here too, which is the
    /// whole promise of a non-consumable.
    private func updateProStatus() async {
        // Only the latest scan publishes: see `ProScanGeneration`.
        let generation = scanGenerations.begin()
        var isActive = false
        var seen: [String] = []
        var owned: [Transaction] = []
        for await result in Transaction.currentEntitlements {
            switch result {
            case .verified(let transaction):
                seen.append(Self.describe(transaction))
                if transaction.revocationDate == nil {
                    isActive = true
                    owned.append(transaction)
                }
            case .unverified(let transaction, let error):
                seen.append("UNVERIFIED \(transaction.productID) error=\(error)")
            }
        }
        var source = isActive ? "currentEntitlements" : "none"
        if !isActive, let other = await entitlementFromOtherSources() {
            isActive = true
            source = other
        }
        // Logged every scan: this is the only place that decides `isPaid`, and a
        // purchase that did not unlock Pro is invisible without it (#593 device
        // test, 2026-09-29: a sandbox purchase left the app unpaid).
        Self.logStoreKit(
            action: "entitlementScan",
            details: "active=\(isActive) source=\(source) entitlements=\(seen.isEmpty ? "none" : seen.joined(separator: "; "))"
        )
        let ownedTransactions = isActive ? await ownedTransactions(entitlements: owned) : []
        let scannedOwnership = isActive ? await readOwnership(transactions: ownedTransactions) : ProOwnership.none
        let refundable = ProRefund.transactionToRefund(among: ownedTransactions.map(Self.refundCandidate))
        // A newer scan started while this one was suspended: its result is at least
        // as fresh, so this one publishes nothing, neither the App Group entitlement
        // nor `ownership`.
        guard scanGenerations.mayPublish(generation) else {
            Self.logStoreKit(action: "entitlementScanSuperseded", details: "generation=\(generation) active=\(isActive)")
            return
        }
        // Before `setProActive`, so the hub never renders a paid state with the
        // previous scan's plan under it.
        ownership = scannedOwnership
        refundableTransactionID = refundable
        proStatus.setProActive(isActive)
    }

    /// The verified, unrevoked, unexpired transactions that grant Pro: one per product
    /// owned, the latest of each (#216, #1224).
    ///
    /// WHY the latest transactions on top of `entitlements`: the same iOS 27.0 sandbox
    /// gap `entitlementFromOtherSources` documents. `currentEntitlements` can come back
    /// empty for a subscription that is paid, and the hub must still name the plan
    /// rather than fall back to "unknown", and still offer the refund of what was paid.
    private func ownedTransactions(entitlements: [Transaction]) async -> [Transaction] {
        var transactions = entitlements
        for id in productIDs.sorted() where !transactions.contains(where: { $0.productID == id }) {
            guard case .verified(let transaction)? = await Transaction.latest(for: id),
                  transaction.revocationDate == nil else { continue }
            if let expires = transaction.expirationDate, expires <= Date() { continue }
            transactions.append(transaction)
        }
        return transactions
    }

    /// What the user owns, read for the hub (#216), from `ownedTransactions`.
    ///
    /// WHY the renewal date comes from the group status and not from the transaction:
    /// `expirationDate` is the end of the period, and whether that is a renewal or the
    /// last day of Pro is in the renewal info alone. A subscriber who cancelled in
    /// Apple's sheet has to read "Ends on", not "Renews on".
    private func readOwnership(transactions: [Transaction]) async -> ProOwnership {
        let ownsLifetime = transactions.contains { $0.productID == ProProductID.lifetime }

        // The subscription group's status: which plan is live, and its renewal info.
        var subscription: ProActiveSubscription?
        if let group = (yearlyProduct ?? monthlyProduct)?.subscription,
           let statuses = try? await group.status {
            for status in statuses where status.state == .subscribed || status.state == .inGracePeriod {
                guard case .verified(let transaction) = status.transaction else { continue }
                let renewal = try? status.renewalInfo.payloadValue
                subscription = ProActiveSubscription(
                    productID: transaction.productID,
                    periodEnd: renewal?.renewalDate ?? transaction.expirationDate,
                    willAutoRenew: renewal?.willAutoRenew
                )
                break
            }
        }
        // No status (products not loaded, or StoreKit refused): the transaction still
        // names the plan and its period end. Renewal left unknown, not assumed.
        if subscription == nil,
           let transaction = transactions.first(where: { $0.productType == .autoRenewable }) {
            subscription = ProActiveSubscription(
                productID: transaction.productID,
                periodEnd: transaction.expirationDate,
                willAutoRenew: nil
            )
        }

        Self.logStoreKit(
            action: "ownershipScan",
            details: "lifetime=\(ownsLifetime) subscription=\(subscription?.productID ?? "none") willAutoRenew=\(subscription?.willAutoRenew.map(String.init) ?? "unknown")"
        )
        return ProOwnership(ownsLifetime: ownsLifetime, subscription: subscription)
    }

    /// Whether the latest transaction of any Pro product, or the subscription
    /// group's status, still grants Pro. Returns the source that did, or nil.
    ///
    /// WHY a second source at all: on iOS 27.0 in the sandbox,
    /// `Transaction.currentEntitlements` came back empty for a verified, unexpired
    /// monthly subscription, right after its purchase and at every scan after it,
    /// while `Transaction.latest(for:)` returned that very transaction and the group
    /// status read `subscribed` (#593 device test, 2026-09-29). A buyer who has paid
    /// must never be refused Pro because one StoreKit view of the same fact is empty.
    ///
    /// WHY the status on top of the latest transaction: during a grace period the
    /// latest transaction has expired while the subscription is still owed.
    private func entitlementFromOtherSources() async -> String? {
        for id in productIDs.sorted() {
            guard case .verified(let transaction)? = await Transaction.latest(for: id),
                  transaction.revocationDate == nil else { continue }
            if let expires = transaction.expirationDate {
                if expires > Date() { return "latestTransaction:\(id)" }
            } else if transaction.productType == .nonConsumable {
                return "latestTransaction:\(id)"
            }
        }
        if let subscription = (yearlyProduct ?? monthlyProduct)?.subscription,
           let statuses = try? await subscription.status,
           statuses.contains(where: { $0.state == .subscribed || $0.state == .inGracePeriod }) {
            return "subscriptionStatus"
        }
        return nil
    }

    /// The refund rule's view of a transaction (#1224). See `ProRefundCandidate`.
    ///
    /// WHY `offer` only from iOS 17.2: it does not exist before. On 17.0 and 17.1 an
    /// Apple free trial still reads as not refundable through its zero `price`.
    nonisolated private static func refundCandidate(_ transaction: Transaction) -> ProRefundCandidate {
        let kind: ProRefundCandidate.Kind
        switch transaction.productType {
        case .autoRenewable: kind = .subscription
        case .nonConsumable: kind = .lifetime
        default: kind = .other
        }
        var isFreeTrialOffer = false
        if #available(iOS 17.2, *) {
            isFreeTrialOffer = transaction.offer?.paymentMode == .freeTrial
        }
        return ProRefundCandidate(
            transactionID: transaction.id,
            kind: kind,
            purchaseDate: transaction.purchaseDate,
            isRevoked: transaction.revocationDate != nil,
            isFreeTrialOffer: isFreeTrialOffer,
            price: transaction.price
        )
    }

    /// Logs how Apple's refund sheet closed, then re-reads the entitlements (#1224).
    ///
    /// WHY a re-read and not a status change here: `.success` only means the request
    /// was sent. Apple decides later, sometimes days later, and a granted refund
    /// revokes the transaction, which `Transaction.updates` delivers and
    /// `listenForTransactions()` turns into a scan that ends Pro. The re-read covers a
    /// decision already made when the sheet closes (StoreKit testing refunds at once).
    func refundSheetClosed(_ result: Result<Transaction.RefundRequestStatus, Transaction.RefundRequestError>) {
        switch result {
        case .success(let status):
            let label: String
            switch status {
            case .success: label = "requested"
            case .userCancelled: label = "cancelled"
            @unknown default: label = "unknown"
            }
            Self.logStoreKit(action: "refundSheetClosed", details: "result=\(label)")
        case .failure(let error):
            PersistentLog.log(.subscriptionError(action: "refundRequest", error: LoggedError.domainAndCode(error)))
        }
        Task { await updateProStatus() }
    }

    nonisolated private static func describe(_ transaction: Transaction) -> String {
        let expires = transaction.expirationDate.map { "\(Int($0.timeIntervalSince1970))" } ?? "none"
        let revoked = transaction.revocationDate.map { "\(Int($0.timeIntervalSince1970))" } ?? "none"
        return "product=\(transaction.productID) id=\(transaction.id) env=\(transaction.environment.rawValue) expires=\(expires) revoked=\(revoked)"
    }

    nonisolated private static func logStoreKit(action: String, details: String) {
        PersistentLog.log(.diagnosticProbe(component: "storeKit", instanceID: "0", action: action, details: details))
    }

    /// Verify transaction signature (StoreKit 2 does this automatically).
    ///
    /// WHY checkVerified wrapper:
    /// payloadValue already verifies the JWS signature. This wrapper makes
    /// the verification step explicit in the purchase flow and provides
    /// a single point to handle verification failures.
    private func checkVerified(_ result: VerificationResult<Transaction>) throws -> Transaction {
        switch result {
        case .verified(let transaction):
            return transaction
        case .unverified(_, let error):
            throw error
        }
    }
}

/// Purchase flow state for PaywallView CTA button rendering.
enum PurchaseState: Equatable {
    case idle
    case purchasing
    case pending
    case success
    case failed(String)

    static func == (lhs: PurchaseState, rhs: PurchaseState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.purchasing, .purchasing),
             (.pending, .pending), (.success, .success):
            return true
        case (.failed(let a), .failed(let b)):
            return a == b
        default:
            return false
        }
    }
}
