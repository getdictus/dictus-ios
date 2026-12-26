// DictusKeyboard/DictusKeyboardBridge+Shift.swift
// The shift key, and the iPad's caps lock key (#1355).

import Foundation
import DictusCore

extension DictusKeyboardBridge {

    /// Handle single shift tap: cycle through normal -> shifted -> normal.
    /// Double-tap within 300ms activates caps lock.
    ///
    /// WHY we handle double-tap here AND in didTriggerDoubleTap:
    /// The GiellaKeyboardView fires didTriggerDoubleTap for keys with supportsDoubleTap,
    /// but we also detect it here as a fallback because the timing can differ between
    /// the gesture recognizer and our manual tracking. Both paths lead to .capslock.
    func handleShift() {
        guard let kbView = keyboardView else { return }

        if shiftDoubleTap.isSecondTap(at: Date.timeIntervalSinceReferenceDate) {
            // Double-tap -> caps lock
            kbView.page = .capslock
            isManualShift = false
            return
        }

        // Single tap: toggle between normal and shifted
        switch kbView.page {
        case .normal:
            isManualShift = true
            kbView.page = .shifted
        case .shifted:
            kbView.page = .normal
            isManualShift = false
        case .capslock:
            kbView.page = .normal
            isManualShift = false
        default:
            // On symbols pages, shift doesn't do anything
            break
        }
    }

    /// Shift, a letter, shift is two single taps, however fast (#1355).
    func endShiftDoubleTap(with key: KeyDefinition) {
        if key.type != .shift { shiftDoubleTap.reset() }
    }

    /// The iPad's caps lock key (#1355): on at the first tap, off at the next. The same page
    /// as a double tap on shift, so a tap on shift turns it off too.
    func handleCapsLock() {
        guard let kbView = keyboardView else { return }
        kbView.page = kbView.page == .capslock ? .normal : .capslock
        isManualShift = false
        shiftDoubleTap.reset()
    }
}
