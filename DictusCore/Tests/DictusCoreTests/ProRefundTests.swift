// DictusCore/Tests/DictusCoreTests/ProRefundTests.swift
// When the Pro hub offers "Request a refund", and for which transaction (#1224).
import XCTest
@testable import DictusCore

final class ProRefundTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func candidate(id: UInt64 = 1,
                           kind: ProRefundCandidate.Kind,
                           daysAgo: Double = 1,
                           isRevoked: Bool = false,
                           isFreeTrialOffer: Bool = false,
                           price: Decimal? = 39.99) -> ProRefundCandidate {
        ProRefundCandidate(transactionID: id,
                           kind: kind,
                           purchaseDate: now.addingTimeInterval(-daysAgo * 86_400),
                           isRevoked: isRevoked,
                           isFreeTrialOffer: isFreeTrialOffer,
                           price: price)
    }

    // MARK: - isRefundable

    func testPaidSubscriptionIsRefundable() {
        XCTAssertTrue(ProRefund.isRefundable(candidate(kind: .subscription)))
    }

    func testLifetimePurchaseIsRefundable() {
        XCTAssertTrue(ProRefund.isRefundable(candidate(kind: .lifetime, price: 149.99)))
    }

    func testNoTransactionIsNotRefundable() {
        XCTAssertFalse(ProRefund.isRefundable(nil))
    }

    /// The reverse trial is the app's own and creates no StoreKit transaction, so a user
    /// on it alone has no candidate at all.
    func testHouseTrialAloneOffersNoRefund() {
        XCTAssertNil(ProRefund.transactionToRefund(among: []))
    }

    func testAppleFreeTrialOfferIsNotRefundable() {
        XCTAssertFalse(ProRefund.isRefundable(candidate(kind: .subscription, isFreeTrialOffer: true, price: 0)))
        // Flagged as a free trial even if StoreKit gave no price.
        XCTAssertFalse(ProRefund.isRefundable(candidate(kind: .subscription, isFreeTrialOffer: true, price: nil)))
    }

    func testRevokedTransactionIsNotRefundable() {
        XCTAssertFalse(ProRefund.isRefundable(candidate(kind: .subscription, isRevoked: true)))
        XCTAssertFalse(ProRefund.isRefundable(candidate(kind: .lifetime, isRevoked: true)))
    }

    func testZeroPriceIsNotRefundable() {
        // A free offer code, for instance: nothing was charged.
        XCTAssertFalse(ProRefund.isRefundable(candidate(kind: .subscription, price: 0)))
    }

    func testUnknownPriceDoesNotHideTheButton() {
        XCTAssertTrue(ProRefund.isRefundable(candidate(kind: .subscription, price: nil)))
    }

    func testOtherProductKindIsNotRefundable() {
        XCTAssertFalse(ProRefund.isRefundable(candidate(kind: .other)))
    }

    // MARK: - transactionToRefund

    func testPicksThePaidSubscription() {
        XCTAssertEqual(ProRefund.transactionToRefund(among: [candidate(id: 42, kind: .subscription)]), 42)
    }

    func testPicksTheMostRecentRefundablePurchase() {
        let lifetime = candidate(id: 7, kind: .lifetime, daysAgo: 30, price: 149.99)
        let subscription = candidate(id: 9, kind: .subscription, daysAgo: 2)
        XCTAssertEqual(ProRefund.transactionToRefund(among: [lifetime, subscription]), 9)
        XCTAssertEqual(ProRefund.transactionToRefund(among: [subscription, lifetime]), 9)
    }

    func testSkipsAFreeTrialForAnOlderPaidPurchase() {
        let lifetime = candidate(id: 7, kind: .lifetime, daysAgo: 30, price: 149.99)
        let trial = candidate(id: 9, kind: .subscription, daysAgo: 2, isFreeTrialOffer: true, price: 0)
        XCTAssertEqual(ProRefund.transactionToRefund(among: [lifetime, trial]), 7)
    }

    func testOnlyFreeOrRevokedTransactionsOfferNothing() {
        let trial = candidate(id: 9, kind: .subscription, isFreeTrialOffer: true, price: 0)
        let revoked = candidate(id: 7, kind: .lifetime, isRevoked: true)
        XCTAssertNil(ProRefund.transactionToRefund(among: [trial, revoked]))
    }
}
