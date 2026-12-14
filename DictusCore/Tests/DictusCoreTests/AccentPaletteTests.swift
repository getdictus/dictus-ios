// DictusCore/Tests/DictusCoreTests/AccentPaletteTests.swift
// The Pro accent palette (#1186, pastels #1235, rule v2 #1248): the contrast rule recomputed
// from the values alone, the migration of stored values, and the rule that decides the colour.
import XCTest
@testable import DictusCore

final class AccentPaletteTests: XCTestCase {

    private let contrast = AccentDerivation.contrast
    private let text = AccentDerivation.minimumContrast

    private func hex(_ value: UInt) -> String { String(format: "#%06X", value) }

    /// Every dark background a colour's dark-mode text and fills sit on.
    private func darkBackgrounds(_ s: AccentSwatch) -> [UInt] {
        [s.darkBackground, s.darkCard] + AccentDerivation.systemDarkBackgrounds
    }

    /// Every check the contrast rule promises, recomputed from the swatch alone: the ink on
    /// each fill, and the text tones on each background of the mode. Empty when everything
    /// reads at 4.5:1.
    private func failures(_ s: AccentSwatch, _ appearance: AccentAppearance) -> [String] {
        var checks: [(String, Double)] = [
            ("ink on surface", contrast(s.onSurface, s.surface)),
            ("ink on surfaceGradientStart", contrast(s.onSurface, s.surfaceGradientStart)),
            ("ink on surfaceGradientEnd", contrast(s.onSurface, s.surfaceGradientEnd))
        ]
        let backgrounds = appearance == .light ? AccentDerivation.lightBackgrounds : darkBackgrounds(s)
        for background in backgrounds {
            checks.append(("text on \(hex(background))", contrast(s.accent, background)))
            checks.append(("highlight on \(hex(background))", contrast(s.highlight, background)))
        }
        return checks.filter { $0.1 < text }.map { "\($0.0) \(String(format: "%.2f", $0.1))" }
    }

    private var pastels: [AccentPalette] { AccentPalette.allCases.filter { $0.seedHue != nil } }

    // MARK: - The palette

    /// Blue, six pastels in rainbow order, slate. No free picker (#1248).
    func testThePaletteIsBlueTheSixPastelsAndSlate() {
        XCTAssertEqual(AccentPalette.allCases.map(\.rawValue),
                       ["blue", "rose", "peach", "honey", "mint", "lagoon", "lavender", "slate"])
        XCTAssertEqual(pastels.count, 6)
    }

    /// The pastels and slate pass every check in both modes: the ink on each fill, the text
    /// tone on each background.
    func testEveryColourOtherThanBlueReadsInBothModes() {
        for palette in AccentPalette.allCases where palette != .blue {
            for appearance in AccentAppearance.allCases {
                XCTAssertEqual(failures(palette.swatch(appearance), appearance), [], "\(palette) \(appearance)")
            }
        }
    }

    /// Rule v2: every colour is one value in both modes, its fills, ink and dark family
    /// included. Only the text tone may differ.
    func testEveryColourIsTheSameInLightAndDark() {
        for palette in AccentPalette.allCases {
            let light = palette.swatch(.light), dark = palette.swatch(.dark)
            XCTAssertEqual(light.surface, dark.surface, "\(palette)")
            XCTAssertEqual(light.surfaceGradientStart, dark.surfaceGradientStart, "\(palette)")
            XCTAssertEqual(light.surfaceGradientEnd, dark.surfaceGradientEnd, "\(palette)")
            XCTAssertEqual(light.onSurface, dark.onSurface, "\(palette)")
            XCTAssertEqual(light.darkBackground, dark.darkBackground, "\(palette)")
            XCTAssertEqual(light.darkCard, dark.darkCard, "\(palette)")
            XCTAssertEqual(light.deepGradientStart, dark.deepGradientStart, "\(palette)")
            XCTAssertEqual(light.deepGradientEnd, dark.deepGradientEnd, "\(palette)")
        }
        for palette in pastels {
            XCTAssertGreaterThan(OKLCH(rgb: palette.swatch(.light).surface).lightness, 0.78, "\(palette) is a pastel")
        }
    }

    /// The values of the board Pierre validated (round 2, `proofs/palette-dark-mockups`, v2).
    func testLavenderAndSlateAreTheValidatedBoard() {
        let lavender = AccentPalette.lavender.swatch(.dark)
        XCTAssertEqual(hex(lavender.surface), "#C7AFF5")
        XCTAssertEqual(hex(lavender.surfaceGradientStart), "#D6C1FF")
        XCTAssertEqual(hex(lavender.surfaceGradientEnd), "#AE96DA")
        XCTAssertEqual(hex(lavender.onSurface), "#1C122C")
        XCTAssertEqual(hex(lavender.darkBackground), "#120C1C")
        XCTAssertEqual(hex(lavender.darkCard), "#1F172C")
        let slate = AccentPalette.slate.swatch(.light)
        XCTAssertEqual(hex(slate.surface), "#70757C")
        XCTAssertEqual(hex(slate.surfaceGradientEnd), "#5F636A")
        XCTAssertEqual(slate.onSurface, AccentSwatch.white)
        XCTAssertEqual(hex(slate.darkBackground), "#111214")
        XCTAssertEqual(hex(slate.darkCard), "#1D1E21")
    }

    /// A pastel is a fill, never text: its ink sits on it, and where it would be text on a
    /// light background the text tone is the ink. In dark mode the text is the pastel.
    func testAPastelIsAFillAndItsInkIsItsLightModeText() {
        for palette in pastels {
            let light = palette.swatch(.light), dark = palette.swatch(.dark)
            XCTAssertLessThan(OKLCH(rgb: light.onSurface).lightness, 0.25, "\(palette) ink is very dark")
            XCTAssertNotEqual(light.onSurface, AccentDerivation.navy, "\(palette) ink is its own, not navy")
            XCTAssertEqual(light.accent, light.onSurface, "\(palette) light text is the ink")
            XCTAssertEqual(light.gradientEnd, light.onSurface, "\(palette) light text gradient is the ink")
            XCTAssertEqual(dark.accent, dark.surface, "\(palette) dark text is the pastel")
        }
    }

    /// Why the rule exists: drawn as text on white, a pastel fails 4.5:1.
    func testAPastelOnWhiteDoesNotReadAsText() {
        for palette in pastels {
            XCTAssertLessThan(contrast(palette.swatch(.light).surface, 0xFFFFFF), text, "\(palette)")
        }
    }

    /// The dark family keeps the hue and is very dark: it replaces navy in dark mode.
    func testTheDarkFamilyIsTheHueVeryDark() {
        for palette in pastels {
            guard let hue = palette.seedHue else { continue }
            let s = palette.swatch(.dark)
            for value in [s.darkBackground, s.darkCard, s.deepGradientStart, s.deepGradientEnd] {
                let oklch = OKLCH(rgb: value)
                XCTAssertLessThan(oklch.lightness, 0.3, "\(palette) \(hex(value))")
                let delta = abs(oklch.hue - hue)
                XCTAssertLessThan(min(delta, 360 - delta), 12, "\(palette) \(hex(value)) keeps the hue")
            }
            XCTAssertGreaterThan(OKLCH(rgb: s.darkCard).lightness, OKLCH(rgb: s.darkBackground).lightness)
        }
    }

    /// Each pastel keeps its seed hue (within the rounding of 8-bit channels).
    func testEveryPastelKeepsItsHue() {
        for palette in pastels {
            guard let hue = palette.seedHue else { continue }
            let value = palette.swatch(.light).surface
            let delta = abs(OKLCH(rgb: value).hue - hue)
            XCTAssertLessThan(min(delta, 360 - delta), 4, "\(palette) \(hex(value))")
        }
    }

    /// Blue is the shipped blue in both appearances, white on it, the navy dark mode: the
    /// default draws today's pixels.
    func testBlueIsTheShippedBlueInBothAppearances() {
        let shipped = AccentSwatch(accent: 0x3D7EFF, highlight: 0x6BA3FF, gradientStart: 0x6BA3FF, gradientEnd: 0x2563EB,
                                   surface: 0x3D7EFF, surfaceGradientStart: 0x6BA3FF, surfaceGradientEnd: 0x2563EB,
                                   onSurface: 0xFFFFFF, darkBackground: 0x0A1628, darkCard: 0x161C2C,
                                   deepGradientStart: 0x0D2040, deepGradientEnd: 0x071020)
        XCTAssertEqual(AccentPalette.blue.swatch(.light), shipped)
        XCTAssertEqual(AccentPalette.blue.swatch(.dark), shipped)
        XCTAssertEqual(AccentChoice.shippedBlue.swatch(.light), shipped)
        XCTAssertEqual(AccentChoice.shippedBlue.swatch(.dark), shipped)
        XCTAssertEqual(AccentPalette.shippedBlue, shipped)
    }

    // MARK: - Slate

    /// Slate is one gray in both modes, a filled control on every background (3:1), white
    /// on it. As text it falls back on black in light mode and white in dark mode.
    func testSlateIsOneGrayReadableOnEveryBackground() {
        let light = AccentPalette.slate.swatch(.light), dark = AccentPalette.slate.swatch(.dark)
        XCTAssertLessThan(OKLCH(rgb: light.surface).chroma, 0.02, "slate is a gray")
        for background in AccentDerivation.lightBackgrounds + darkBackgrounds(dark) + [0x000000] {
            XCTAssertGreaterThanOrEqual(contrast(light.surface, background), AccentDerivation.minimumFillContrast,
                                        "slate shows on \(hex(background))")
        }
        XCTAssertEqual(light.accent, AccentDerivation.lightLabel)
        XCTAssertEqual(dark.accent, AccentSwatch.white)
    }

    // MARK: - Migration of older stored values

    func testEveryOldStoredValueReadsAsItsColour() {
        XCTAssertEqual(AccentPalette(storedValue: "violet"), .lavender)
        XCTAssertEqual(AccentPalette(storedValue: "orchid"), .rose)
        XCTAssertEqual(AccentPalette(storedValue: "teal"), .lagoon)
        XCTAssertEqual(AccentPalette(storedValue: "gold"), .honey)
        XCTAssertEqual(AccentPalette(storedValue: "custom"), .blue, "the free picker is gone (#1248)")
    }

    /// The anthracite of round 1 and the graphite of #1186 both read as slate (#1248).
    func testAStoredCharcoalOrGraphiteReadsAsSlate() {
        XCTAssertEqual(AccentPalette(storedValue: "charcoal"), .slate)
        XCTAssertEqual(AccentPalette(storedValue: "graphite"), .slate)
        XCTAssertEqual(AccentPalette(storedValue: "slate"), .slate)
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

    // MARK: - The PR's table

    /// Prints the table the PR quotes: `swift test --filter AccentPaletteTests/testPrintTheTable`.
    func testPrintTheTable() {
        func ratio(_ a: UInt, _ b: UInt) -> String { String(format: "%.1f", contrast(a, b)) }
        func lowest(_ value: UInt, _ backgrounds: [UInt]) -> String {
            String(format: "%.1f", backgrounds.map { contrast(value, $0) }.min() ?? 0)
        }
        var lines = ["| Colour | Fill (both modes) | Gradient | Ink on fill / gradient end | Fill on white | Light text | Dark text, lowest | Dark bg / cards | Deep gradient |",
                     "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
        for palette in AccentPalette.allCases {
            let light = palette.swatch(.light), dark = palette.swatch(.dark)
            lines.append("| \(palette) | \(hex(light.surface)) | \(hex(light.surfaceGradientStart)) → \(hex(light.surfaceGradientEnd)) | "
                + "\(hex(light.onSurface)) \(ratio(light.onSurface, light.surface)) / \(ratio(light.onSurface, light.surfaceGradientEnd)) | "
                + "\(ratio(light.surface, 0xFFFFFF)) | \(hex(light.accent)) \(lowest(light.accent, AccentDerivation.lightBackgrounds)) | "
                + "\(hex(dark.accent)) \(lowest(dark.accent, darkBackgrounds(dark))) | "
                + "\(hex(dark.darkBackground)) / \(hex(dark.darkCard)) | \(hex(dark.deepGradientStart)) → \(hex(dark.deepGradientEnd)) |")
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

    private func store(palette: AccentPalette? = nil, proSwitch: Bool? = nil) {
        let settings = AccentSettings(store: defaults, channel: .testBuild)
        if let palette { settings.palette = palette }
        if let proSwitch { settings.proPaletteSwitch = proSwitch }
    }

    // MARK: Keys and defaults

    func testTheKeys() {
        XCTAssertEqual(AccentSettings.Keys.palette, "dictus.accent.palette")
        XCTAssertEqual(AccentSettings.Keys.proPaletteSwitch, "dictus.accent.proPaletteEnabled")
    }

    // MARK: Migration (#1235)

    /// A subscriber who picked a #1186 colour gets its pastel, with nothing rewritten.
    func testAnOldStoredColourDrawsItsPastel() {
        let expected: [String: AccentPalette] = [
            "violet": .lavender, "rose": .rose, "teal": .lagoon, "gold": .honey, "graphite": .slate, "charcoal": .slate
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

    // MARK: The removed free picker (#1248)

    /// A test install that picked « Personnalisée » draws blue; its stored pick is ignored.
    func testAStoredCustomColourDrawsBlue() {
        defaults.set("custom", forKey: AccentSettings.Keys.palette)
        defaults.set(0xF5B8D0, forKey: "dictus.accent.customColor")
        defaults.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
    }

    /// The switch stays off by default until Pierre validates the palette (#1248).
    func testTheSwitchIsOffAndThePaletteIsBlueWhenNothingIsStored() {
        let settings = AccentSettings(store: defaults, channel: .testBuild)
        XCTAssertFalse(AccentSettings.Defaults.proPaletteSwitch)
        XCTAssertFalse(settings.proPaletteSwitch)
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

    // MARK: The removed adjusted blue (#1248)

    /// Its key may still be on in a test install: nothing changes, Pro or not.
    func testTheAdjustedBlueKeyIsInert() {
        defaults.set(true, forKey: "dictus.accent.adjustedBlueEnabled")
        XCTAssertEqual(effective(.testBuild, pro: false), .shippedBlue)
        store(palette: .honey, proSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .honey))
        XCTAssertEqual(effective(.testBuild, pro: false), .shippedBlue)
    }

    // MARK: The App Store

    /// The App Store build draws today's blue whatever is stored, and reads neither the
    /// store nor the entitlement.
    func testTheAppStoreDrawsTheShippedBlueWhateverIsStored() {
        store(palette: .lavender, proSwitch: true)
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
        store(palette: .lavender, proSwitch: true)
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

    /// On blue the activity draws the shipped values: with the Pro palette off or on blue
    /// it is what it has always been.
    func testTheLiveActivityDrawsTheShippedBlueOnBlue() {
        XCTAssertEqual(AccentChoice.shippedBlue.liveActivitySwatch, AccentPalette.shippedBlue)
    }

    /// Every other colour draws its dark values: the island and the banner are dark in
    /// light mode too. The banner is the colour's dark background, not navy (#1248 v2).
    func testTheLiveActivityDrawsAProColourInItsDarkValues() {
        for palette in AccentPalette.allCases {
            XCTAssertEqual(AccentChoice(palette: palette).liveActivitySwatch, palette.swatch(.dark), "\(palette)")
        }
        XCTAssertEqual(AccentChoice(palette: .lavender).liveActivitySwatch.darkBackground, 0x120C1C)
        XCTAssertEqual(AccentChoice(palette: .slate).liveActivitySwatch.darkBackground, 0x111214)
    }
}
