import SwiftUI
import UIKit

/// The iPad layout rules, read in one place (#1168, iPad plan #783).
/// Narrow iPad windows use the compact layout, including when resized in Split View.
enum AdaptiveLayout {
    /// The widest a column of text and cards gets in a wide window.
    ///
    /// WHY 672 pt: it is UIKit's readable content width (`readableContentGuide`) on an iPad
    /// at the default text size, the width Apple's own apps keep their text to. The app's
    /// existing caps (560, 330, 280 pt) size one sheet or one illustration, not a screen.
    static let readableContentWidth: CGFloat = 672

    /// The paywall's column: checkmark lines, plans, button and footer (#1351).
    ///
    /// WHY 540 pt and not the readable width: it is the width of an iPad form sheet, where
    /// the validated design puts the paywall, and a price at the far end of a wider row
    /// reads apart from its plan.
    static let paywallContentWidth: CGFloat = 540

    /// The same column at the accessibility text sizes (`PaywallColumn`).
    static let paywallLargeTextContentWidth: CGFloat = 760

    /// The Pro hub's page: two feature cards side by side, each about as wide as the
    /// single one is on an iPhone (#1351).
    static let proHubContentWidth: CGFloat = 760

    /// A full-width iPhone button standing alone under wider content (#1351).
    static let primaryButtonWidth: CGFloat = 380

    /// Whether the window is wide enough for the iPad layout.
    ///
    /// WHY the idiom as well as the size class: a large iPhone in landscape (Plus, Pro Max)
    /// also reports a regular width, and the iPhone layout must not change.
    @MainActor
    static func isWide(_ horizontalSizeClass: UserInterfaceSizeClass?) -> Bool {
        horizontalSizeClass == .regular && UIDevice.current.userInterfaceIdiom == .pad
    }
}

/// The measures of Home's cards: compact on every iPhone (#1440), as designed on an iPad, which
/// closes up only in a wide window too short for its gaps (#1375).
///
/// WHY the idiom alone and no size: Home must not change from one dictation to the next, nor
/// when an iPhone Duo opens. An iPad in a narrow window keeps the iPad's measures.
struct HomeCardsLayout: Equatable {
    var spacing: CGFloat = 24
    var logoHeight: CGFloat = 60
    var logoTopPadding: CGFloat = 8
    /// The active model on one line when it fits, and the last transcription on two lines,
    /// whose room is kept for a shorter text.
    var isCompact = false

    static func resolve(idiom: UIUserInterfaceIdiom, isTight: Bool) -> HomeCardsLayout {
        guard idiom == .phone || isTight else { return HomeCardsLayout() }
        return HomeCardsLayout(spacing: 12, logoHeight: 44, logoTopPadding: 0, isCompact: idiom == .phone)
    }
}

/// Caps the content at `maxWidth` and centres it, in a wide window only.
///
/// WHY one chain of frames and no `if`: an `if` would swap the view for another one when
/// the window crosses from compact to regular (a Split View resize), dropping its state
/// (scroll position, text being typed). Here the view stays the same, only the frames
/// change, and a frame whose bounds are all `nil` takes its content's size, so in a
/// compact window the content lays out exactly as without the modifier.
private struct CappedContentWidth: ViewModifier {
    let maxWidth: CGFloat

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        let isWide = AdaptiveLayout.isWide(horizontalSizeClass)
        content
            .frame(maxWidth: isWide ? maxWidth : nil)
            // Takes the whole width back around the capped column, so the column sits in
            // the middle and a background attached after this still fills the window.
            .frame(maxWidth: isWide ? .infinity : nil)
    }
}

extension View {
    /// Pointer input works in compact iPad windows too.
    @MainActor @ViewBuilder
    func iPadCardHover() -> some View {
        if UIDevice.current.userInterfaceIdiom == .pad {
            contentShape(.hoverEffect, RoundedRectangle(cornerRadius: 16))
                .hoverEffect(.highlight)
        } else {
            self
        }
    }

    /// The content at Apple's readable width, centred, on an iPad in a regular-width
    /// window; unchanged everywhere else (`AdaptiveLayout`).
    func readableContentWidth() -> some View {
        cappedContentWidth(AdaptiveLayout.readableContentWidth)
    }

    /// The same with another cap, for a screen or a button narrower or wider than text.
    func cappedContentWidth(_ maxWidth: CGFloat) -> some View {
        modifier(CappedContentWidth(maxWidth: maxWidth))
    }
}
