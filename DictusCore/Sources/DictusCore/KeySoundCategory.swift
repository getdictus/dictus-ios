// DictusCore/Sources/DictusCore/KeySoundCategory.swift
// The three kinds of key the keyboard gives feedback for.
import Foundation

/// Which kind of key was pressed, for its feedback: letter, delete or modifier.
///
/// The split comes from giellakbd-ios, where each kind had its own system sound, as on
/// Apple's keyboard. Since #1140 every kind plays the same system click
/// (`UIDevice.playInputClick()`, the only keyboard sound that follows Settings › Sounds &
/// Haptics › Keyboard Feedback › Sound), so the category no longer picks a sound. It still
/// says whether a key clicks at all (silent keys have none) and which keys give their own
/// haptic (delete gives it where the deletion happens, not here).
///
/// Lives in DictusCore rather than DictusKeyboard because the emoji panel (DictusCore)
/// reports its clicks with it, and the keyboard extension target has no test bundle. Same reasoning as `KeyboardAreaMode`
/// and `LayoutType`. The keyboard target keeps the other half of the decision: which
/// category a given key belongs to (`KeySound.category(for:)`).
public enum KeySoundCategory: String, Equatable, CaseIterable, Sendable {
    /// Character insertion — letters, digits, punctuation, the adaptive accent key.
    case letter
    /// Backspace, including each tick of an accelerated repeat.
    case delete
    /// Everything that is not text: shift, the symbol layers, space, return, emoji, globe.
    case modifier
}
