// DictusCore/Sources/DictusCore/Subscription/ProRefund.swift
// Whether the Pro hub offers "Request a refund", and for which transaction (#1224).
import Foundation

/// A Pro purchase, as the refund rule needs to see it (#1224).
///
/// WHY a mirror of StoreKit's facts rather than `Transaction`: the same reason as
/// `ProActiveSubscription`. DictusCore is linked by the keyboard extension, and a rule
/// written against StoreKit's types could not be tested without a StoreKit session.
/// `SubscriptionManager` reads the latest transaction of each owned product and fills
/// this in.
public struct ProRefundCandidate: Equatable, Sendable {

    /// What was bought.
    public enum Kind: Equatable, Sendable {
        /// The monthly or yearly auto-renewable subscription.
        case subscription
        /// The lifetime non-consumable.
        case lifetime
        /// Anything else StoreKit may list. Never refundable from the hub.
        case other
    }

    /// StoreKit's transaction id, the one Apple's refund sheet takes.
    public let transactionID: UInt64

    public let kind: Kind

    /// When this transaction was made: a renewal's date for a subscription.
    public let purchaseDate: Date

    /// Apple revoked it: already refunded, or Family Sharing withdrawn.
    public let isRevoked: Bool

    /// The transaction is an introductory free trial offer from Apple.
    public let isFreeTrialOffer: Bool

    /// What was charged, or nil when StoreKit did not say. Zero for any transaction
    /// that cost nothing, a free trial or a free offer code included.
    public let price: Decimal?

    public init(transactionID: UInt64,
                kind: Kind,
                purchaseDate: Date,
                isRevoked: Bool,
                isFreeTrialOffer: Bool,
                price: Decimal?) {
        self.transactionID = transactionID
        self.kind = kind
        self.purchaseDate = purchaseDate
        self.isRevoked = isRevoked
        self.isFreeTrialOffer = isFreeTrialOffer
        self.price = price
    }
}

/// The refund rule (#1224), as pure functions.
///
/// Only Apple can refund an App Store purchase; the app can only open Apple's refund
/// sheet for a transaction. The button exists so a paying customer finds that sheet
/// from the hub instead of writing to support. It must not appear where there is
/// nothing to refund: a sheet for a free trial would be a request Apple can only
/// refuse.
public enum ProRefund {

    /// Whether this transaction is one a customer can ask Apple to refund.
    ///
    /// - **A paid subscription or the lifetime:** yes.
    /// - **No transaction:** no. The reverse trial (`ProTrial`) is the app's own and
    ///   creates none, so a user on it alone never gets here with a candidate.
    /// - **Revoked:** no, it is already refunded or withdrawn.
    /// - **An Apple free trial offer, or anything that cost zero:** no, nothing was
    ///   charged. An unknown price (`nil`) does not block: StoreKit leaves it out on
    ///   some older transactions, and a paying customer must not lose the button over it.
    public static func isRefundable(_ candidate: ProRefundCandidate?) -> Bool {
        guard let candidate, !candidate.isRevoked, !candidate.isFreeTrialOffer else { return false }
        if let price = candidate.price, price <= 0 { return false }
        switch candidate.kind {
        case .subscription, .lifetime: return true
        case .other: return false
        }
    }

    /// The transaction the hub's "Request a refund" opens Apple's sheet for, or nil for
    /// no button.
    ///
    /// The most recent refundable purchase among the latest transaction of each product
    /// the user owns. A subscriber who also bought the lifetime is offered the more
    /// recent of the two; Apple's sheet names the purchase, so they see which one.
    public static func transactionToRefund(among candidates: [ProRefundCandidate]) -> UInt64? {
        candidates
            .filter(isRefundable)
            .max { $0.purchaseDate < $1.purchaseDate }?
            .transactionID
    }
}
