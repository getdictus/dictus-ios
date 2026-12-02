// DictusKeyboard/KeyboardMetrics.swift
// Keyboard layout constants and feedback types. Extracted from LegacyCompat.swift (Phase 21).
// Used by DictusKeyboardBridge and the keyboard views.

import SwiftUI
import UIKit
import DictusCore

// MARK: - Device Class (from old KeyButton.swift)

/// Device class for adaptive keyboard layout.
enum DeviceClass {
    case compact    // iPhone SE
    case standard   // iPhone 14/15/16
    case large      // iPhone Plus/Max

    static let current: DeviceClass = {
        let h = UIScreen.main.bounds.height
        if h <= 667 { return .compact } else if h <= 852 { return .standard } else { return .large }
    }()
}

// MARK: - Key Metrics (from old KeyButton.swift)

/// Shared key dimension constants, computed once per device class.
enum KeyMetrics {
    static let keyHeight: CGFloat = {
        switch DeviceClass.current {
        case .compact:  return 40
        case .standard: return 43
        case .large:    return 46
        }
    }()

    static let rowSpacing: CGFloat = {
        switch DeviceClass.current {
        case .compact:  return 9
        case .standard: return 11
        case .large:    return 12
        }
    }()

    static let keySpacing: CGFloat = {
        switch DeviceClass.current {
        case .compact:  return 5
        case .standard: return 6
        case .large:    return 6
        }
    }()

    static let rowSidePadding: CGFloat = {
        switch DeviceClass.current {
        case .compact:  return 3
        case .standard: return 4
        case .large:    return 5
        }
    }()

    static let keyCornerRadius: CGFloat = 8

    static let letterKeyColor = Color(UIColor { tc in
        tc.userInterfaceStyle == .dark
            ? UIColor(white: 0.22, alpha: 1)
            : .white
    })

    static let pressedKeyColor = Color(UIColor { tc in
        tc.userInterfaceStyle == .dark
            ? UIColor(white: 0.32, alpha: 1)
            : UIColor(white: 0.88, alpha: 1)
    })
}

// MARK: - Key Sound

/// The keyboard's key click: one entry point for every key of the keyboard and the emoji panel.
///
/// WHY `playInputClick()` and not `AudioServicesPlaySystemSound` (#1140): a custom keyboard's
/// click must follow Settings › Sounds & Haptics › Keyboard Feedback › Sound, as Apple's
/// keyboard does. `UIDevice.playInputClick()` is the API Apple gives keyboards for that: iOS
/// plays it only while that switch is on (and the ring/silent switch allows it). System sounds
/// 1104/1155/1156 played through AudioServices ignore the switch, which is why a user who had
/// turned keyboard clicks off still heard Dictus click from v1.1 to v2.0.3. There is no public
/// API to read the switch, so the three distinct sounds (letter / delete / modifier) could not
/// be kept without guessing it: every key now gets the same system click, as in Hex
/// (anomalyco/hex, `FullKeyboardView.playInputClick`, MIT).
///
/// The click plays only because the controller's `inputView` is a `KeyboardInputView`, which
/// adopts `UIInputViewAudioFeedback` (InputView.swift); a subview adopting it plays nothing.
/// Which keys click at all is `KeySound.category(for:)` (KeySoundPolicy.swift).
enum KeySound {
    static func play() {
        UIDevice.current.playInputClick()
    }
}
