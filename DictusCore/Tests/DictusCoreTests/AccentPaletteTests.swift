// DictusCore/Tests/DictusCoreTests/AccentPaletteTests.swift
// The Pro accent palette (#1186): its values against the study's palette.csv, every
// contrast ratio of the study's section 2 recomputed, and the rule that decides the colour.
import XCTest
@testable import DictusCore

final class AccentPaletteTests: XCTestCase {

    // MARK: - WCAG 2.x contrast, as scripts/palette.py computes it

    private typealias RGB = (r: Double, g: Double, b: Double)

    private func rgb(_ hex: UInt) -> RGB {
        (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
    }

    private func linear(_ v: Double) -> Double {
        v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }

    private func luminance(_ c: RGB) -> Double {
        0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    private func contrast(_ a: RGB, _ b: RGB) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private func contrast(_ a: UInt, _ b: UInt) -> Double { contrast(rgb(a), rgb(b)) }

    /// A translucent fill composited over its background: the 12 % pills.
    private func over(_ fg: UInt, alpha: Double, _ bg: UInt) -> RGB {
        let f = rgb(fg), b = rgb(bg)
        return (f.r * alpha + b.r * (1 - alpha), f.g * alpha + b.g * (1 - alpha), f.b * alpha + b.b * (1 - alpha))
    }

    // MARK: - The study's backgrounds and thresholds (README, section 2, "Method")

    private let text = 4.5
    private let icon = 3.0
    private let white: UInt = 0xFFFFFF
    /// `Color.dictusAccent.opacity(0.12)`: the toolbar and suggestion pills.
    private let pillTint = 0.12

    /// One checked pair: what the table's column is, its ratio and its threshold.
    private struct Check {
        let label: String
        let ratio: Double
        let threshold: Double
    }

    /// Every pair of the study's tables for `swatch` in `appearance`, in the tables' column
    /// order.
    private func checks(_ swatch: AccentSwatch, _ appearance: AccentAppearance) -> [Check] {
        let accent = swatch.accent
        switch appearance {
        case .light:
            let backdrop: UInt = 0xDDDFE3
            return [
                Check(label: "text on #F2F2F7", ratio: contrast(accent, 0xF2F2F7), threshold: text),
                Check(label: "text on #FFFFFF", ratio: contrast(accent, 0xFFFFFF), threshold: text),
                Check(label: "text on backdrop #DDDFE3", ratio: contrast(accent, backdrop), threshold: text),
                Check(label: "text on its 12 % pill", ratio: contrast(rgb(accent), over(accent, alpha: pillTint, backdrop)), threshold: text),
                Check(label: "icon on key #FFFFFF", ratio: contrast(accent, 0xFFFFFF), threshold: icon),
                Check(label: "white on accent", ratio: contrast(white, accent), threshold: icon),
                Check(label: "white on gradientEnd", ratio: contrast(white, swatch.gradientEnd), threshold: icon)
            ]
        case .dark:
            let backdrop: UInt = 0x171717
            return [
                Check(label: "text on #0A1628", ratio: contrast(accent, 0x0A1628), threshold: text),
                Check(label: "text on #161C2C", ratio: contrast(accent, 0x161C2C), threshold: text),
                Check(label: "text on #1C1C1E", ratio: contrast(accent, 0x1C1C1E), threshold: text),
                Check(label: "text on backdrop #171717", ratio: contrast(accent, backdrop), threshold: text),
                Check(label: "text on its 12 % pill", ratio: contrast(rgb(accent), over(accent, alpha: pillTint, backdrop)), threshold: text),
                Check(label: "icon on key #3D3D3D", ratio: contrast(accent, 0x3D3D3D), threshold: icon),
                Check(label: "white on accent", ratio: contrast(white, accent), threshold: icon),
                Check(label: "white on gradientEnd", ratio: contrast(white, swatch.gradientEnd), threshold: icon)
            ]
        }
    }

    /// The study's tables, "Contrast, light appearance" and "Contrast, dark appearance",
    /// as printed (two decimals), same column order as `checks`.
    private let studyLight: [(String, [Double])] = [
        ("Bleu, as shipped", [3.34, 3.73, 2.80, 2.49, 3.73, 3.73, 5.17]),
        ("Bleu, adjusted", [6.42, 7.16, 5.37, 4.50, 7.16, 7.16, 9.94]),
        ("Violet", [6.43, 7.17, 5.37, 4.51, 7.17, 7.17, 10.13]),
        ("Orchidée", [6.65, 7.42, 5.56, 4.51, 7.42, 7.42, 10.04]),
        ("Sarcelle", [6.39, 7.13, 5.35, 4.51, 7.13, 7.13, 9.95]),
        ("Or", [6.36, 7.09, 5.32, 4.51, 7.09, 7.09, 9.70]),
        ("Graphite", [6.31, 7.04, 5.28, 4.51, 7.04, 7.04, 9.75])
    ]

    private let studyDark: [(String, [Double])] = [
        ("Bleu, as shipped", [4.86, 4.55, 4.56, 4.80, 4.20, 2.91, 3.73, 5.17]),
        ("Bleu, adjusted", [5.29, 4.96, 4.97, 5.23, 4.52, 3.17, 3.43, 4.70]),
        ("Violet", [5.30, 4.97, 4.98, 5.24, 4.52, 3.18, 3.42, 4.70]),
        ("Orchidée", [5.19, 4.86, 4.87, 5.13, 4.51, 3.11, 3.49, 4.81]),
        ("Sarcelle", [5.25, 4.92, 4.92, 5.19, 4.50, 3.14, 3.45, 4.70]),
        ("Or", [6.02, 5.64, 5.65, 5.96, 5.06, 3.61, 3.01, 4.03]),
        ("Graphite", [5.36, 5.02, 5.03, 5.30, 4.53, 3.21, 3.39, 4.63])
    ]

    private struct UnknownStudyRow: Error { let name: String }

    /// The swatch each row of the study's tables is about.
    private func swatch(forStudyRow name: String, _ appearance: AccentAppearance) throws -> AccentSwatch {
        switch name {
        case "Bleu, as shipped": return AccentPalette.shippedBlue
        case "Bleu, adjusted": return AccentPalette.adjustedBlue(appearance)
        case "Violet": return AccentPalette.violet.swatch(appearance)
        case "Orchidée": return AccentPalette.orchid.swatch(appearance)
        case "Sarcelle": return AccentPalette.teal.swatch(appearance)
        case "Or": return AccentPalette.gold.swatch(appearance)
        case "Graphite": return AccentPalette.graphite.swatch(appearance)
        default: throw UnknownStudyRow(name: name)
        }
    }

    // MARK: - Every ratio of section 2

    /// Each ratio recomputed from the values in `AccentPalette` equals the study's table to
    /// its printed precision: the code carries the colours the study checked.
    func testEveryRatioMatchesTheStudysTables() throws {
        for (appearance, table) in [(AccentAppearance.light, studyLight), (.dark, studyDark)] {
            for (name, expected) in table {
                let computed = checks(try swatch(forStudyRow: name, appearance), appearance)
                XCTAssertEqual(computed.count, expected.count, "\(name) \(appearance)")
                for (check, printed) in zip(computed, expected) {
                    XCTAssertEqual(check.ratio, printed, accuracy: 0.005,
                                   "\(name), \(appearance), \(check.label): \(check.ratio) is not the study's \(printed)")
                }
            }
        }
    }

    /// Every colour a subscriber can pick, and the adjusted blue, at 4.5:1 or more for text
    /// and 3:1 or more for icons, on every background, in both appearances.
    func testEveryPickableColourAndTheAdjustedBluePassEveryCheck() {
        var swatches: [(String, AccentAppearance, AccentSwatch)] = []
        for appearance in AccentAppearance.allCases {
            for palette in AccentPalette.allCases where palette != .blue {
                swatches.append(("\(palette)", appearance, palette.swatch(appearance)))
            }
            swatches.append(("adjusted blue", appearance, AccentPalette.adjustedBlue(appearance)))
        }
        XCTAssertEqual(swatches.count, 12)
        for (name, appearance, swatch) in swatches {
            for check in checks(swatch, appearance) {
                XCTAssertGreaterThanOrEqual(check.ratio, check.threshold,
                                            "\(name), \(appearance), \(check.label): \(check.ratio) < \(check.threshold)")
            }
        }
    }

    /// The shipped blue keeps the failures the study found (section 2, "Pre-existing
    /// finding"): it is not held to the thresholds, and it is not changed here. If one of
    /// these starts passing, its values changed, which is a visible change for every user.
    func testTheShippedBlueKeepsTheFailuresTheStudyFound() {
        let failing = { (appearance: AccentAppearance) in
            self.checks(AccentPalette.shippedBlue, appearance).filter { $0.ratio < $0.threshold }.map(\.label)
        }
        XCTAssertEqual(failing(.light), ["text on #F2F2F7", "text on #FFFFFF", "text on backdrop #DDDFE3", "text on its 12 % pill"])
        XCTAssertEqual(failing(.dark), ["text on its 12 % pill", "icon on key #3D3D3D"])
    }

    // MARK: - The values against palette.csv

    /// The study's `palette.csv`, read from the repository: every `kept` row of the six
    /// colours, and both blue rows, equal the values in `AccentPalette`.
    func testTheValuesAreTheKeptRowsOfPaletteCSV() throws {
        let csv = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("docs/research/1186-accent-colour/palette.csv")
        let lines = try String(contentsOf: csv, encoding: .utf8).split(separator: "\n").dropFirst()
        let names: [String: AccentPalette] = [
            "Violet": .violet, "Orchidée": .orchid, "Sarcelle": .teal, "Or": .gold, "Graphite": .graphite
        ]
        var compared = 0
        for line in lines {
            let fields = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard fields.count >= 10, fields[9] == "kept" else { continue }
            let appearance: AccentAppearance = fields[1] == "dark" ? .dark : .light
            let fromCSV = AccentSwatch(accent: try hex(fields[4]), highlight: try hex(fields[6]),
                                       gradientStart: try hex(fields[7]), gradientEnd: try hex(fields[8]))
            let inCode: AccentSwatch
            switch (fields[0], fields[2]) {
            case ("Bleu (shipped)", "shipped"): inCode = AccentPalette.blue.swatch(appearance)
            case ("Bleu (shipped)", "solved"): inCode = AccentPalette.adjustedBlue(appearance)
            case (let name, _):
                inCode = try XCTUnwrap(names[name], "a kept colour the code does not have: \(name)").swatch(appearance)
            }
            XCTAssertEqual(inCode, fromCSV, "\(fields[0]) \(fields[1]) \(fields[2])")
            compared += 1
        }
        // 2 shipped blue + 2 adjusted blue + 5 colours × 2 appearances.
        XCTAssertEqual(compared, 14)
    }

    private func hex(_ field: String) throws -> UInt {
        try XCTUnwrap(UInt(field.dropFirst(), radix: 16), "not a colour: \(field)")
    }

    func testThePaletteIsTheSixColoursPierreKept() {
        XCTAssertEqual(AccentPalette.allCases.map(\.rawValue), ["blue", "violet", "orchid", "teal", "gold", "graphite"])
    }

    /// Blue is the shipped blue in both appearances: the default draws today's pixels.
    func testBlueIsTheShippedBlueInBothAppearances() {
        let shipped = AccentSwatch(accent: 0x3D7EFF, highlight: 0x6BA3FF, gradientStart: 0x6BA3FF, gradientEnd: 0x2563EB)
        XCTAssertEqual(AccentPalette.blue.swatch(.light), shipped)
        XCTAssertEqual(AccentPalette.blue.swatch(.dark), shipped)
        XCTAssertEqual(AccentChoice.shippedBlue.swatch(.light), shipped)
        XCTAssertEqual(AccentChoice.shippedBlue.swatch(.dark), shipped)
    }

    func testTheAdjustedBlueIsKeptOnlyOnBlue() {
        XCTAssertTrue(AccentChoice(palette: .blue, usesAdjustedBlue: true).usesAdjustedBlue)
        XCTAssertEqual(AccentChoice(palette: .blue, usesAdjustedBlue: true).swatch(.light).accent, 0x0D4DCA)
        for palette in AccentPalette.allCases where palette != .blue {
            let choice = AccentChoice(palette: palette, usesAdjustedBlue: true)
            XCTAssertFalse(choice.usesAdjustedBlue, "\(palette)")
            XCTAssertEqual(choice.swatch(.light), palette.swatch(.light))
        }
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
    }

    func testBothSwitchesAreOffAndThePaletteIsBlueWhenNothingIsStored() {
        let settings = AccentSettings(store: defaults, channel: .testBuild)
        XCTAssertFalse(settings.proPaletteSwitch)
        XCTAssertFalse(settings.adjustedBlueSwitch)
        XCTAssertEqual(settings.palette, .blue)
    }

    func testAnUnknownStoredColourReadsAsBlue() {
        defaults.set("rose", forKey: AccentSettings.Keys.palette)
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
        store(palette: .violet, proSwitch: false)
        XCTAssertEqual(effective(.testBuild, pro: true), .shippedBlue)
        XCTAssertEqual(proReads, 0)
    }

    // MARK: The Pro palette

    func testTheStoredColourActsWithItsSwitchOnAndPro() {
        store(palette: .teal, proSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .teal))
    }

    /// Not Pro (never subscribed, or Pro lapsed): blue, and the choice is kept for when Pro
    /// comes back.
    func testWithoutProTheColourIsBlueAndTheChoiceIsKept() {
        store(palette: .orchid, proSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: false), .shippedBlue)
        XCTAssertEqual(defaults.string(forKey: AccentSettings.Keys.palette), "orchid")
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .orchid))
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
        store(palette: .gold, proSwitch: true, adjustedSwitch: true)
        XCTAssertEqual(effective(.testBuild, pro: true), AccentChoice(palette: .gold))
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
        store(palette: .violet, proSwitch: true, adjustedSwitch: true)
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
        store(palette: .violet, proSwitch: true, adjustedSwitch: true)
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
        for palette in AccentPalette.allCases where palette != .blue {
            XCTAssertEqual(AccentChoice(palette: palette).liveActivitySwatch, palette.swatch(.dark), "\(palette)")
        }
    }
}
