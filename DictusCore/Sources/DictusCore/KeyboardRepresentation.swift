// DictusCore/Sources/DictusCore/KeyboardRepresentation.swift
// Whether an appearance is iOS putting the same keyboard back after a rotation (#1200).
import Foundation

/// Tells a real new appearance of the keyboard from iOS re-presenting it after a rotation,
/// a fold or an unfold (#1200).
///
/// An appearance opens on the letters on purpose (#889). But after some rotations iOS
/// takes the keyboard off screen and puts the same controller straight back: on the iPhone
/// Duo, every turn of the open panel, and about one turn of the folded device in two. That
/// second `viewWillAppear` was taken for a new appearance, so it sent 123 and `#+=` back to
/// the letters right after #982's rebuild had kept them. Measured on the iPhone Duo
/// simulator (iOS 27.2), the re-presentation always looks like this:
///
/// ```
/// 12:23:29.491 viewWillTransition to=528x268 onScreen=true
/// 12:23:29.517 reloadLayout_begin rebuild=transition keptPage=symbols1
/// 12:23:29.858 viewDidDisappear … hasWindow=false
/// 12:23:29.860 viewWillAppear_entry          ← same controller, 2 ms later
/// ```
///
/// A real new appearance — the keyboard hidden and shown again, in this field or another —
/// comes seconds after the disappearance, from a user's tap, and with no rotation just
/// before it. So both conditions are required: a size transition shortly before, and the
/// disappearance just before. Either alone is not enough: a transition alone would also
/// cover a user who turns the phone and then hides the keyboard, and a short gap alone
/// might match iOS swapping input views on a field change, which keeps its reset.
///
/// The windows are generous against the measured timings (transition → appearance
/// 0.37–0.64 s, disappearance → appearance 2–5 ms on the simulator), because a real device
/// under load is slower, and because hiding and re-showing a keyboard by hand inside half
/// a second, within two seconds of a rotation, is not something a user does.
public enum KeyboardRepresentation {
    /// How long after a size transition began an appearance can still be its re-presentation.
    public static let transitionWindow: TimeInterval = 2
    /// How long the keyboard can have been off screen for the appearance to be a re-presentation.
    public static let disappearanceWindow: TimeInterval = 0.5

    /// Whether this appearance is the same keyboard put back after a rotation, fold or unfold.
    ///
    /// - Parameters:
    ///   - sinceTransition: seconds since this controller's last `viewWillTransition`, nil if none.
    ///   - sinceDisappearance: seconds since this controller's last `viewDidDisappear`, nil if none.
    public static func isRepresentation(sinceTransition: TimeInterval?, sinceDisappearance: TimeInterval?) -> Bool {
        guard let sinceTransition, let sinceDisappearance else { return false }
        return (0...transitionWindow).contains(sinceTransition)
            && (0...disappearanceWindow).contains(sinceDisappearance)
    }

    /// What kind of rebuild this appearance stands for: `.transition` for a re-presentation,
    /// which keeps the page like the rotation it follows, `.appearance` otherwise (#889).
    public static func rebuild(sinceTransition: TimeInterval?, sinceDisappearance: TimeInterval?) -> KeyboardRebuild {
        isRepresentation(sinceTransition: sinceTransition, sinceDisappearance: sinceDisappearance)
            ? .transition : .appearance
    }
}
