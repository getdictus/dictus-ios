// DictusApp/Onboarding/OnboardingCard.swift
// The onboarding's iPad frame: a card on the brand background, split in landscape (#1352).
import GameController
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

private struct OnboardingPageStepKey: EnvironmentKey {
    static let defaultValue: OnboardingStep? = nil
}

extension EnvironmentValues {
    /// Set by `OnboardingView`. A sheet and the app's own screens that borrow the shell's
    /// views stay on `.page`.
    var onboardingLayout: OnboardingLayout {
        get { self[OnboardingLayoutKey.self] }
        set { self[OnboardingLayoutKey.self] = newValue }
    }

    /// The step a page was drawn for, which a page sliding out keeps. nil in a sheet.
    var onboardingPageStep: OnboardingStep? {
        get { self[OnboardingPageStepKey.self] }
        set { self[OnboardingPageStepKey.self] = newValue }
    }
}

// MARK: - Return key

/// Tells a press of Return from the repeats of a held one (#1352).
///
/// WHY: a held key sends its shortcut again and again, and each new page has a Continue
/// for it to press. Held for 0.6 s, Return ran past two screens.
///
/// WHY THE KEY ITSELF AND NOT A DELAY: a shortcut does not say whether it is a repeat, and
/// a delay long enough to cover a hold also swallows a quick second press. Each time the
/// key goes down, one shortcut counts; the repeats have no key-down of their own.
///
/// WHY IN EITHER ORDER: the key and the shortcut come from two frameworks that do not wait
/// for each other. On the simulator the key was up to 65 ms early or 8 ms late, and a short
/// tap was let go before its own shortcut came.
///
/// WHY `GCKeyboard`: it reports the key itself, whatever page, sheet or popup is up and
/// with nothing focused. The shortcut still decides where Return goes, so a menu or the
/// practice field keeps it.
@MainActor
final class OnboardingReturnKey {
    /// One for the whole flow: a press and its repeats land on different pages, or on the
    /// sheet and then on the page under it.
    static let shared = OnboardingReturnKey()

    /// How long one of the two waits for the other. Far more than the gap between them: it
    /// only forgets a press that went elsewhere, to the practice field or a dimmed button.
    private static let patience: TimeInterval = 1

    /// When the key went down, until a shortcut uses it.
    private var unusedPress: TimeInterval?
    /// A shortcut that came with no unused press: a repeat, or a press not reported yet.
    private var waiting: (action: () -> Void, since: TimeInterval)?
    private var observers: [NSObjectProtocol] = []

    /// Runs `action` if this shortcut is a press, now or as soon as the key is reported.
    ///
    /// - Parameter canSeeKey: whether the key is reported at all. Without it every
    ///   shortcut counts, or Return would do nothing.
    func shortcut(
        canSeeKey: Bool = GCKeyboard.coalesced != nil,
        at now: TimeInterval = ProcessInfo.processInfo.systemUptime,
        perform action: @escaping () -> Void
    ) {
        let isPress = unusedPress.map { now - $0 < Self.patience } ?? false
        unusedPress = nil
        if isPress || !canSeeKey {
            waiting = nil
            action()
        } else {
            waiting = (action, now)
        }
    }

    func pressed(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if let waiting, now - waiting.since < Self.patience {
            self.waiting = nil
            waiting.action()
        } else {
            unusedPress = now
        }
    }

    /// Ends a hold: its last repeat must not wait for the next press.
    func released() {
        waiting = nil
    }

    private func forget() {
        unusedPress = nil
        waiting = nil
    }

    /// Follows the key for as long as the onboarding is up.
    func startListening() {
        guard observers.isEmpty else { return }
        follow(GCKeyboard.coalesced)
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.follow(GCKeyboard.coalesced)
                }
            },
            // What happened to the key in another app says nothing here.
            center.addObserver(
                forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.forget() }
            }
        ]
    }

    func stopListening() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        for button in Self.buttons(of: GCKeyboard.coalesced) { button.pressedChangedHandler = nil }
        forget()
    }

    private func follow(_ keyboard: GCKeyboard?) {
        // Called on the main queue, `GCDevice.handlerQueue`'s default.
        for button in Self.buttons(of: keyboard) {
            button.pressedChangedHandler = { [weak self] _, _, isPressed in
                MainActor.assumeIsolated { isPressed ? self?.pressed() : self?.released() }
            }
        }
    }

    /// Return, and Enter on a numeric keypad.
    private static func buttons(of keyboard: GCKeyboard?) -> [GCControllerButtonInput] {
        [.returnOrEnter, .keypadEnter].compactMap { keyboard?.keyboardInput?.button(forKeyCode: $0) }
    }
}

/// What Return does on each page: its primary button's action, absent while it is dimmed.
///
/// WHY BY STEP: during a transition the page sliding out is still there. A second quick
/// press must act on the new page, never run the old page's action again.
///
/// WHY A PREFERENCE, READ BY THE PAGE'S CONTAINER, AND NOT A SHORTCUT ON THE BLUE BUTTON:
/// that would run the button's action, which cannot tell the key from a tap, and only the
/// key has repeats to ignore. A second, invisible button beside the blue one took its
/// accessibility identifier, and assistive technologies saw two buttons.
struct OnboardingReturnAction: PreferenceKey {
    static let defaultValue: [OnboardingStep?: () -> Void] = [:]
    static func reduce(value: inout [OnboardingStep?: () -> Void], nextValue: () -> [OnboardingStep?: () -> Void]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// Runs the primary button of the page inside when Return is pressed.
///
/// Set on the onboarding and on its sheet, whose own Return then closes it. Elsewhere
/// `OnboardingPrimaryButton` keeps answering taps only.
struct OnboardingReturnContinues: ViewModifier {
    /// The step on screen, nil in the sheet.
    var step: OnboardingStep?
    /// Runs instead of the page's button, while a popup is up: Return goes to the page
    /// even under an alert, and a shortcut on the alert's button never fires.
    var popupAction: (() -> Void)?

    func body(content: Content) -> some View {
        content.backgroundPreferenceValue(OnboardingReturnAction.self) { actions in
            // Two branches, so two buttons: with one, Return kept the page's action after
            // the popup came up, and moved the page on under it.
            if let popupAction {
                shortcut(popupAction)
            } else if let pageAction = actions[step] {
                shortcut(pageAction)
                    // One button per step, for the same reason.
                    .id(step)
            }
        }
    }

    private func shortcut(_ action: @escaping () -> Void) -> some View {
        Button("") {
            OnboardingReturnKey.shared.shortcut(perform: action)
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
