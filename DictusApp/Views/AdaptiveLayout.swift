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

    /// Whether the window is wide enough for the iPad layout.
    ///
    /// WHY the idiom as well as the size class: a large iPhone in landscape (Plus, Pro Max)
    /// also reports a regular width, and the iPhone layout must not change.
    @MainActor
    static func isWide(_ horizontalSizeClass: UserInterfaceSizeClass?) -> Bool {
        horizontalSizeClass == .regular && UIDevice.current.userInterfaceIdiom == .pad
    }
}

/// Caps the content at the readable width and centres it, in a wide window only.
///
/// WHY one chain of frames and no `if`: an `if` would swap the view for another one when
/// the window crosses from compact to regular (a Split View resize), dropping its state
/// (scroll position, text being typed). Here the view stays the same, only the frames
/// change, and a frame whose bounds are all `nil` takes its content's size, so in a
/// compact window the content lays out exactly as without the modifier.
private struct ReadableContentWidth: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        let isWide = AdaptiveLayout.isWide(horizontalSizeClass)
        content
            .frame(maxWidth: isWide ? AdaptiveLayout.readableContentWidth : nil)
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
        modifier(ReadableContentWidth())
    }
}
