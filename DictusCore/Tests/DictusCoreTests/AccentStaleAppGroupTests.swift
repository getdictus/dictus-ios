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
            choice = AccentSettings.effective(store: store, isPro: isPro)
        }

        func reload() -> Bool {
            let next = AccentSettings.effective(store: store, isPro: isPro)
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
        var skipped: [(AccentRefresh.Reason, String)] = []
        let refresh = AccentRefresh(
            reload: theme.reload,
            observe: { _ in },
            log: { _, _ in },
            readCheck: {
                .init(AppGroupReadCheck.state(of: stale, protectedData: self.unlocked, fileValues: fileValues))
            },
            logSkip: { skipped.append(($0, $1)) }
        )

        refresh.keyboardWillAppear()

        XCTAssertEqual(theme.choice.palette, .mint, "a stale view must not turn the keyboard blue")
        XCTAssertEqual(skipped.map(\.0), [.appearance])
        XCTAssertTrue(skipped.first?.1.hasPrefix("stale(missing=") == true, "the skip names the stale state")
    }

    func testBeforeFirstUnlockTheColourIsKept() throws {
        let file = try proInstall(palette: .lavender)
        let theme = Theme(store: file, isPro: true)
        theme.store = try scratchStore()
        let refresh = AccentRefresh(
            reload: theme.reload,
            observe: { _ in },
            log: { _, _ in },
            readCheck: { .init(.protected) }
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
            readCheck: { .init(AppGroupReadCheck.state(of: store, protectedData: self.unlocked, fileValues: fileValues)) },
            logSkip: { _, _ in skipped += 1 }
        )

        // Pro lapses: a trusted read returns blue, and blue is drawn.
        theme.isPro = false
        XCTAssertTrue(refresh.refresh(.appearance))
        XCTAssertEqual(theme.choice, .shippedBlue)
        XCTAssertEqual(skipped, 0)
    }

    // MARK: - The keyboard's read check, against a real preferences file

    private func scratchFile(_ contents: Data?) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AccentStaleAppGroupTests.\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("group.plist")
        if let contents { try contents.write(to: url) }
        return url
    }

    func testAMalformedFileIsNotTrusted() throws {
        let url = try scratchFile(Data("not a property list".utf8))
        XCTAssertEqual(AccentRefresh.readCheck(fileAt: url, store: try scratchStore()),
                       .untrusted("unreadableFile"),
                       "a file that exists but cannot be decoded is not a new install")
    }

    func testAMalformedFileKeepsTheProColour() throws {
        let theme = Theme(store: try proInstall(palette: .mint), isPro: true)
        let url = try scratchFile(Data("not a property list".utf8))
        let stale = try scratchStore()
        theme.store = stale
        theme.isPro = false
        let refresh = AccentRefresh(
            reload: theme.reload,
            observe: { _ in },
            log: { _, _ in },
            readCheck: { AccentRefresh.readCheck(fileAt: url, store: stale) }
        )

        refresh.keyboardWillAppear()

        XCTAssertEqual(theme.choice.palette, .mint)
    }

    /// A plist whose directory the process cannot traverse: `fileExists` says false, as for
    /// a new install, and only the read's error tells the two apart.
    func testAFileBehindADeniedDirectoryIsNotTrusted() throws {
        let install = try proInstall(palette: .mint)
        let data = try PropertyListSerialization.data(
            fromPropertyList: install.dictionaryRepresentation(), format: .binary, options: 0)
        let url = try scratchFile(data)
        let directory = url.deletingLastPathComponent()
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: directory.path)
        addTeardownBlock {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        }
        XCTAssertThrowsError(try Data(contentsOf: url), "the test needs a read that is denied")

        XCTAssertEqual(AccentRefresh.readCheck(fileAt: url, store: try scratchStore()),
                       .untrusted("unreadableFile"),
                       "a denied read is not a new install")
    }

    func testOnlyANoSuchFileErrorIsANewInstall() throws {
        let url = URL(fileURLWithPath: "/nonexistent/group.plist")
        let store = try scratchStore()
        func check(_ error: Error) -> AccentRefresh.ReadCheck {
            AccentRefresh.readCheck(fileAt: url, store: store, read: { _ in throw error })
        }
        XCTAssertEqual(check(CocoaError(.fileReadNoSuchFile)), .trusted)
        XCTAssertEqual(check(NSError(domain: NSPOSIXErrorDomain, code: Int(ENOENT))), .trusted)
        XCTAssertEqual(check(CocoaError(.fileReadNoPermission)), .untrusted("unreadableFile"))
        XCTAssertEqual(check(NSError(domain: NSPOSIXErrorDomain, code: Int(EACCES))), .untrusted("unreadableFile"))
        XCTAssertEqual(check(NSError(domain: NSPOSIXErrorDomain, code: Int(EIO))), .untrusted("unreadableFile"))
        XCTAssertEqual(check(CocoaError(.fileReadUnknown)), .untrusted("unreadableFile"))
    }

    /// No container URL means the process cannot see the App Group file at all: nothing
    /// proves a new install, so the colour already drawn is kept.
    func testNoContainerURLIsNotTrusted() throws {
        XCTAssertEqual(AccentRefresh.readCheck(fileAt: nil, store: try scratchStore()),
                       .untrusted("noContainerURL"))
    }

    func testNoFileIsANewInstallAndTrusted() throws {
        let url = try scratchFile(nil)
        XCTAssertEqual(AccentRefresh.readCheck(fileAt: url, store: try scratchStore()), .trusted)
    }

    func testAReadableFileIsComparedWithTheStore() throws {
        let install = try proInstall(palette: .mint)
        let data = try PropertyListSerialization.data(
            fromPropertyList: install.dictionaryRepresentation(), format: .binary, options: 0)
        let url = try scratchFile(data)

        XCTAssertEqual(AccentRefresh.readCheck(fileAt: url, store: install), .trusted)
        guard case .untrusted(let why) = AccentRefresh.readCheck(fileAt: url, store: try scratchStore()) else {
            return XCTFail("an empty store against a full file is stale")
        }
        XCTAssertTrue(why.hasPrefix("stale(missing="))
    }

    func testTheSkipLineNamesTheState() {
        XCTAssertEqual(AccentRefresh.describe(.protected), "protected")
        XCTAssertEqual(AccentRefresh.describe(.stale(missingKeys: ["a", "b"])), "stale(missing=a,b)")
        XCTAssertEqual(AccentRefresh.describe(.trusted), "trusted")
    }
}
