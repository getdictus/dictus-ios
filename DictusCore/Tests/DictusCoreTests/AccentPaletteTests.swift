// DictusCore/Tests/DictusCoreTests/AccentPaletteTests.swift
// The Pro accent palette (#1186, pastels #1235): the readability rule recomputed from the
// values alone, the blues against the #1186 study, the migration of stored values, and the
// rule that decides the colour.
import XCTest
@testable import DictusCore

final class AccentPaletteTests: XCTestCase {

    private let contrast = AccentDerivation.contrast
    private let text = AccentDerivation.minimumContrast
    private let navy = AccentDerivation.navy

    private func hex(_ value: UInt) -> String { String(format: "#%06X", value) }

    /// Every check the two-tone rule promises, recomputed from the swatch alone. Empty when
    /// everything reads at 4.5:1.
    private func failures(_ s: AccentSwatch, _ appearance: AccentAppearance) -> [String] {
        var checks: [(String, Double)] = [
            ("ink is navy", s.onSurface == navy ? text : 0),
            ("ink on surface", contrast(s.onSurface, s.surface)),
            ("ink on surfaceGradientStart", contrast(s.onSurface, s.surfaceGradientStart)),
            ("ink on surfaceGradientEnd", contrast(s.onSurface, s.surfaceGradientEnd))
        ]
        let backgrounds = appearance == .light ? AccentDerivation.lightBackgrounds : AccentDerivation.darkBackgrounds
        for background in backgrounds {
            checks.append(("text on \(hex(background))", contrast(s.accent, background)))
            checks.append(("highlight on \(hex(background))", contrast(s.highlight, background)))
        }
        if appearance == .dark {
            checks.append(("dark text is the surface", s.accent == s.surface ? text : 0))
        }
        return checks.filter { $0.1 < text }.map { "\($0.0) \(String(format: "%.2f", $0.1))" }
    }

    // MARK: - The palette

    func testThePaletteIsBlueThenTheSixPastelsThenCustom() {
        XCTAssertEqual(AccentPalette.allCases.map(\.rawValue),
                       ["blue", "lavender", "rose", "peach", "honey", "mint", "lagoon", "custom"])
    }

    func testEveryPastelReadsInBothModes() {
        for palette in AccentPalette.allCases where palette.seedHue != nil {
            for appearance in AccentAppearance.allCases {
                XCTAssertEqual(failures(palette.swatch(appearance), appearance), [], "\(palette) \(appearance)")
            }
        }
    }

    /// Light mode has two tones: a pastel surface lighter than any background, and a text
    /// tone darker than the surface. Dark mode has one.
    func testLightModeHasAPastelSurfaceAndADeepTextTone() {
        for palette in AccentPalette.allCases where palette.seedHue != nil {
            let light = palette.swatch(.light)
            XCTAssertNotEqual(light.surface, light.accent, "\(palette)")
            XCTAssertGreaterThan(OKLCH(rgb: light.surface).lightness, 0.78, "\(palette) surface is a pastel")
            XCTAssertLessThan(OKLCH(rgb: light.accent).lightness, 0.62, "\(palette) text is deep")
            XCTAssertEqual(light.surface, palette.swatch(.dark).surface, "\(palette) one pastel in both modes")
        }
    }

    /// Each pastel keeps its seed hue (within the rounding of 8-bit channels).
    func testEveryPastelKeepsItsHue() {
        for palette in AccentPalette.allCases {
            guard let hue = palette.seedHue else { continue }
            for value in [palette.swatch(.light).accent, palette.swatch(.light).surface] {
                let delta = abs(OKLCH(rgb: value).hue - hue)
                XCTAssertLessThan(min(delta, 360 - delta), 4, "\(palette) \(hex(value))")
            }
        }
    }

    /// Blue is the shipped blue in both appearances, white on it: the default draws today's
    /// pixels, its fills included.
    func testBlueIsTheShippedBlueInBothAppearances() {
        let shipped = AccentSwatch(accent: 0x3D7EFF, highlight: 0x6BA3FF, gradientStart: 0x6BA3FF, gradientEnd: 0x2563EB,
                                   surface: 0x3D7EFF, surfaceGradientStart: 0x6BA3FF, surfaceGradientEnd: 0x2563EB,
                                   onSurface: 0xFFFFFF)
        XCTAssertEqual(AccentPalette.blue.swatch(.light), shipped)
        XCTAssertEqual(AccentPalette.blue.swatch(.dark), shipped)
        XCTAssertEqual(AccentChoice.shippedBlue.swatch(.light), shipped)
        XCTAssertEqual(AccentChoice.shippedBlue.swatch(.dark), shipped)
        XCTAssertEqual(AccentPalette.shippedBlue, shipped)
    }

    /// The adjusted blue keeps its #1186 values (`palette.csv`, "Bleu (shipped), solved").
    func testTheAdjustedBlueKeepsItsValuesAndActsOnlyOnBlue() {
        XCTAssertEqual(AccentPalette.adjustedBlue(.light),
                       AccentSwatch(accent: 0x0D4DCA, highlight: 0x3E74CB, gradientStart: 0x3E74CB, gradientEnd: 0x0035AD))
        XCTAssertEqual(AccentPalette.adjustedBlue(.dark),
                       AccentSwatch(accent: 0x4886FF, highlight: 0x76AAFF, gradientStart: 0x76AAFF, gradientEnd: 0x306CEB))
        XCTAssertTrue(AccentChoice(palette: .blue, usesAdjustedBlue: true).usesAdjustedBlue)
        for palette in AccentPalette.allCases where palette != .blue {
            let choice = AccentChoice(palette: palette, usesAdjustedBlue: true, customColor: 0xF5B8D0)
            XCTAssertFalse(choice.usesAdjustedBlue, "\(palette)")
            XCTAssertNotEqual(choice.swatch(.light), AccentPalette.adjustedBlue(.light), "\(palette)")
        }
    }

    // MARK: - « Personnalisée »

    /// Any pick, in both modes, passes every check: a 6 × 6 × 6 grid of sRGB and the
    /// extremes (white, black, very pale yellows, near-blacks, primaries).
    func testAnyPickReadsInBothModes() {
        var picks: [UInt] = [0xFFFFFF, 0x000000, 0xFEFCDD, 0xFFFDE0, 0xFFF4B0, 0x101010, 0x0B0B0B, 0x11053B,
                             0x1A0033, 0x808080, 0xFF0000, 0x00FF00, 0x0000FF, 0xFFFF00, 0x00FFFF, 0xFF00FF]
        for r in stride(from: 0, through: 255, by: 51) {
            for g in stride(from: 0, through: 255, by: 51) {
                for b in stride(from: 0, through: 255, by: 51) { picks.append(UInt(r << 16 | g << 8 | b)) }
            }
        }
        XCTAssertEqual(picks.count, 232)
        for pick in picks {
            for appearance in AccentAppearance.allCases {
                let swatch = AccentChoice(palette: .custom, customColor: pick).swatch(appearance)
                XCTAssertEqual(failures(swatch, appearance), [], "\(hex(pick)) \(appearance)")
            }
        }
    }

    /// The custom colour goes through the same rule as the presets: a pick on a preset's
    /// seed gives that preset.
    func testACustomColourFollowsThePresetsRule() {
        let pick = AccentPalette.mint.swatch(.light).surface
        let custom = AccentChoice(palette: .custom, customColor: pick).swatch(.light)
        XCTAssertEqual(custom.surface, pick)
        XCTAssertEqual(failures(custom, .light), [])
    }

    /// A very pale pick is darkened for light-mode text and kept (nearly) as the surface; a very dark
    /// pick is kept as light-mode text and lightened into a pastel surface.
    func testAVeryPaleAndAVeryDarkPick() {
        let pale = AccentChoice(palette: .custom, customColor: 0xFEFCDD)
        // Kept as the surface, up to the lightness cap (0.97) that leaves its gradient a lighter end.
        XCTAssertGreaterThanOrEqual(OKLCH(rgb: pale.swatch(.light).surface).lightness, 0.965)
        XCTAssertLessThan(OKLCH(rgb: pale.swatch(.light).accent).lightness, 0.6)
        let dark = AccentChoice(palette: .custom, customColor: 0x11053B)
        XCTAssertEqual(dark.swatch(.light).accent, 0x11053B, "a dark pick is already a text tone")
        XCTAssertGreaterThan(OKLCH(rgb: dark.swatch(.dark).surface).lightness, 0.78)
    }

    func testCustomWithoutAColourIsBlue() {
        XCTAssertEqual(AccentChoice(palette: .custom), .shippedBlue)
        XCTAssertNil(AccentChoice(palette: .lavender, customColor: 0x123456).customColor)
        XCTAssertEqual(AccentChoice(palette: .custom, customColor: 0x1_F5B8D0).customColor, 0xF5B8D0)
    }

    // MARK: - Migration of the #1186 colours

    func testEveryOldStoredValueReadsAsItsPastel() {
        XCTAssertEqual(AccentPalette(storedValue: "violet"), .lavender)
        XCTAssertEqual(AccentPalette(storedValue: "rose"), .rose)
        XCTAssertEqual(AccentPalette(storedValue: "teal"), .lagoon)
        XCTAssertEqual(AccentPalette(storedValue: "gold"), .honey)
        XCTAssertEqual(AccentPalette(storedValue: "graphite"), .blue)
    }

    func testAnUnknownStoredValueReadsAsBlue() {
        for value in ["", "purple", "Blue", "LAVENDER", "🎨", "violet ", "1"] {
            XCTAssertEqual(AccentPalette(storedValue: value), .blue, "'\(value)'")
        }
    }

    func testEveryCurrentValueReadsAsItself() {
        for palette in AccentPalette.allCases {
            XCTAssertEqual(AccentPalette(storedValue: palette.rawValue), palette)
        }
    }

    // MARK: - The README's table

    /// Prints the table the proof README quotes:
    /// `swift test --filter AccentPaletteTests/testPrintTheTable`.
    func testPrintTheTable() {
        func row(_ name: String, _ light: AccentSwatch, _ dark: AccentSwatch) -> String {
            func ink(_ s: AccentSwatch) -> String { s.onSurface == navy ? "navy" : "white" }
            return "| \(name) | \(hex(light.surface)) | \(ink(light)) \(String(format: "%.1f", contrast(light.onSurface, light.surface))) | "
                + "\(hex(light.accent)) | \(String(format: "%.1f", AccentDerivation.lightBackgrounds.map { contrast(light.accent, $0) }.min() ?? 0)) | "
                + "\(hex(dark.surface)) | \(ink(dark)) \(String(format: "%.1f", contrast(dark.onSurface, dark.surface))) |"
        }
        var lines: [String] = []
        for palette in AccentPalette.allCases where palette != .custom {
            lines.append(row("\(palette)", palette.swatch(.light), palette.swatch(.dark)))
        }
        for pick: UInt in [0xFEFCDD, 0x11053B] {
            let choice = AccentChoice(palette: .custom, customColor: pick)
            lines.append(row("custom \(hex(pick))", choice.swatch(.light), choice.swatch(.dark)))
        }
        print(lines.joined(separator: "\n"))
    }
}

// MARK: - The rule

final class AccentSettingsTests: XCTestCase {

    /// A suite of its own: the shared App Group suite is live state on a developer machine.
    private let suiteName = "dictus.tests.accentSettings"
    private var defaults = UserDefaults.standard
    private var storeReads = 0
    private var proReads = 0

    override func setUpWithError() throws {
        try super.setUpWithError()
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        storeReads = 0
        proReads = 0
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func countedStore() -> UserDefaults {
        storeReads += 1
        return defaults
    }

    private func countedPro(_ value: Bool) -> Bool {
        proReads += 1
        return value
    }

    private func effective(_ channel: BuildChannel, pro: Bool) -> AccentChoice {
        AccentSettings.effective(store: countedStore(), channel: channel, isPro: countedPro(pro))
    }

    private func store(palette: AccentPalette? = nil, proSwitch: Bool? = nil, adjustedSwitch: Bool? = nil) {
        let settings = AccentSettings(store: defaults, channel: .testBuild)
        if let palette { settings.palette = palette }
        if let proSwitch { settings.proPaletteSwitch = proSwitch }
        if let adjustedSwitch { settings.adjustedBlueSwitch = adjustedSwitch }
    }

    // MARK: Keys and defaults

    func testTheKeys() {
        XCTAssertEqual(AccentSettings.Keys.palette, "dictus.accent.palette")
        XCTAssertEqual(AccentSettings.Keys.proPaletteSwitch, "dictus.accent.proPaletteEnabled")
        XCTAssertEqual(AccentSettings.Keys.adjustedBlueSwitch, "dictus.accent.adjustedBlueEnabled")
        XCTAssertEqual(AccentSettings.Keys.customColor, "dictus.accent.customColor")
    }

    // MARK: Migration (#1235)

    /// A subscriber who picked a #1186 colour gets its pastel, with nothing rewritten.
    func testAnOldStoredColourDrawsItsPastel() {
        let expected: [String: AccentPalette] = [
            "violet": .lavender, "rose": .rose, "teal": .lagoon, "gold": .honey, "graphite": .blue
        ]
        for (old, pastel) in expected {
            defaults.set(old, forKey: AccentSettings.Keys.palette)
            defaults.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
            XCTAssertEqual(AccentSettings(store: defaults, channel: .testBuild).palette, pastel, old)
            XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: pastel), old)
            XCTAssertEqual(defaults.string(forKey: AccentSettings.Keys.palette), old, "the stored value is left as is")
        }
    }

    /// A stored value of the wrong type reads as blue, never crashes.
    func testAStoredValueOfTheWrongTypeReadsAsBlue() {
        defaults.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
        defaults.set(42, forKey: AccentSettings.Keys.palette)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
        defaults.set(Data([1, 2]), forKey: AccentSettings.Keys.palette)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
    }

    // MARK: « Personnalisée »

    func testTheCustomColourIsStoredAndDrawn() {
        let settings = AccentSettings(store: defaults, channel: .testBuild)
        XCTAssertNil(settings.customColor)
        settings.customColor = 0xF5B8D0
        store(palette: .custom, proSwitch: true)
        XCTAssertEqual(defaults.object(forKey: AccentSettings.Keys.customColor) as? Int, 0xF5B8D0)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .custom, customColor: 0xF5B8D0))
        // Another colour keeps the pick for later.
        store(palette: .mint)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .mint))
        XCTAssertEqual(settings.customColor, 0xF5B8D0)
        settings.customColor = nil
        XCTAssertNil(defaults.object(forKey: AccentSettings.Keys.customColor))
    }

    /// Custom selected but no pick, or a pick out of range: blue.
    func testCustomWithoutAValidPickDrawsBlue() {
        store(palette: .custom, proSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
        defaults.set(0x1000000, forKey: AccentSettings.Keys.customColor)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
        defaults.set(-1, forKey: AccentSettings.Keys.customColor)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
        defaults.set("pink", forKey: AccentSettings.Keys.customColor)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
    }

    func testBothSwitchesAreOffAndThePaletteIsBlueWhenNothingIsStored() {
        let settings = AccentSettings(store: defaults, channel: .testBuild)
        XCTAssertFalse(settings.proPaletteSwitch)
        XCTAssertFalse(settings.adjustedBlueSwitch)
        XCTAssertEqual(settings.palette, .blue)
    }

    func testAnUnknownStoredColourReadsAsBlue() {
        defaults.set("magenta", forKey: AccentSettings.Keys.palette)
        defaults.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
        XCTAssertEqual(AccentSettings(store: defaults, channel: .testBuild).palette, .blue)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
    }

    // MARK: Switches off

    /// Nothing stored: today's blue, in a test build, Pro or not.
    func testSwitchesOffDrawTheShippedBlue() {
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
        XCTAssertEqual(effective(.testBuild, pro: false), .shippedBlue)
    }

    /// A colour stored but its switch off: blue, and the entitlement is not even read.
    func testAStoredColourWithItsSwitchOffDrawsBlue() {
        store(palette: .lavender, proSwitch: false)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
        XCTAssertEqual(proReads, 0)
    }

    // MARK: The Pro palette

    func testTheStoredColourActsWithItsSwitchOnAndPro() {
        store(palette: .lagoon, proSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .lagoon))
    }

    /// Not Pro (never subscribed, or Pro lapsed): blue, and the choice is kept for when Pro
    /// comes back.
    func testWithoutProTheColourIsBlueAndTheChoiceIsKept() {
        store(palette: .rose, proSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: false), .shippedBlue)
        XCTAssertEqual(defaults.string(forKey: AccentSettings.Keys.palette), "rose")
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .rose))
    }

    // MARK: The adjusted blue

    func testTheAdjustedBlueActsWithItsSwitchOnProOrNot() {
        store(adjustedSwitch: true)
        let adjusted = AccentChoice(palette: .blue, usesAdjustedBlue: true)
        XCTAssertEqual(effective(.testBuild, pro: false), adjusted)
        XCTAssertEqual(effective(.testBuild, pro: true), adjusted)
    }

    /// Both switches on: a subscriber's colour wins, and the adjusted blue is what blue is.
    func testTheAdjustedBlueAppliesToBlueOnly() {
        store(palette: .honey, proSwitch: true, adjustedSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .honey))
        // Pro lapses: back to blue, the adjusted one.
        XCTAssertEqual(effective(.testBuild, pro: false), AccentChoice(palette: .blue, usesAdjustedBlue: true))
        // A subscriber who kept blue.
        store(palette: .blue)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .blue, usesAdjustedBlue: true))
    }

    // MARK: The App Store

    /// The App Store build draws today's blue whatever is stored, and reads neither the
    /// store nor the entitlement.
    func testTheAppStoreDrawsTheShippedBlueWhateverIsStored() {
        store(palette: .lavender, proSwitch: true, adjustedSwitch: true)
        XCTAssertEqual(effective(.appStore, pro: true), .shippedBlue)
        XCTAssertEqual(effective(.appStore, pro: false), .shippedBlue)
        XCTAssertEqual(storeReads, 0)
        XCTAssertEqual(proReads, 0)
    }

    func testTheSwitchesAreAvailableInTestBuildsOnly() {
        XCTAssertTrue(AccentSettings.areSwitchesAvailable(on: .testBuild))
        XCTAssertFalse(AccentSettings.areSwitchesAvailable(on: .appStore))
        XCTAssertTrue(AccentSettings(store: defaults, channel: .testBuild).areSwitchesAvailable)
        XCTAssertFalse(AccentSettings(store: defaults, channel: .appStore).areSwitchesAvailable)
    }

    /// The instance API gives the same answer as the rule (Pro read from the real
    /// entitlement, so only the App Store case is pinned here).
    func testTheInstanceRuleIsTheStaticOne() {
        store(palette: .lavender, proSwitch: true, adjustedSwitch: true)
        XCTAssertEqual(AccentSettings(store: defaults, channel: .appStore).effective, .shippedBlue)
    }

    // MARK: Which build a process is

    /// The app reads its own receipt; an extension cannot, so a Debug extension is a test
    /// build and a Release one takes what the app recorded.
    func testTheChannelOfEachProcess() {
        var recordedReads = 0
        func recorded(_ channel: BuildChannel) -> BuildChannel {
            recordedReads += 1
            return channel
        }
        // The app: its own channel, what is recorded is not read.
        XCTAssertEqual(AccentSettings.channel(isExtension: false, configuration: .release,
                                              appChannel: .testBuild, recorded: recorded(.appStore)), .testBuild)
        XCTAssertEqual(AccentSettings.channel(isExtension: false, configuration: .release,
                                              appChannel: .appStore, recorded: recorded(.testBuild)), .appStore)
        XCTAssertEqual(recordedReads, 0)
        // A Debug extension.
        XCTAssertEqual(AccentSettings.channel(isExtension: true, configuration: .debug,
                                              appChannel: .appStore, recorded: recorded(.appStore)), .testBuild)
        XCTAssertEqual(recordedReads, 0)
        // A Release extension: what the app recorded (TestFlight, then the App Store).
        XCTAssertEqual(AccentSettings.channel(isExtension: true, configuration: .release,
                                              appChannel: .appStore, recorded: recorded(.testBuild)), .testBuild)
        XCTAssertEqual(AccentSettings.channel(isExtension: true, configuration: .release,
                                              appChannel: .testBuild, recorded: recorded(.appStore)), .appStore)
    }

    /// The keyboard side of the recorded channel: nothing recorded is the App Store, so a
    /// TestFlight keyboard whose app never opened draws blue.
    func testAReleaseExtensionWithNothingRecordedIsTheAppStore() {
        XCTAssertEqual(AccentSettings.channel(isExtension: true, configuration: .release,
                                              appChannel: .testBuild,
                                              recorded: AppDistribution.recordedChannel(in: defaults)), .appStore)
        AppDistribution.record(.testFlight, in: defaults)
        XCTAssertEqual(AccentSettings.channel(isExtension: true, configuration: .release,
                                              appChannel: .appStore,
                                              recorded: AppDistribution.recordedChannel(in: defaults)), .testBuild)
    }

    // MARK: - Live Activity (#1235)

    /// On blue the activity draws the shipped values, adjusted blue or not: with the Pro
    /// palette off or on blue it is what it has always been.
    func testTheLiveActivityDrawsTheShippedBlueOnBlue() {
        XCTAssertEqual(AccentChoice.shippedBlue.liveActivitySwatch, AccentPalette.shippedBlue)
        XCTAssertEqual(AccentChoice(palette: .blue, usesAdjustedBlue: true).liveActivitySwatch,
                       AccentPalette.shippedBlue)
    }

    /// Every other colour draws its dark values: the island and the banner are dark in
    /// light mode too.
    func testTheLiveActivityDrawsAProColourInItsDarkValues() {
        for palette in AccentPalette.allCases where palette.seedHue != nil {
            XCTAssertEqual(AccentChoice(palette: palette).liveActivitySwatch, palette.swatch(.dark), "\(palette)")
        }
        let custom = AccentChoice(palette: .custom, customColor: 0x11053B)
        XCTAssertEqual(custom.liveActivitySwatch, AccentDerivation.swatch(from: 0x11053B, .dark))
    }
}
