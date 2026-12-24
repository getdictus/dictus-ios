// DictusApp/Views/ProHubSections.swift
// The Dictus Pro hub's pieces for users who have Pro: hero, active feature cards, and the membership block (#216).
import SwiftUI
import StoreKit
import DictusCore

/// The Dictus Pro brand hero: app-icon style tile (fixed dark gradient from the brand
/// kit) with a blue glow, and the gradient title. The hub adds its tagline; the
/// paywall, whose headline follows right under it, does not (#913).
///
/// WHY both screens open on it: the small wordmark #913 first put in the bar left
/// both the hub and the paywall unbalanced on device (Pierre). The large logo is the
/// one Dictus Pro already had.
/// Glow uses the double-shadow pattern (tight + wide) from SwipeBackOverlayView.
struct ProHubHero: View {
    var showsTagline = true

    /// A smaller tile and title, for the paywall on an iPhone SE.
    var compact = false

    var body: some View {
        VStack(spacing: compact ? 6 : 12) {
            // The tile is the app icon itself (square, continuous corners, same
            // ratios); only the glow below belongs to this screen.
            DictusIconTile(logoHeight: compact ? 26 : 48)
                .shadow(color: Color.dictusAccent.opacity(0.7), radius: compact ? 7 : 10)
                .shadow(color: Color.dictusAccent.opacity(0.4), radius: compact ? 14 : 20)

            Text("Dictus Pro")
                .font(.system(compact ? .title2 : .largeTitle, design: .rounded, weight: .bold))
                .dictusAccentTitle()

            if showsTagline {
                Text("Your voice, unlimited")
                    .font(.dictusBody)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.top, compact ? 2 : 8)
        .accessibilityElement(children: .combine)
    }
}

/// The hub's feature cards: two by two in a wide iPad window, one under the other
/// everywhere else (#1351).
///
/// WHY one column again at the accessibility text sizes: half the page leaves the
/// feature names a few letters per line there.
struct ProHubFeatureGrid<Card: View>: View {
    @ViewBuilder let card: (ProFeature) -> Card

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let spacing: CGFloat = 10

    var body: some View {
        if AdaptiveLayout.isWide(horizontalSizeClass) && !dynamicTypeSize.isAccessibilitySize {
            // `Grid` and not `LazyVGrid`: it offers every card its row's height, so two
            // cards side by side end at the same line.
            Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
                ForEach(Array(stride(from: 0, to: features.count, by: 2)), id: \.self) { start in
                    GridRow {
                        ForEach(features[start..<min(start + 2, features.count)], id: \.self, content: card)
                    }
                }
            }
        } else {
            VStack(spacing: spacing) {
                ForEach(features, id: \.self, content: card)
            }
        }
    }

    private var features: [ProFeature] { ProFeature.allCases }
}

/// A feature card for someone who has the feature: trial, subscriber, or the DEBUG
/// forced entitlement (#216 decisions 4 and 5, amended after the first device test).
///
/// **A standard iOS Settings row**: the feature, its state as a value ("On" / "Off",
/// as Settings > Bluetooth writes it), a chevron. No switch here. A chevron and a
/// switch on one row is not an iOS pattern, and the maintainer's verdict on device
/// was "don't reinvent the wheel". The switch lives at the top of the screen the
/// row opens (`ProFeatureSwitchSection`).
///
/// **Always opens**, switched off included: that screen is where the switch is.
struct ProHubFeatureCard: View {
    let feature: ProFeature

    /// `FeatureGate.isAvailable(feature)`, the single predicate (decision 5). Passed in
    /// rather than read here so the caller decides when it is re-read.
    let isAvailable: Bool

    /// Pushes the feature's screen onto the hub's stack.
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: feature.icon)
                    .font(.title3)
                    .foregroundColor(iconColor)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(feature.displayName))
                        .font(.dictusBody.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(LocalizedStringKey(feature.paywallDescription))
                        .font(.dictusCaption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    // Kept on the active card too: a user on a device that cannot
                    // run Smart Modes still owns the switch and the mode list, which
                    // is durable across phones (see `SmartModeListView`), and the
                    // line is what says why nothing happens in the keyboard.
                    if !feature.isSupportedByThisDevice {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 10))
                            // No line limit and a vertical fixed size (#846): beside the
                            // state value the line has little width, and the French takes
                            // three lines there. Any limit truncated it.
                            Text("\(DeviceNoun.current) with Apple Intelligence")
                                .font(.dictusCaption)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundColor(.secondary)
                        .padding(.top, 2)
                    }
                }

                Spacer(minLength: 8)

                stateValue
                    .font(.dictusBody)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)

                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(12)
            // As tall as its neighbour in the iPad grid; its own height in a column.
            .frame(maxHeight: .infinity)
            .dictusGlass()
            // The whole card is the target, Spacer included.
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(GlassPressStyle(pressedScale: 0.97))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var stateValue: Text {
        isAvailable ? Text("On") : Text("Off")
    }

    private var iconColor: Color {
        switch feature {
        case .smartMode: return .dictusAccent
        case .history, .vocabulary, .voiceNotes: return .dictusAccentHighlight
        }
    }
}

/// Feature card with SF Symbol icon, title, and description, for someone who does not have
/// the feature. Non-interactive (informational only per UI-SPEC). Compact metrics so the plan
/// cards stay above the fold on a 6.1-inch screen. Moved out of `PaywallView` unchanged
/// (#1351), so that type stays under its length limit.
struct ProHubFeatureSummary: View {
    let feature: ProFeature

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: feature.icon)
                .font(.title3)
                .foregroundColor(iconColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(feature.displayName))
                    .font(.dictusBody.weight(.semibold))
                Text(LocalizedStringKey(feature.paywallDescription))
                    .font(.dictusCaption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)

                if !feature.isSupportedByThisDevice {
                    unsupportedNotice
                }
            }

            Spacer()
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .dictusGlass()
        // Dimmed, not hidden, and not disabled: the card is still a truthful part of
        // what Pro contains, and the sentence under it is the point.
        .opacity(feature.isSupportedByThisDevice ? 1 : 0.7)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spokenLabel)
    }

    /// The line that makes a paywall honest on a device that cannot run the feature
    /// (#79).
    ///
    /// **This is a review risk before it is a UX one.** Apple Foundation Models needs
    /// an iPhone 15 Pro or later on iOS 26; Dictus supports iOS 17 up, so most of the
    /// installed base is in this state permanently, and #268 closed the only
    /// alternative backend `wontfix`. A reviewer on a device without Apple
    /// Intelligence, facing a paywall that advertises a feature their hardware cannot
    /// deliver, is a rejection for misleading metadata — and the App Review device on
    /// #207 was an iPad Air.
    ///
    /// WHY the card is marked rather than removed, which #79 left open: a paywall
    /// that silently contains different things on different phones is one nobody can
    /// screenshot for review or reason about in a support thread, and a user who
    /// upgrades their iPhone would never learn the feature had been there all along.
    /// Marking says the same true thing to everyone. Pro still sells on History and
    /// Vocabulary, which is exactly what #79 decided.
    ///
    /// #922 kept the mark when it gave these devices the trial, and shortened it to the
    /// one fact that matters to the buyer: Smart Modes need an iPhone with Apple
    /// Intelligence. A model list ("iPhone 15 Pro or later") goes stale with every
    /// release and was already wrong for the iPhone 16e.
    private var unsupportedNotice: some View {
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10))

            Text("\(DeviceNoun.current) with Apple Intelligence")
                .font(.dictusCaption)
                .lineLimit(2)
        }
        .foregroundColor(.secondary)
        .padding(.top, 2)
    }

    /// Each part goes through the catalog first (#279): `ProFeature`'s strings are
    /// English keys, and `accessibilityLabel(_:)` reads a `String` verbatim, so the
    /// combined label was the one English line on a French paywall.
    private var spokenLabel: String {
        let name = String(localized: String.LocalizationValue(feature.displayName))
        let description = String(localized: String.LocalizationValue(feature.paywallDescription))
        guard let notice = feature.unsupportedNotice else {
            return "\(name): \(description)"
        }
        return "\(name): \(description). \(String(localized: String.LocalizationValue(notice)))"
    }

    /// Icon color per feature (Smart Mode = accent, others = accent highlight; #789).
    private var iconColor: Color {
        switch feature {
        case .smartMode: return .dictusAccent
        case .history, .vocabulary, .voiceNotes: return .dictusAccentHighlight
        }
    }
}

/// The feature's switch, as the first section of the screen a hub card opens (#216
/// decision 4, amended). Bound to `feature.settingsKey` in the App Group, so the
/// keyboard reads the same answer (#401).
///
/// WHY `ProFeatureSwitches` and not `@AppStorage`: the screen dims its content from
/// the same value and the hub row shows it, and property wrappers on one key, each
/// on its own `UserDefaults` instance, did not redraw together on the simulator.
/// One owner, observed by all three.
///
/// WHY the footer only speaks when the switch is off: on, the screen below says what
/// the feature does. Off, the content under it is dimmed and locked
/// (`proFeatureContent(isAvailable:)`), and the user is owed why, and that nothing
/// was deleted.
struct ProFeatureSwitchSection: View {
    let feature: ProFeature

    @ObservedObject private var switches = ProFeatureSwitches.shared

    init(feature: ProFeature) {
        self.feature = feature
    }

    private var isOn: Bool {
        switches.isOn(feature)
    }

    var body: some View {
        Section {
            Toggle(isOn: Binding(
                get: { switches.isOn(feature) },
                set: { switches.set(feature, isOn: $0) }
            )) {
                Text(LocalizedStringKey(feature.displayName))
            }
            .tint(.dictusAccent)
        } footer: {
            if !isOn {
                offFooter
            }
        }
    }

    private var offFooter: Text {
        switch feature {
        case .smartMode:
            return Text("Smart Modes are off. Your modes are kept for when you turn them back on.")
        case .vocabulary:
            return Text("Vocabulary is off. Your terms are kept, and replace nothing until you turn it back on.")
        case .history:
            return Text("History is off: new dictations are not saved. Those already saved are kept.")
        case .voiceNotes:
            return Text("Voice notes are off: a voice message shared to Dictus is not transcribed. Your settings are kept.")
        }
    }
}

extension View {
    /// The content under a feature's switch: visible but dimmed and not editable while
    /// the feature is off (#216 decision 5). A list under a switched-off feature
    /// would edit rules nothing applies.
    ///
    /// - Parameter isAvailable: `FeatureGate.isAvailable(feature)`, the one predicate.
    ///
    /// WHY hit-testing as well as `disabled`: a row button drawn with a custom button
    /// style still opened on tap under `disabled` alone (History, on the simulator).
    func proFeatureContent(isAvailable: Bool) -> some View {
        disabled(!isAvailable)
            .allowsHitTesting(isAvailable)
            .opacity(isAvailable ? 1 : ProFeatureDimming.opacity)
    }
}

/// How far the content of a switched-off feature fades.
enum ProFeatureDimming {
    static let opacity = 0.45
}

/// The hub's bottom block for someone who is not being sold anything: what they own,
/// and the way to manage it (#216 decision 2).
///
/// Replaces the "Dictus Pro Active" card #78 left on the subscribed paywall, which
/// was the only thing under the features and said nothing a subscriber could act on.
struct ProHubMembershipCard: View {
    let block: ProHubBottomBlock

    /// Re-reads StoreKit when Apple's sheet closes: turning auto-renew off there
    /// changes the renewal info without producing a transaction, and StoreKit can
    /// hand it over a few seconds late (`SubscriptionManager.recheckAfterManageSheet`).
    let refresh: () -> Void

    /// The "Upgrade to lifetime" row (#216 decision 15), or nil. Decided by
    /// `ProLifetimeUpgrade.offer`: monthly and yearly subscribers only.
    var upgrade: ProLifetimeUpgrade?

    /// The lifetime product's `displayPrice`, from StoreKit, never written here. The
    /// purchasable row stays hidden while it has not loaded (a price-less upgrade
    /// cannot be bought); the "cancel first" line does not need it.
    var lifetimePrice: String?

    /// Whether a purchase is in flight, to show progress in place of the chevron.
    var isPurchasing = false

    /// Starts the lifetime purchase. Apple's own sheet is the confirmation. Only ever
    /// called from the purchasable shape of the row.
    var buyLifetime: () -> Void = {}

    /// The transaction "Request a refund" opens Apple's sheet for, or nil for no
    /// button (#1224). Decided by `ProRefund.transactionToRefund`: only a paid
    /// subscription or the lifetime, never a trial.
    var refundTransactionID: UInt64?

    /// Called when Apple's refund sheet closes, with its result.
    var refundSheetClosed: (Result<StoreKit.Transaction.RefundRequestStatus, StoreKit.Transaction.RefundRequestError>) -> Void = { _ in }

    @State private var showsManageSheet = false
    @State private var showsRefundSheet = false

    var body: some View {
        Group {
            switch block {
            case .subscription(let subscription):
                card(title: planTitle(subscription.period), detail: dateLine(subscription), managed: true,
                     showsUpgrade: true)
            case .lifetime(let alsoSubscribed):
                // After an upgrade, or a lifetime bought elsewhere on top of a
                // subscription: the subscription is still billed, said plainly, with
                // the way to stop it. No refund or proration promised: that is Apple's.
                card(
                    title: Text("Dictus Pro Lifetime"),
                    detail: alsoSubscribed == nil
                        ? Text("One-time purchase")
                        : Text("Your subscription is still billed. To stop it, cancel it in Manage subscription. Your lifetime purchase stays."),
                    managed: alsoSubscribed != nil
                )
            case .paidPlanPending:
                card(title: Text("Dictus Pro Active"), detail: nil, managed: false, loading: true)
            case .paidPlanUnknown:
                card(title: Text("Dictus Pro Active"), detail: nil, managed: true)
            case .entitledWithoutPurchase:
                debugForcedNotice
            case .offers:
                // Never routed here: the offers are the paywall's own block.
                EmptyView()
            }
        }
        .manageSubscriptionsSheet(isPresented: $showsManageSheet)
        .onChange(of: showsManageSheet) { _, isShown in
            if !isShown {
                refresh()
            }
        }
        .modifier(RefundSheet(transactionID: refundTransactionID,
                              isPresented: $showsRefundSheet,
                              onDismiss: refundSheetClosed))
    }

    private func card(title: Text, detail: Text?, managed: Bool, loading: Bool = false,
                      showsUpgrade: Bool = false) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(.dictusSuccess)

                VStack(alignment: .leading, spacing: 2) {
                    title
                        .font(.dictusSubheading)
                    if let detail {
                        detail
                            .font(.dictusCaption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 0)

                if loading {
                    ProgressView()
                }
            }
            .accessibilityElement(children: .combine)

            if managed {
                Button {
                    showsManageSheet = true
                } label: {
                    Text("Manage subscription")
                        .font(.dictusSubheading)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundColor(.dictusAccent)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.dictusAccent.opacity(0.12))
                        )
                }
                .buttonStyle(GlassPressStyle())
                .cappedContentWidth(AdaptiveLayout.primaryButtonWidth)
            }

            if refundTransactionID != nil {
                refundRow
            }

            // The purchasable row needs the lifetime price; the "cancel first" line
            // does not, and must not vanish with a product that failed to load: it is
            // the renewing subscriber's only guidance toward the lifetime.
            if showsUpgrade, let upgrade, !upgrade.isPurchasable || lifetimePrice != nil {
                upgradeRow(upgrade, price: lifetimePrice)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .dictusGlass()
    }

    /// The lifetime upgrade, under Manage subscription and quieter than it: a plain
    /// row with a hairline above, no fill, no badge (decision 15).
    ///
    /// Two shapes (decision 15, amended 2026-10-05). While the subscription renews it
    /// is a line, not a button: the lifetime is never sold over a subscription that
    /// would keep billing, and the way forward is the Manage subscription button right
    /// above. Once the subscription is cancelled it becomes the purchase, with the
    /// price. The switch between the two follows `ownership`, so a cancellation made
    /// in Apple's sheet turns the row into a button with nothing reopened.
    @ViewBuilder
    private func upgradeRow(_ upgrade: ProLifetimeUpgrade, price: String?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()

            if upgrade.isPurchasable, let price {
                Button(action: buyLifetime) {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Upgrade to lifetime")
                                .font(.dictusBody.weight(.semibold))
                                .foregroundColor(.dictusAccent)
                            Text("\(price), one payment")
                                .font(.dictusCaption)
                                .foregroundColor(.secondary)
                        }
                        Spacer(minLength: 8)
                        if isPurchasing {
                            ProgressView()
                        } else {
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isPurchasing)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Upgrade to lifetime")
                        .font(.dictusBody.weight(.semibold))
                        .foregroundColor(.secondary)
                    Text("To switch to lifetime, first cancel your subscription in Manage subscription.")
                        .font(.dictusCaption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// "Request a refund" (#1224): a plain text button under Manage subscription, with
    /// one line saying who decides. Quieter than Manage subscription and not hidden:
    /// a customer looking for a refund finds it, and nobody is pushed toward one.
    private var refundRow: some View {
        VStack(spacing: 4) {
            Button {
                showsRefundSheet = true
            } label: {
                Text("Request a refund")
                    .font(.dictusBody)
                    .foregroundColor(.dictusAccent)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("proHub.requestRefund")

            Text("Apple reviews refund requests.")
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private func planTitle(_ period: ProPlanPeriod) -> Text {
        switch period {
        case .monthly: return Text("Dictus Pro Monthly")
        case .yearly: return Text("Dictus Pro Yearly")
        case .unlabelled: return Text("Dictus Pro Active")
        }
    }

    /// "Renews on …", "Ends on …" after a cancellation, or a neutral line when the
    /// renewal info could not be read: claiming a renewal that will not happen is the
    /// one wrong answer here.
    private func dateLine(_ subscription: ProActiveSubscription) -> Text? {
        guard let end = subscription.periodEnd else { return nil }
        let date = end.formatted(date: .long, time: .omitted)
        switch subscription.willAutoRenew {
        case true?: return Text("Renews on \(date)")
        case false?: return Text("Ends on \(date)")
        case nil: return Text("Current period ends on \(date)")
        }
    }

    /// What the hub says under the DEBUG forced entitlement (#460, #577): nothing is
    /// sold, and the maintainer is told why. Compiled out of Release, where this state
    /// cannot occur (`ProHub.bottomBlock`).
    @ViewBuilder
    private var debugForcedNotice: some View {
        #if DEBUG
        Text(verbatim: "Pro is forced on by the Developer switch in Settings. Nothing is for sale in this build. Debug builds only.")
            .font(.dictusCaption)
            .foregroundColor(.orange)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .dictusGlass()
        #else
        EmptyView()
        #endif
    }
}

/// Apple's refund sheet for one transaction (#1224), attached only while there is a
/// transaction to refund.
///
/// WHY a modifier: `refundRequestSheet(for:)` takes a transaction id, not an optional,
/// and the card exists for owners with nothing refundable too.
private struct RefundSheet: ViewModifier {
    let transactionID: UInt64?
    @Binding var isPresented: Bool
    let onDismiss: (Result<StoreKit.Transaction.RefundRequestStatus, StoreKit.Transaction.RefundRequestError>) -> Void

    func body(content: Content) -> some View {
        if let transactionID {
            content.refundRequestSheet(for: transactionID, isPresented: $isPresented, onDismiss: onDismiss)
        } else {
            content
        }
    }
}
