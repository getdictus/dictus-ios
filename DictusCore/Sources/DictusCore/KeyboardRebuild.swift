// DictusCore/Sources/DictusCore/KeyboardRebuild.swift
// Why the key grid is rebuilt, and whether the page the user was on survives it (#982).

/// Why the keyboard's key grid is being rebuilt.
///
/// A rebuild replaces the grid view, and a new grid view starts on the letters. Since
/// #982 a rotation, a fold or an unfold rebuilds the grid even with the number row off
/// (the grid height differs between orientations), so without this a user on 123,
/// on `#+=` or in caps lock was sent back to plain letters by turning the phone.
/// Apple's keyboard keeps the page and caps lock across a rotation; so does this one.
///
/// WHY only `.transition` keeps the page:
/// - an appearance goes back to the letters on purpose (#889);
/// - a language, layout or globe change draws other keys, and the user asked for it
///   from the letters anyway.
///
/// The page type is the keyboard's own (`KeyboardPage`, vendored in DictusKeyboard), so
/// it is generic here and the rule stays testable without UIKit.
public enum KeyboardRebuild: String, Sendable, CaseIterable {
    /// A rotation, fold or unfold with the keyboard up (`viewWillTransition`), and the
    /// re-presentation iOS follows some of them with (#1200, `KeyboardRepresentation`).
    case transition
    /// The keyboard appearing (`viewWillAppear`, `viewDidAppear`), other than a re-presentation.
    case appearance
    /// A language, layout or globe change.
    case keysChanged

    /// Whether the page on screen before the rebuild is put back on the new grid.
    public var keepsPage: Bool { self == .transition }

    /// The page to set on the new grid, or nil to leave it on its default (the letters).
    public func pageToRestore<Page>(_ previous: Page?) -> Page? {
        keepsPage ? previous : nil
    }
}
