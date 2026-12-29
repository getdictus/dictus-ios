// DictusCore/Tests/DictusCoreTests/AccentReturnKeyRepaintTests.swift
// The keyboard's acting return key repaints when the accent changes, and the app pings the
// keyboard when Pro changes (#1305 review), dropping a colour previewed in Appearance.
//
// WHY the source for the keyboard half: `KeyboardView` is the keyboard's and iOS-only, and
// this suite runs on the Mac, so the call site is read, as in `AccentFillCallSiteTests`.
// `AccentTheme` is iOS-only too: its notification is tested when the suite runs on the
// iOS Simulator destination, and its call site on the Mac.
import XCTest
@testable import DictusCore

final class AccentReturnKeyRepaintTests: XCTestCase {

    /// The return key keeps the fill it was built with, and `updateReturnKey` returns early
    /// on an unchanged field. A changed accent must reach the cell past that guard.
    func testTheKeyboardRepaintsTheReturnKeyOnAnAccentChange() throws {
        let keyboard = try source("DictusKeyboard/Vendored/Views/KeyboardView.swift")
        XCTAssertTrue(keyboard.contains("selector: #selector(accentDidChange)"))
        XCTAssertTrue(keyboard.contains("name: AccentTheme.didChange"))
        XCTAssertTrue(keyboard.contains(
            "@objc private func accentDidChange() { reconfigureReturnKey(returnKeyAppearance) }"))
        let update = try XCTUnwrap(keyboard.range(of: "func updateReturnKey(_ appearance: ReturnKeyAppearance) {"))
        let body = keyboard[update.upperBound...].prefix(250)
        XCTAssertTrue(body.contains("guard appearance != returnKeyAppearance else { return }"))
        XCTAssertTrue(body.contains("reconfigureReturnKey(appearance)"))
    }

    /// The post sits after the change, so an unchanged reload posts nothing.
    func testTheThemePostsOnlyAfterAChange() throws {
        let theme = try source("DictusCore/Sources/DictusCore/Design/AccentTheme.swift")
        let reload = try XCTUnwrap(theme.range(of: "public func reload() -> Bool {"))
        let body = String(theme[reload.upperBound...].prefix(500))
        let guardRange = try XCTUnwrap(body.range(of: "guard next != choice else { return false }"))
        let post = try XCTUnwrap(body.range(of: "NotificationCenter.default.post(name: Self.didChange, object: self)"))
        XCTAssertLessThan(guardRange.lowerBound, post.lowerBound)
    }

    /// Pro starting or ending changes the colour drawn without any colour edit: the app pings
    /// the keyboard, so one left on screen in another app follows (#1305 review).
    func testAProChangePingsTheKeyboard() throws {
        let app = try source("DictusApp/Views/MainTabView.swift")
        let start = try XCTUnwrap(app.range(of: ".onChange(of: proStatus.isProActive) { _, _ in"))
        let body = String(app[start.upperBound...].prefix(200))
        let reload = try XCTUnwrap(body.range(of: "AccentTheme.shared.preview(nil)"))
        let ping = try XCTUnwrap(body.range(of: "DarwinNotificationCenter.post(DarwinNotificationName.accentChanged)"))
        XCTAssertLessThan(reload.lowerBound, ping.lowerBound)
        XCTAssertLessThan(ping.lowerBound, try XCTUnwrap(body.range(of: "}")).lowerBound)
    }

    /// Pro landing while Appearance is open: the selected swatch goes back to the saved
    /// colour, the one the app draws once `MainTabView` drops the preview (#1305 review).
    func testAppearanceResetsItsSwatchWhenProStarts() throws {
        let view = try source("DictusApp/Views/AppearanceSettingsView.swift")
        let start = try XCTUnwrap(view.range(of: ".onChange(of: proStatus.isProActive) { _, isPro in"))
        let body = String(view[start.upperBound...].prefix(250))
        let pro = try XCTUnwrap(body.range(of: "if isPro {"))
        let reset = try XCTUnwrap(body.range(of: "shown = settings.palette"))
        let lapse = try XCTUnwrap(body.range(of: "AccentTheme.shared.preview(choice(shown))"))
        XCTAssertLessThan(pro.lowerBound, reset.lowerBound)
        XCTAssertLessThan(reset.lowerBound, lapse.lowerBound)
    }

    #if os(iOS)
    /// A free user previews rose while mint is saved; Pro lands and the app clears the
    /// preview: the saved mint is drawn, and the change posts for the return key.
    func testClearingThePreviewOnProDrawsTheSavedColour() {
        let saved = AccentChoice(palette: .mint)
        var stored = AccentChoice.shippedBlue
        let theme = AccentTheme(read: { stored })
        theme.preview(AccentChoice(palette: .rose))
        XCTAssertEqual(theme.choice, AccentChoice(palette: .rose))

        stored = saved
        XCTAssertFalse(theme.reload(), "a reload alone keeps drawing the preview")
        XCTAssertEqual(theme.choice, AccentChoice(palette: .rose))
        XCTAssertTrue(theme.preview(nil))
        XCTAssertEqual(theme.choice, saved)
    }

    func testAChangedChoicePostsOnceAndAnUnchangedOneNever() {
        var stored = AccentChoice.shippedBlue
        let theme = AccentTheme(read: { stored })
        var posts = 0
        let observer = NotificationCenter.default.addObserver(
            forName: AccentTheme.didChange, object: theme, queue: nil) { _ in posts += 1 }
        defer { NotificationCenter.default.removeObserver(observer) }

        XCTAssertFalse(theme.reload())
        XCTAssertEqual(posts, 0)
        stored = AccentChoice(palette: .lavender)
        XCTAssertTrue(theme.reload())
        XCTAssertEqual(posts, 1)
        XCTAssertFalse(theme.reload())
        XCTAssertEqual(posts, 1)
    }
    #endif

    /// The file's code, comment lines left out.
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            .split(separator: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }
}
