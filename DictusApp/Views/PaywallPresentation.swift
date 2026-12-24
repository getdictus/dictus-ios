// DictusApp/Views/PaywallPresentation.swift
// One way to open the paywall, shared by every entry point.
import SwiftUI
import DictusCore

extension View {
    /// Presents the paywall, or the Pro hub for someone who has Pro: over the whole screen
    /// on an iPhone and in a narrow iPad window, as a form sheet in a wide one (#1351).
    ///
    /// WHY modal rather than a push inside the tab's NavigationStack:
    /// the iOS 26 tab bar floats above scroll content instead of insetting it,
    /// so a pushed paywall had the tab bar sitting across its subscribe button.
    /// Hiding the bar for the duration of the push fixed that but moved the cost
    /// to the way back: the bar is only re-inserted once the pop animation has
    /// finished, and re-inserting it changes the safe area, so the screen behind
    /// visibly re-laid out — everything jumped upward a frame after landing.
    /// A cover never touches the tab bar at all, so the screen underneath is
    /// already whole when the paywall goes away.
    ///
    /// The purchase funnel is also the one place tab navigation should not be
    /// offered, which a cover gives for free rather than by suppression.
    ///
    /// WHY its own NavigationStack: the cover is presented outside the tab's
    /// stack, so the paywall would otherwise have no navigation bar to hang its
    /// close button on.
    ///
    /// Where the sidebar has a Dictus Pro page (`openProPage`), an entry point the user taps
    /// opens that page instead.
    ///
    /// `trialEnd` is set for the one presentation the app makes on its own, at the end
    /// of the reverse trial (#593, #837); every entry point the user taps keeps nil.
    func paywallCover(isPresented: Binding<Bool>, trialEnd: ProTrialEndPaywall? = nil) -> some View {
        modifier(ProEntryPresentation(isPresented: isPresented, trialEnd: trialEnd))
    }

    /// The paywall's container: a full-screen cover on an iPhone, a form sheet on an iPad.
    ///
    /// WHY on an iPad one sheet that adapts, and not a sheet or a cover chosen by width: a
    /// window resized with the paywall open would close one to open the other, and drop the
    /// chosen plan or a purchase under way.
    @ViewBuilder
    func paywallContainer<Paywall: View>(
        isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Paywall
    ) -> some View {
        if UIDevice.current.userInterfaceIdiom == .pad {
            // On a background view: the callers carry sheets of their own, and one sheet per
            // view is what SwiftUI honours.
            background {
                Color.clear.modifier(PaywallFormSheet(isPresented: isPresented, paywall: content))
            }
        } else {
            fullScreenCover(isPresented: isPresented, content: content)
        }
    }
}

/// `paywallCover`: the Dictus Pro page where there is one, the paywall's container elsewhere.
private struct ProEntryPresentation: ViewModifier {
    @Binding var isPresented: Bool
    let trialEnd: ProTrialEndPaywall?

    /// Whether the container is up. Decided once, when the entry is tapped: a purchase or a
    /// wider window makes the page available under an open paywall, which must stay.
    @State private var showsContainer = false

    @Environment(\.openProPage) private var openProPage

    func body(content: Content) -> some View {
        content
            .paywallContainer(isPresented: Binding(
                get: { showsContainer },
                set: {
                    showsContainer = $0
                    isPresented = $0
                }
            )) {
                NavigationStack {
                    PaywallView(trialEnd: trialEnd)
                }
            }
            .onChange(of: isPresented, initial: true) { _, isAsked in
                if isAsked, trialEnd == nil, let openProPage {
                    isPresented = false
                    openProPage()
                } else {
                    showsContainer = isAsked
                }
            }
    }
}

/// The iPad's sheet: a form in a wide window, the whole window in a narrow one.
private struct PaywallFormSheet<Paywall: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let paywall: () -> Paywall

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.isInPaywallForm) private var isInPaywallForm

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            paywall()
                .environment(\.isInPaywallForm, isInPaywallForm || AdaptiveLayout.isWide(horizontalSizeClass))
                .modifier(PaywallFormSizing())
                .presentationCompactAdaptation(.fullScreenCover)
        }
    }
}

/// A form at the usual text sizes, a page at the accessibility ones, where the plans are
/// rows again and need the width and the height. Before iOS 18 the system's own size.
private struct PaywallFormSizing: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.presentationSizing(PaywallSizing(isPage: dynamicTypeSize.isAccessibilitySize))
        } else {
            content
        }
    }
}

/// One type for both sizes, so a text size changed with the paywall open keeps its state.
@available(iOS 18, *)
private struct PaywallSizing: PresentationSizing {
    let isPage: Bool

    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        let base: any PresentationSizing = isPage ? .page : .form
        return base.proposedSize(for: root, context: context)
    }
}

/// The thank-you screen of one paywall (#1351).
///
/// WHY it knows who started the purchase: every paywall on screen observes the same
/// `purchaseState`, and there can be two. The iPad's Dictus Pro page stays up under the
/// end-of-trial sheet, and the trial hub under its offers.
struct PurchaseThankYou {
    private(set) var isShown = false

    /// Whether the purchase or the restore under way was started from this paywall.
    private var startedHere = false

    mutating func operationStarted() {
        startedHere = true
    }

    mutating func stateChanged(to state: PurchaseState) {
        guard state != .purchasing else { return }
        if state == .success, startedHere {
            isShown = true
        }
        startedHere = false
    }

    mutating func close() {
        isShown = false
    }
}

/// Selects the sidebar's Dictus Pro page (#1351).
struct OpenProPageAction {
    let open: () -> Void

    func callAsFunction() { open() }
}

extension EnvironmentValues {
    /// Set by `MainTabView` where the sidebar has a Dictus Pro page: a wide iPad window, for
    /// a user who has Pro. Nil everywhere else, where an entry point presents the paywall.
    @Entry var openProPage: OpenProPageAction?

    /// Whether the paywall is in its iPad form sheet. The size class cannot say it: a sheet's
    /// own is compact, as a narrow window's is.
    @Entry var isInPaywallForm = false
}

/// Whether the app shows an entry to Dictus Pro at all: Settings' Dictus Pro row and the
/// iPad sidebar's (#1174).
///
/// `paywallVisible` in Release; in Debug the forced entitlement (#460) also shows it, so
/// the hub that arranges Smart Modes stays reachable (`SettingsView.proManagementVisible`).
enum ProEntry {
    static var isVisible: Bool {
        #if DEBUG
        return PremiumFlags.paywallVisible || PremiumFlags.debugProEntitlementForced
        #else
        return PremiumFlags.paywallVisible
        #endif
    }
}
