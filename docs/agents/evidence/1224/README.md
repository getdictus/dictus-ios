# Evidence for #1225 (#1224)

Debug build of `feature/1224-refund-request` at fd351bfd, iPhone 17 simulator, iOS 27.2, Xcode 27.2, French UI, StoreKit test environment (`SKTestSession` with `StoreKitConfig.storekit`), 2026-12-11.

The hub is the real `PaywallView`, put in the host app's window by a throwaway hosted test (not committed) that owns the `SKTestSession` and its own `SubscriptionManager` with the listeners on.

1. `01-trial-only-no-button.png`: in-app trial running, nothing bought. The hub shows the trial and the offers. No refund line.
2. `02-paid-yearly-refund-button.png`: yearly bought. « Dictus Pro annuel », « Gérer l'abonnement », then « Demander un remboursement » and « Apple examine les demandes de remboursement. »
3. `03-apple-refund-sheet.png`: Apple's refund sheet for the transaction `SubscriptionManager.refundableTransactionID` published: Dictus Pro Yearly, 39,99 €, « Environment: Xcode ». Opened by the test with `Transaction.beginRefundRequest(for:in:)`, **not by tapping the button**: `axe` taps did not reach the app hosted by XCTest (the refund line, Manage subscription and a feature card all stayed inert). The button opening the sheet is left to the device test.
4. `04-after-refund-pro-off.png`: after `SKTestSession.refundTransaction(identifier:)`, with no scan asked by the test: the hub is back to the offers.

Log of the refund in step 4 (`log stream`, subsystem `com.pivi.dictus`):

```
18:53:08.510 storeKit action=transactionUpdate details=product=solutions.pivi.dictus.pro.yearly id=0 env=Xcode expires=1828547496 revoked=1797011588
18:53:08.520 storeKit action=entitlementScan details=active=false source=none entitlements=none
```

The test printed `isPaid=false isProActive=false refundable=nil` after the refund. The same path is asserted by `DictusAppTests/SubscriptionRefundRevocationTests` (lifetime and yearly).
