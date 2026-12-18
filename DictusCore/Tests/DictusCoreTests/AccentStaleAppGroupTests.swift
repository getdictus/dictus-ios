// DictusCore/Tests/DictusCoreTests/AccentStaleAppGroupTests.swift
// A keyboard whose App Group view is stale keeps the Pro colour it draws (#1303).
import XCTest
@testable import DictusCore

final class AccentStaleAppGroupTests: XCTestCase {

    private var suites: [String] = []

    override func tearDown() {
        suites.forEach { UserDefaults().removePersistentDomain(forName: $0) }
        suites = []
        super.tearDown()
    }

    private func scratchStore() throws -> UserDefaults {
        let name = "AccentStaleAppGroupTests.\(UUID().uuidString)"
        suites.append(name)
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }

    /// The keyboard's theme, as `AccentTheme` holds it, rereading through the real rule
    /// (`AccentSettings.effective`) from whichever store the process sees.
    private final class Theme {
        var choice: AccentChoice
        var store: UserDefaults
        var isPro: Bool

        init(store: UserDefaults, isPro: Bool) {
            self.store = store
            self.isPro = isPro
            choice = AccentSettings.effective(store: store, channel: .testBuild, isPro: isPro)
        }

        func reload() -> Bool {
            let next = AccentSettings.effective(store: store, channel: .testBuild, isPro: isPro)
            guard next != choice else { return false }
            choice = next
            return true
        }
    }

    /// What an onboarded install with a Pro colour holds in its App Group.
    private func proInstall(palette: AccentPalette) throws -> UserDefaults {
        let store = try scratchStore()
        store.set(true, forKey: SharedKeys.hasCompletedOnboarding)
        store.set("fr", forKey: SharedKeys.language)
        store.set(true, forKey: SharedKeys.liveActivityEnabled)
        store.set(true, forKey: AccentSettings.Keys.proPaletteSwitch)
        store.set(palette.rawValue, forKey: AccentSettings.Keys.palette)
        return store
    }

    private let unlocked = FixedProtectedData(isProtectedDataAvailable: true)

    func testAStaleViewKeepsTheProColourAlreadyDrawn() throws {
        let file = try proInstall(palette: .mint)
        let fileValues = file.dictionaryRepresentation()
        let theme = Theme(store: file, isPro: true)
        XCTAssertEqual(theme.choice.palette, .mint, "the first read of the process draws the Pro colour")

        // The process's view goes stale (#868): the store returns nothing, the file still
        // holds every value, and the entitlement reads as not Pro.
        let stale = try scratchStore()
        theme.store = stale
        theme.isPro = false
        var skipped: [(AccentRefresh.Reason, AppGroupReadState)] = []
        let refresh = AccentRefresh(
            reload: theme.reload,
            observe: { _ in },
            log: { _, _ in },
            readState: { AppGroupReadCheck.state(of: stale, protectedData: self.unlocked, fileValues: fileValues) },
            logSkip: { skipped.append(($0, $1)) }
        )

        refresh.keyboardWillAppear()

        XCTAssertEqual(theme.choice.palette, .mint, "a stale view must not turn the keyboard blue")
        XCTAssertEqual(skipped.map(\.0), [.appearance])
        if case .stale = skipped.first?.1 {} else { XCTFail("the skip names the stale state") }
    }

    func testBeforeFirstUnlockTheColourIsKept() throws {
        let file = try proInstall(palette: .lavender)
        let theme = Theme(store: file, isPro: true)
        theme.store = try scratchStore()
        let refresh = AccentRefresh(
            reload: theme.reload,
            observe: { _ in },
            log: { _, _ in },
            readState: { .protected }
        )

        XCTAssertFalse(refresh.refresh(.darwin))
        XCTAssertEqual(theme.choice.palette, .lavender)
    }

    func testATrustedViewStillRereads() throws {
        let store = try proInstall(palette: .mint)
        let theme = Theme(store: store, isPro: true)
        let fileValues = store.dictionaryRepresentation()
        var skipped = 0
        let refresh = AccentRefresh(
            reload: theme.reload,
            observe: { _ in },
            log: { _, _ in },
            readState: { AppGroupReadCheck.state(of: store, protectedData: self.unlocked, fileValues: fileValues) },
            logSkip: { _, _ in skipped += 1 }
        )

        // Pro lapses: a trusted read returns blue, and blue is drawn.
        theme.isPro = false
        XCTAssertTrue(refresh.refresh(.appearance))
        XCTAssertEqual(theme.choice, .shippedBlue)
        XCTAssertEqual(skipped, 0)
    }

    func testTheSkipLineNamesTheState() {
        XCTAssertEqual(AccentRefresh.describe(.protected), "protected")
        XCTAssertEqual(AccentRefresh.describe(.stale(missingKeys: ["a", "b"])), "stale(missing=a,b)")
        XCTAssertEqual(AccentRefresh.describe(.trusted), "trusted")
    }
}
