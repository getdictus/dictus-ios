// DictusCore/Sources/DictusCore/HideKeyboardKey.swift
// The iPad "hide keyboard" key: where it appears, and what it does to the bottom row (#934).

import Foundation

/// The key at the right end of the bottom row that hides the keyboard, the way Apple's iPad
/// keyboard does: after dictating, the user hides it to read the whole text, and taps the
/// field to bring it back (#934).
///
/// WHY iPad only: an iPhone's keyboard has no such key (the user scrolls or taps outside),
/// and Apple's iPad keyboard does. Every iPhone keeps exactly the row it has today.
///
/// WHY the hardware identifier and not `userInterfaceIdiom`: Dictus ships iPhone-only
/// (`TARGETED_DEVICE_FAMILY = 1`) and runs on an iPad in compatibility mode (#125, #783), where
/// the idiom reports `.phone`. The identifier still says `iPad14,1` there, and it would say the
/// same if the target ever became universal, so one rule covers both. It is the rule the app
/// already uses for the same question (`DeviceCapabilities.isIPad`, #612), and it needs no
/// table: an iPad released after this code still starts with `iPad`, where DeviceKit's
/// `Device.isPad` reads an identifier it does not know as `.unknown`, not an iPad.
public enum HideKeyboardKey {

    /// Whether the bottom row carries the key on `device`.
    public static func isShown(on device: DeviceCapabilities) -> Bool {
        device.isIPad
    }

    /// The answer for this device, read once: the hardware does not change at runtime.
    public static let isShownOnThisDevice: Bool = isShown(on: .current())
}

/// The unit widths of the keyboard's bottom row, identical on the letters and symbols pages.
///
/// Every row totals 10 units, and the renderer divides the row's width by its own total, so a
/// key added at 1 unit with nothing taken away would shrink every key of the row by a tenth.
/// The hide key takes its unit from the space bar instead: the globe, 123/ABC, emoji and return
/// keys keep the widths they have without it, and so do their frames.
public struct KeyboardBottomRowWidths: Equatable, Sendable {
    /// The next-keyboard key, nil when the system draws its own globe below the keyboard.
    public let globe: Double?
    /// The 123/ABC key.
    public let pageSwitch: Double
    /// The emoji-picker key.
    public let emoji: Double
    public let space: Double
    public let returnKey: Double
    /// The hide-keyboard key, nil where it is not shown (every iPhone).
    public let hideKeyboard: Double?

    /// The widths for a row with or without the globe, and with or without the hide key.
    ///
    /// Without the hide key these are the widths the row has always had (#877):
    /// `[123 1.25] [emoji 1.25] [space 5.5] [return 2]`, or with the globe
    /// `[🌐 1] [123 1.5] [emoji 1.5] [space 4] [return 2]`.
    public static func make(needsGlobe: Bool, showsHideKey: Bool) -> KeyboardBottomRowWidths {
        let sideKey = needsGlobe ? 1.5 : 1.25
        let hideKey: Double? = showsHideKey ? 1.0 : nil
        let fullSpace = needsGlobe ? 4.0 : 5.5
        return KeyboardBottomRowWidths(
            globe: needsGlobe ? 1.0 : nil,
            pageSwitch: sideKey,
            emoji: sideKey,
            space: fullSpace - (hideKey ?? 0),
            returnKey: 2.0,
            hideKeyboard: hideKey
        )
    }

    /// The row's total in units: 10 for every combination.
    public var total: Double {
        (globe ?? 0) + pageSwitch + emoji + space + returnKey + (hideKeyboard ?? 0)
    }
}
