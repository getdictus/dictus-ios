// DictusCore/Tests/DictusCoreTests/AccentPaletteTests.swift
// The Pro accent palette (#1186, pastels #1235, one value per colour #1248): the contrast
// rule recomputed from the values alone, the migration of stored values, and the rule that
// decides the colour.
import XCTest
@testable import DictusCore

final class AccentPaletteTests: XCTestCase {

    private let contrast = AccentDerivation.contrast
    private let text = AccentDerivation.minimumContrast
    private let navy = AccentDerivation.navy

    private func hex(_ value: UInt) -> String { String(format: "#%06X", value) }

    /// Every check the contrast rule promises, recomputed from the swatch alone: the ink on
    /// each fill, and the text tones on each background of the mode. Empty when everything
    /// reads at 4.5:1.
    private func failures(_ s: AccentSwatch, _ appearance: AccentAppearance) -> [String] {
        var checks: [(String, Double)] = [
            ("ink on surface", contrast(s.onSurface, s.surface)),
            ("ink on surfaceGradientStart", contrast(s.onSurface, s.surfaceGradientStart)),
            ("ink on surfaceGradientEnd", contrast(s.onSurface, s.surfaceGradientEnd))
        ]
        let backgrounds = appearance == .light ? AccentDerivation.lightBackgrounds : AccentDerivation.darkBackgrounds
        for background in backgrounds {
            checks.append(("text on \(hex(background))", contrast(s.accent, background)))
            checks.append(("highlight on \(hex(background))", contrast(s.highlight, background)))
        }
        return checks.filter { $0.1 < text }.map { "\($0.0) \(String(format: "%.2f", $0.1))" }
    }

    private var pastels: [AccentPalette] { AccentPalette.allCases.filter { $0.seedHue != nil } }

    // MARK: - The palette

    /// Blue, six pastels in rainbow order, charcoal. No free picker (#1248).
    func testThePaletteIsBlueTheSixPastelsAndCharcoal() {
        XCTAssertEqual(AccentPalette.allCases.map(\.rawValue),
                       ["blue", "rose", "peach", "honey", "mint", "lagoon", "lavender", "charcoal"])
        XCTAssertEqual(pastels.count, 6)
    }

    /// The pastels and charcoal pass every check in both modes.
    func testEveryColourOtherThanBlueReadsInBothModes() {
        for palette in AccentPalette.allCases where palette != .blue {
            for appearance in AccentAppearance.allCases {
                XCTAssertEqual(failures(palette.swatch(appearance), appearance), [], "\(palette) \(appearance)")
            }
        }
    }

    /// #1248: a pastel is one value in both modes, fills included: no darkened variant.
    func testEveryPastelIsTheSameInLightAndDark() {
        for palette in pastels {
            let light = palette.swatch(.light), dark = palette.swatch(.dark)
            XCTAssertEqual(light.surface, dark.surface, "\(palette)")
            XCTAssertEqual(light.surfaceGradientStart, dark.surfaceGradientStart, "\(palette)")
            XCTAssertEqual(light.surfaceGradientEnd, dark.surfaceGradientEnd, "\(palette)")
            XCTAssertGreaterThan(OKLCH(rgb: light.surface).lightness, 0.78, "\(palette) is a pastel")
        }
    }

    /// The contrast rule (#1248): a pastel is a fill with navy on it. In light mode its text
    /// tokens are navy, never the pastel nor a darkened shade of it; in dark mode they are
    /// the pastel.
    func testAPastelIsAFillAndNeverLightModeText() {
        for palette in pastels {
            let light = palette.swatch(.light), dark = palette.swatch(.dark)
            XCTAssertEqual(light.onSurface, navy, "\(palette)")
            XCTAssertEqual(dark.onSurface, navy, "\(palette)")
            XCTAssertEqual(light.accent, navy, "\(palette) light text")
            XCTAssertEqual(light.gradientEnd, navy, "\(palette) light text gradient")
            XCTAssertEqual(light.highlight, AccentDerivation.navyHighlight, "\(palette)")
            XCTAssertEqual(dark.accent, dark.surface, "\(palette) dark text is the pastel")
        }
    }

    /// Why the rule exists: drawn as text on white, a pastel fails 4.5:1.
    func testAPastelOnWhiteDoesNotReadAsText() {
        for palette in pastels {
            XCTAssertLessThan(contrast(palette.swatch(.light).surface, 0xFFFFFF), text, "\(palette)")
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

    // MARK: - Charcoal

    /// Light mode: a charcoal fill with white on it. Dark mode: the same charcoal would
    /// vanish on the dark backgrounds, so it is a light gray fill with navy on it.
    func testCharcoalTurnsLightGrayInDarkMode() {
        let light = AccentPalette.charcoal.swatch(.light), dark = AccentPalette.charcoal.swatch(.dark)
        XCTAssertEqual(light.onSurface, AccentSwatch.white)
        XCTAssertEqual(dark.onSurface, navy)
        for background in AccentDerivation.darkBackgrounds + [0x000000] {
            XCTAssertLessThan(contrast(light.surface, background), 1.7, "charcoal vanishes on \(hex(background))")
            XCTAssertGreaterThanOrEqual(contrast(dark.surface, background), 3, "light gray shows on \(hex(background))")
        }
        for value in [light.surface, dark.surface] {
            XCTAssertLessThan(OKLCH(rgb: value).chroma, 0.02, "\(hex(value)) is a gray")
        }
    }

    // MARK: - Migration of older stored values

    func testEveryOldStoredValueReadsAsItsColour() {
        XCTAssertEqual(AccentPalette(storedValue: "violet"), .lavender)
        XCTAssertEqual(AccentPalette(storedValue: "orchid"), .rose)
        XCTAssertEqual(AccentPalette(storedValue: "teal"), .lagoon)
        XCTAssertEqual(AccentPalette(storedValue: "gold"), .honey)
        XCTAssertEqual(AccentPalette(storedValue: "graphite"), .charcoal)
        XCTAssertEqual(AccentPalette(storedValue: "custom"), .blue, "the free picker is gone (#1248)")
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
        func ink(_ s: AccentSwatch) -> String { s.onSurface == navy ? "navy" : "white" }
        func lowest(_ value: UInt, _ backgrounds: [UInt]) -> String {
            String(format: "%.1f", backgrounds.map { contrast(value, $0) }.min() ?? 0)
        }
        var lines = ["| Colour | Fill (light) | Ink on fill | Fill as text on white | Light text | Fill (dark) | Ink on fill | Dark text, lowest |"]
        for palette in AccentPalette.allCases {
            let light = palette.swatch(.light), dark = palette.swatch(.dark)
            lines.append("| \(palette) | \(hex(light.surface)) | \(ink(light)) \(String(format: "%.1f", contrast(light.onSurface, light.surface))) | "
                + "\(String(format: "%.1f", contrast(light.surface, 0xFFFFFF))) | \(hex(light.accent)) \(lowest(light.accent, AccentDerivation.lightBackgrounds)) | "
                + "\(hex(dark.surface)) | \(ink(dark)) \(String(format: "%.1f", contrast(dark.onSurface, dark.surface))) | "
                + "\(hex(dark.accent)) \(lowest(dark.accent, AccentDerivation.darkBackgrounds)) |")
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
        XCTAssertEqual(AccentSettings.Keys.adjustedBlueSwitch, "dictus.accent.adjustedBlueEnabled")
    }

    // MARK: Migration (#1235)

    /// A subscriber who picked a #1186 colour gets its pastel, with nothing rewritten.
    func testAnOldStoredColourDrawsItsPastel() {
        let expected: [String: AccentPalette] = [
            "violet": .lavender, "rose": .rose, "teal": .lagoon, "gold": .honey, "graphite": .charcoal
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
        defaults.set(true, forKey: AccentSettings.Keys.adjustedBlueSwitch)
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
    /// light mode too. Charcoal is its light gray there.
    func testTheLiveActivityDrawsAProColourInItsDarkValues() {
        for palette in AccentPalette.allCases {
            XCTAssertEqual(AccentChoice(palette: palette).liveActivitySwatch, palette.swatch(.dark), "\(palette)")
        }
        XCTAssertEqual(AccentChoice(palette: .charcoal).liveActivitySwatch, AccentPalette.charcoalDark)
    }
}
