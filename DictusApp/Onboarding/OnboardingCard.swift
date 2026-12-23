// DictusApp/Onboarding/OnboardingCard.swift
// The onboarding's iPad frame: a card on the brand background, split in landscape (#1352).
import SwiftUI
import DictusCore

/// How the onboarding is framed in the current window (#1352, choice 7 of the iPad study).
///
/// - `page`: the whole window, as on every iPhone and in a narrow iPad window.
/// - `card`: the same page in a card, for an upright iPad window.
/// - `split`: a wide card with the page's picture (or its controls) on the left, its title,
///   text and buttons on the right.
///
/// WHY SPLIT IN LANDSCAPE: stacked, the language step needs about 770 pt and an iPad mini on
/// its side has 700, so the pinned Continue covered the last row of the keyboard preview.
/// Side by side, nothing sits under the button.
enum OnboardingLayout {
    case page
    case card
    case split

    /// WHY 860 AND NOT THE STUDY'S 680: the study drew the intro alone. At 680 the language
    /// step's keyboard preview runs under Continue, and at 800 the keyboard step's last link
    /// still does. One height for every step, so the card does not change size.
    private static let cardSize = CGSize(width: 540, height: 860)
    private static let splitSize = CGSize(width: 880, height: 540)
    /// The least room left around the card, and around it above an open keyboard.
    private static let margin: CGFloat = 16

    /// - Parameters:
    ///   - window: the whole window, safe areas and keyboard included. An open keyboard
    ///     leaves an upright iPad less high than wide, and must not turn the card.
    ///   - isWide: `AdaptiveLayout.isWide`.
    static func resolve(window: CGSize, isWide: Bool) -> OnboardingLayout {
        guard isWide else { return .page }
        let fitsSplit = window.width >= splitSize.width + margin * 2
        return window.width > window.height && fitsSplit ? .split : .card
    }

    /// The card's size in the room the window leaves it, nil for a full page. It gets
    /// shorter above an open keyboard and in a short window; the pages scroll or shrink.
    func size(in room: CGSize) -> CGSize? {
        let ideal: CGSize
        switch self {
        case .page: return nil
        case .card: ideal = Self.cardSize
        case .split: ideal = Self.splitSize
        }
        return CGSize(
            width: max(0, min(ideal.width, room.width - Self.margin * 2)),
            height: max(0, min(ideal.height, room.height - Self.margin * 2))
        )
    }

    /// Extra room above the top row, clear of the card's rounded corners.
    var topInset: CGFloat { self == .page ? 0 : 12 }

    /// Extra room under the Skip row, for the same reason.
    var bottomInset: CGFloat { self == .page ? 0 : 12 }

    /// Everything above a page's title: the top row and what is above it.
    var headerTop: CGFloat { topInset + OnboardingMetrics.topRowHeight }
}

private struct OnboardingLayoutKey: EnvironmentKey {
    static let defaultValue = OnboardingLayout.page
}

extension EnvironmentValues {
    /// Set by `OnboardingView`. A sheet and the app's own screens that borrow the shell's
    /// views stay on `.page`.
    var onboardingLayout: OnboardingLayout {
        get { self[OnboardingLayoutKey.self] }
        set { self[OnboardingLayoutKey.self] = newValue }
    }
}

// MARK: - Return key

/// Tells a press of Return from the repeats of a held one (#1352).
///
/// WHY: a held key sends its shortcut again and again, and each new page has a Continue
/// for it to press. Held for 0.6 s, Return ran past two screens.
@MainActor
final class OnboardingReturnKey {
    /// One for the whole flow: a press and its repeats land on different pages, or on the
    /// sheet and then on the page under it.
    static let shared = OnboardingReturnKey()

    /// Longer than the pause iOS makes before a held key starts repeating.
    private static let quietTime: TimeInterval = 0.6
    private var lastSeen: TimeInterval?

    /// True for a press, false for a repeat. Every repeat restarts the wait, so a key held
    /// for ten seconds still counts once.
    func isNewPress(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        defer { lastSeen = now }
        guard let lastSeen else { return true }
        return now - lastSeen > Self.quietTime
    }
}

/// What Return does on the page: its primary button's action, nil while it is dimmed.
///
/// WHY A PREFERENCE, READ BY THE PAGE'S CONTAINER, AND NOT A SHORTCUT ON THE BLUE BUTTON:
/// that would run the button's action, which cannot tell the key from a tap, and only the
/// key has repeats to ignore. A second, invisible button beside the blue one took its
/// accessibility identifier, and assistive technologies saw two buttons.
struct OnboardingReturnAction: PreferenceKey {
    static let defaultValue: (() -> Void)? = nil
    static func reduce(value: inout (() -> Void)?, nextValue: () -> (() -> Void)?) {
        value = nextValue() ?? value
    }
}

/// Runs the primary button of the page inside when Return is pressed.
///
/// Set on the onboarding and on its sheet, whose own Return then closes it. Elsewhere
/// `OnboardingPrimaryButton` keeps answering taps only.
struct OnboardingReturnContinues: ViewModifier {
    /// Runs instead of the page's button, while a popup is up: Return goes to the page
    /// even under an alert, and a shortcut on the alert's button never fires.
    var popupAction: (() -> Void)?

    func body(content: Content) -> some View {
        content.backgroundPreferenceValue(OnboardingReturnAction.self) { pageAction in
            // Two branches, so two buttons: with one, Return kept the page's action after
            // the popup came up, and moved the page on under it.
            if let popupAction {
                shortcut(popupAction)
            } else if let pageAction {
                shortcut(pageAction)
            }
        }
    }

    private func shortcut(_ action: @escaping () -> Void) -> some View {
        Button("") {
            if OnboardingReturnKey.shared.isNewPress() { action() }
        }
        .keyboardShortcut(.defaultAction)
        .opacity(0)
        .allowsHitTesting(false)
        // Out of the accessibility tree altogether: `accessibilityHidden` leaves a
        // nameless button that UI tests still find.
        .accessibilityRepresentation { EmptyView() }
    }
}

// MARK: - Window background

/// What the whole window shows behind the onboarding: the page colour, or the brand
/// gradient around the card.
struct OnboardingBackdrop: View {
    let layout: OnboardingLayout

    var body: some View {
        if layout == .page {
            Color.dictusBackground
        } else {
            LinearGradient(
                colors: [.dictusSwipeBackGradientStart, .dictusSwipeBackGradientEnd],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            // On light the gradient is white to the card's own grey: tinted with the
            // accent, so the card stands out.
            .overlay(Color(light: .dictusAccent.opacity(0.16), dark: .clear))
        }
    }
}

// MARK: - Card surface

/// The card behind and around the pages. Nothing in the `page` layout.
///
/// WHY ONE CHAIN OF MODIFIERS AND NO `if`: like `readableContentWidth()`, an `if` would
/// rebuild the page, and drop what is being typed, when the window crosses from compact
/// to regular.
struct OnboardingCardSurface: ViewModifier {
    let layout: OnboardingLayout

    private static let cornerRadius: CGFloat = 32

    func body(content: Content) -> some View {
        let isCard = layout != .page
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        content
            .overlay {
                // The line between the two halves. Not a tint on one of them: the intro's
                // videos are drawn on the page colour and would show their edges. Over the
                // page, because the Settings steps cover their Picture in Picture source
                // with the page colour.
                Color.primary.opacity(layout == .split ? 0.08 : 0)
                    .frame(width: 1)
                    .allowsHitTesting(false)
            }
            .background(isCard ? Color.dictusBackground : .clear)
            // The pages slide inside the card, not over the window.
            .clipShape(CardClip(cornerRadius: isCard ? Self.cornerRadius : nil))
            .overlay {
                shape
                    .strokeBorder(Color.primary.opacity(isCard ? 0.14 : 0), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .background {
                shape
                    .fill(isCard ? Color.dictusBackground : .clear)
                    .shadow(color: .black.opacity(isCard ? 0.18 : 0), radius: 30, y: 12)
            }
    }
}

/// The card's outline, or no clipping at all without a card.
private struct CardClip: Shape {
    let cornerRadius: CGFloat?

    func path(in rect: CGRect) -> Path {
        guard let cornerRadius else { return Path(rect.insetBy(dx: -10_000, dy: -10_000)) }
        return Path(roundedRect: rect, cornerRadius: cornerRadius, style: .continuous)
    }
}

// MARK: - Split page

/// A page in the `split` layout: `picture` on the left, `header` and `bottom` on the right.
struct OnboardingSplitPage<Picture: View, Header: View, Bottom: View>: View {
    /// Whether `picture` shrinks to the height it is given (`OnboardingFitToHeight`).
    /// Otherwise it is centred and scrolls when it is too tall.
    var pictureFits = false
    @ViewBuilder let picture: Picture
    @ViewBuilder let header: Header
    @ViewBuilder let bottom: Bottom

    static var pictureVerticalPadding: CGFloat { 24 }

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if pictureFits {
                    paddedPicture
                } else {
                    GeometryReader { geometry in
                        ScrollView {
                            paddedPicture
                                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            OnboardingSplitSide {
                header
            } bottom: {
                bottom
            }
        }
    }

    private var paddedPicture: some View {
        picture
            .padding(.horizontal, OnboardingMetrics.horizontalPadding)
            .padding(.vertical, Self.pictureVerticalPadding)
    }
}

/// The right half of a split page: the title and its text under the top row, the buttons
/// and the Skip row pinned to the bottom.
struct OnboardingSplitSide<Header: View, Bottom: View>: View {
    @ViewBuilder let header: Header
    @ViewBuilder let bottom: Bottom

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                header
                    .padding(.top, OnboardingMetrics.titleTopPadding)
                    .padding(.bottom, 16)
                    .padding(.horizontal, OnboardingMetrics.horizontalPadding)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 12) {
                bottom
                OnboardingSkipRow()
            }
            .padding(.horizontal, OnboardingMetrics.horizontalPadding)
            .padding(.bottom, OnboardingMetrics.buttonBottomPadding)
        }
        .padding(.top, OnboardingLayout.split.headerTop)
        .padding(.bottom, OnboardingLayout.split.bottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
