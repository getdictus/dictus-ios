// DictusAppTests/KeyGridWidthTests.swift
import UIKit.UIGestureRecognizerSubclass
import XCTest
import DictusCore

/// The keyboard's key grid when iPadOS takes its width away and gives it back (#1367), as it
/// does on the switch to Dictus from Apple's floating keyboard.
///
/// `GiellaKeyboardView` belongs to the keyboard extension, which a unit test cannot import, so
/// this target compiles the view's own sources.
@MainActor
final class KeyGridWidthTests: XCTestCase {
    /// Too short for Apple's key plane, so every device lays out the even grid, as the
    /// floating iPad keyboard does.
    private let grid = CGSize(width: 320, height: 150)
    private let rows = ["azertyuiop", "qsdfghjklm", "wxcvbnQSDF", "GHJKLMWXCV"]

    /// The width goes through Auto Layout, as in the extension: `bounds.didSet` runs.
    func testKeysAreSizedAgainAfterAConstraintTookTheWidthAway() throws {
        try checkKeysAreSizedAgain { keyboard in
            keyboard.translatesAutoresizingMaskIntoConstraints = false
            let width = keyboard.widthAnchor.constraint(equalToConstant: self.grid.width)
            let host = try XCTUnwrap(keyboard.superview)
            NSLayoutConstraint.activate([
                width,
                keyboard.heightAnchor.constraint(equalToConstant: self.grid.height),
                keyboard.leadingAnchor.constraint(equalTo: host.leadingAnchor),
                keyboard.topAnchor.constraint(equalTo: host.topAnchor, constant: 200)
            ])
            return {
                width.constant = $0
                host.layoutIfNeeded()
            }
        }
    }

    /// The width goes through `frame`, which does not call `bounds.didSet`.
    func testKeysAreSizedAgainAfterAFrameTookTheWidthAway() throws {
        try checkKeysAreSizedAgain { keyboard in
            return {
                keyboard.frame.size.width = $0
                keyboard.layoutIfNeeded()
            }
        }
    }

    /// Keys sized while the grid had no width are sized again on the next turn of the main
    /// queue: they span the grid, and a tap types the key drawn under it.
    private func checkKeysAreSizedAgain(
        settingWidthWith makeSetter: (GiellaKeyboardView) throws -> (CGFloat) -> Void
    ) throws {
        let typed = TypedKeys()
        let keyboard = makeKeyboard(delegate: typed)
        let window = try show(keyboard)
        defer { window.isHidden = true }
        let setWidth = try makeSetter(keyboard)
        setWidth(grid.width)
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        nextMainQueueTurn()
        keys.layoutIfNeeded()
        assertKeysSpanTheGrid(keys)

        // 320 → 0: the flow layout asks for the sizes when the keyboard has no width and the
        // collection view still has its old one, as on the real switch.
        keyboard.bounds.size.width = 0
        keys.collectionViewLayout.invalidateLayout()
        XCTAssertEqual(width(of: IndexPath(item: 0, section: 0), in: keys), EvenKeyGrid.minimumSide)
        setWidth(0)
        // 0 → 320 in the same turn: UIKit keeps those sizes.
        setWidth(grid.width)
        XCTAssertEqual(width(of: IndexPath(item: 0, section: 0), in: keys), EvenKeyGrid.minimumSide,
                       "the sizes are not stale, so this test proves nothing about the reload")

        nextMainQueueTurn()
        keys.layoutIfNeeded()
        assertKeysSpanTheGrid(keys)
        assertTapsTypeTheKeysDrawn(on: keyboard, typed: typed)
    }

    // MARK: - The docked iPad's rows (#1354)

    /// Docked and floating, the keyboard has neither the same rows nor as many keys in each. The
    /// floating one has five here, as with the number row on.
    private let floatingRows = ["1234567890", "azertyuiop", "qsdfghjklm", "wxcvbnQ", "GHJ"]
    private let dockedRows = ["azertyuiopA", "qsdfghjklmB", "CwxcvbnDEFG", "HIJKLM"]
    private let docked = CGSize(width: 820, height: 284)

    /// Docked → 0 → floating → 0 → floating → 0 → docked, as iPadOS does, with the sizes asked
    /// for while there is no width.
    func testUnevenRowsFollowTheWidthThroughZero() throws {
        try useIPad()
        let typed = TypedKeys()
        let keyboard = makeKeyboard(delegate: typed, rows: floatingRows, padLayout: layout(dockedRows))
        let window = try show(keyboard, size: docked)
        defer { window.isHidden = true }
        keyboard.update()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        try assertKeysTypeTheirLetters(dockedRows, width: docked.width, on: keyboard, keys: keys, typed: typed)

        for (width, rows) in [(320, floatingRows), (320, floatingRows), (docked.width, dockedRows)] {
            keyboard.bounds.size.width = 0
            // The rows on screen keep their number and their keys until a width comes back.
            let onScreen = (0..<keys.numberOfSections).map { keys.numberOfItems(inSection: $0) }
            keys.collectionViewLayout.invalidateLayout()
            for section in onScreen.indices {
                let last = IndexPath(item: onScreen[section] - 1, section: section)
                XCTAssertGreaterThan(self.width(of: last, in: keys) ?? 0, 0, "row \(section), no width")
                XCTAssertEqual(keyboard.collectionView(keys, numberOfItemsInSection: section), onScreen[section])
            }
            XCTAssertEqual(keyboard.numberOfSections(in: keys), onScreen.count)
            keyboard.bounds.size.width = width
            keyboard.layoutIfNeeded()
            try assertKeysTypeTheirLetters(rows, width: width, on: keyboard, keys: keys, typed: typed)
        }
    }

    /// The same through `frame`, which does not call `bounds.didSet`: only the deferred check
    /// sees the new width, so it has to bring the rows with the sizes.
    func testUnevenRowsFollowAWidthSetThroughTheFrame() throws {
        try useIPad()
        let typed = TypedKeys()
        let keyboard = makeKeyboard(delegate: typed, rows: floatingRows, padLayout: layout(dockedRows))
        let window = try show(keyboard, size: docked)
        defer { window.isHidden = true }
        keyboard.update()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        try assertKeysTypeTheirLetters(dockedRows, width: docked.width, on: keyboard, keys: keys, typed: typed)
        for (width, rows) in [(320, floatingRows), (docked.width, dockedRows)] {
            keyboard.frame.size.width = 0
            keyboard.layoutIfNeeded()
            keyboard.frame.size.width = width
            keyboard.layoutIfNeeded()
            try assertKeysTypeTheirLetters(rows, width: width, on: keyboard, keys: keys, typed: typed)
        }
    }

    /// The 13" iPad's five rows (#1355), with tab, caps lock and a return over rows 2 and 3, go
    /// through 0 to the floating keyboard's four and back, with no key lost or misread.
    func testThirteenInchRowsFollowTheWidthThroughZero() throws {
        try useIPad()
        let floating = ["azertyuiop", "qsdfghjklm", "wxcvbnQ", "GHJ"]
        let docked = ["@&é'(§è!çà)-B", "⇥azertyuiopC€⏎", "⇪qsdfghjklmù`⏎", "<wxcvbn,;:=", "DEF"]
        let size = CGSize(width: 1032, height: 349)
        let typed = TypedKeys()
        let keyboard = makeKeyboard(delegate: typed, rows: floating, padLayout: layout(docked))
        let window = try show(keyboard, size: size)
        defer { window.isHidden = true }
        keyboard.update()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        try assertKeysTypeTheirLetters(docked, width: size.width, on: keyboard, keys: keys, typed: typed)
        for (width, rows) in [(320, floating), (size.width, docked), (320, floating), (size.width, docked)] {
            keyboard.bounds.size.width = 0
            keys.collectionViewLayout.invalidateLayout()
            // Drawn again with no width, as a page change does.
            keyboard.update()
            keys.layoutIfNeeded()
            keyboard.bounds.size.width = width
            keyboard.layoutIfNeeded()
            try assertKeysTypeTheirLetters(rows, width: width, on: keyboard, keys: keys, typed: typed)
        }
    }

    /// VoiceOver says caps lock is selected while it is on, as its glyph is filled (#1355).
    func testCapsLockIsSelectedWhileItIsOn() throws {
        try useIPad()
        let docked = ["@&é'(§è!çà)-B", "⇥azertyuiopC€⏎", "⇪qsdfghjklmù`⏎", "<wxcvbn,;:=", "DEF"]
        let keyboard = makeKeyboard(delegate: TypedKeys(), padLayout: layout(docked))
        let window = try show(keyboard, size: CGSize(width: 1032, height: 349))
        defer { window.isHidden = true }
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        for (page, isOn) in [(KeyboardPage.normal, false), (.capslock, true), (.shifted, false), (.capslock, true), (.normal, false)] {
            keyboard.page = page
            keys.layoutIfNeeded()
            let cell = keys.cellForItem(at: IndexPath(item: 0, section: 2)) as? GiellaKeyboardView.KeyCell
            let key = try XCTUnwrap(cell?.keyView)
            XCTAssertTrue(key.isAccessibilityElement)
            XCTAssertEqual(key.accessibilityTraits.contains(.selected), isOn, "\(page)")
        }
    }

    /// The 13" iPad's tall return is one key for VoiceOver too: one element, over both rows.
    func testTheTallReturnIsOneElementOverItsTwoRows() throws {
        let screen = UIScreen.main.bounds
        try XCTSkipIf(min(screen.width, screen.height) < 1000, "only the 13-inch iPad draws it")
        try useIPad()
        let docked = ["@&é'(§è!çà)-B", "⇥azertyuiopC€⏎", "⇪qsdfghjklmù`⏎", "<wxcvbn,;:=", "DEF"]
        let keyboard = makeKeyboard(delegate: TypedKeys(), padLayout: layout(docked))
        let window = try show(keyboard, size: CGSize(width: 1032, height: 349))
        defer { window.isHidden = true }
        keyboard.update()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        keys.layoutIfNeeded()
        func cell(_ section: Int) throws -> GiellaKeyboardView.KeyCell {
            try XCTUnwrap(keys.cellForItem(at: IndexPath(item: 13, section: section)) as? GiellaKeyboardView.KeyCell)
        }
        let upper = try XCTUnwrap(cell(1).keyView), lower = try XCTUnwrap(cell(2).keyView)
        try cell(1).layoutIfNeeded()
        XCTAssertTrue(upper.isAccessibilityElement)
        XCTAssertFalse(lower.isAccessibilityElement)
        // Sizes only: without VoiceOver running, UIKit gives no place on the screen here.
        let row = try cell(1).bounds.height
        XCTAssertGreaterThan(upper.accessibilityFrame.height, row * 1.5)
        XCTAssertLessThan(upper.accessibilityFrame.height, row * 2)
        let a = try XCTUnwrap(keys.cellForItem(at: IndexPath(item: 1, section: 1)) as? GiellaKeyboardView.KeyCell)
        a.layoutIfNeeded()
        XCTAssertLessThanOrEqual(try XCTUnwrap(a.keyView).accessibilityFrame.height, row)
        if #available(iOS 18.0, *) {
            let half = keyboard.convert(try cell(2).bounds, from: try cell(2))
            let found = keyboard.accessibilityHitTest(CGPoint(x: half.midX, y: half.midY), event: nil)
            XCTAssertTrue(found as? KeyView === upper, "a touch on the lower half finds the whole key")
        }
    }

    /// The capital a sentence starts with is for the letters: « , » stays « , » as on Apple's
    /// iPad keyboard, and only a tapped shift makes it « ? ».
    func testASentenceCapitalKeepsTheLowerSymbols() throws {
        try useIPad()
        let typed = TypedKeys()
        let keyboard = makeKeyboard(delegate: typed, rows: floatingRows, padLayout: KeyboardDefinition.Layout(
            normal: page(["azertyu,"]), shifted: page(["AZERTYU?"]), symbols1: page(["12"]), symbols2: page(["34"]),
            capslock: page(["AZERTYU,"])
        ))
        let window = try show(keyboard, size: docked)
        defer { window.isHidden = true }
        keyboard.update()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        func check(_ row: String, line: UInt = #line) throws {
            try assertKeysTypeTheirLetters([row], width: docked.width, on: keyboard, keys: keys, typed: typed, line: line)
        }
        keyboard.page = .shifted
        try check("AZERTYU,")
        keyboard.isManualShift = true
        try check("AZERTYU?")
        keyboard.isManualShift = false
        keyboard.page = .normal
        try check("azertyu,")
        // The floating keyboard keeps the iPhone's shifted page.
        keyboard.bounds.size.width = 320
        keyboard.layoutIfNeeded()
        keyboard.page = .shifted
        try assertKeysTypeTheirLetters(floatingRows, width: 320, on: keyboard, keys: keys, typed: typed)
    }

    /// What changes while the grid has no width waits for it: the keyboard answers for the rows
    /// it last drew, whatever becomes of shift and of the field, then draws the new ones.
    func testChangesMadeWithoutAWidthWaitForIt() throws {
        try checkChangesMadeWithoutAWidth { keyboard in { keyboard.bounds.size.width = $0 } }
    }

    /// The same through `frame`, back to the width the rows were built for.
    func testChangesMadeWithoutAWidthSetThroughTheFrameWaitForIt() throws {
        try checkChangesMadeWithoutAWidth { keyboard in { keyboard.frame.size.width = $0 } }
    }

    private func checkChangesMadeWithoutAWidth(
        settingWidthWith makeSetter: (GiellaKeyboardView) -> (CGFloat) -> Void
    ) throws {
        try useIPad()
        let typed = TypedKeys()
        // The shifted page alone has a key more in an ordinary field, and all have in a URL field.
        func pages(_ extra: String) -> KeyboardDefinition.Layout {
            KeyboardDefinition.Layout(
                normal: page(["azerty", "qs" + extra]), shifted: page(["AZERTY", "QS?!" + extra]),
                symbols1: page(["123456", "78"]), symbols2: page(["654321", "87"]), capslock: page(["AZERTY", "QS" + extra]))
        }
        let keyboard = makeKeyboard(delegate: typed, rows: floatingRows, padLayout: pages(""), padFieldLayout: pages("."))
        let window = try show(keyboard, size: docked)
        defer { window.isHidden = true }
        let setWidth = makeSetter(keyboard)
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        keyboard.isManualShift = true
        keyboard.page = .shifted
        keyboard.update()
        try assertKeysTypeTheirLetters(["AZERTY", "QS?!"], width: docked.width, on: keyboard, keys: keys, typed: typed)

        func withoutAWidth(_ drawn: [String], _ change: () -> Void, line: UInt = #line) {
            setWidth(0)
            change()
            XCTAssertEqual(keyboard.numberOfSections(in: keys), drawn.count, "rows, no width", line: line)
            for section in drawn.indices {
                XCTAssertEqual(keyboard.collectionView(keys, numberOfItemsInSection: section), drawn[section].count,
                               "row \(section): keys, no width", line: line)
            }
            setWidth(docked.width)
            keyboard.layoutIfNeeded()
        }
        // A sentence starts: the automatic capital has fewer keys than the tapped shift.
        withoutAWidth(["AZERTY", "QS?!"]) { keyboard.isManualShift = false }
        try assertKeysTypeTheirLetters(["AZERTY", "QS"], width: docked.width, on: keyboard, keys: keys, typed: typed)
        // The cursor moves to a URL field.
        withoutAWidth(["AZERTY", "QS"]) { XCTAssertTrue(keyboard.replaceDefinitionInPlace(inURLField(keyboard.definition))) }
        try assertKeysTypeTheirLetters(["AZERTY", "QS."], width: docked.width, on: keyboard, keys: keys, typed: typed)
        // And the page itself.
        withoutAWidth(["AZERTY", "QS."]) { keyboard.page = .symbols1 }
        try assertKeysTypeTheirLetters(["123456", "78"], width: docked.width, on: keyboard, keys: keys, typed: typed)
    }

    private func inURLField(_ definition: KeyboardDefinition) -> KeyboardDefinition {
        let rows = definition.currentDeviceLayout ?? KeyboardDefinition.Layout()
        return definition.copy(normal: rows.normal, shifted: rows.shifted, symbols1: rows.symbols1,
                               symbols2: rows.symbols2, showsFieldPeriod: true)
    }

    /// UIKit may ask for the sizes at the new width before the deferred check runs. The docked
    /// rows answered, so the check still has to bring the floating ones.
    func testAnEarlySizeRequestDoesNotKeepTheOldRows() throws {
        try useIPad()
        let typed = TypedKeys()
        let keyboard = makeKeyboard(delegate: typed, rows: floatingRows, padLayout: layout(dockedRows))
        let window = try show(keyboard, size: docked)
        defer { window.isHidden = true }
        keyboard.update()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        try assertKeysTypeTheirLetters(dockedRows, width: docked.width, on: keyboard, keys: keys, typed: typed)

        keyboard.frame.size.width = 320
        _ = keyboard.collectionView(keys, layout: keys.collectionViewLayout, sizeForItemAt: IndexPath(item: 0, section: 0))
        keyboard.layoutIfNeeded()
        _ = keyboard.collectionView(keys, layout: keys.collectionViewLayout, sizeForItemAt: IndexPath(item: 0, section: 0))
        try assertKeysTypeTheirLetters(floatingRows, width: 320, on: keyboard, keys: keys, typed: typed)
    }

    // MARK: - A flick and a reload (#1354)

    /// The finger flicked « , » down: a reload before it lifts redraws the key, and the lift
    /// still types « ? ».
    func testAFlickOutlivesAReload() throws {
        let typed = TypedKeys()
        let keyboard = try keyboardWithATwoSymbolKey(delegate: typed)
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        let touch = try flick(on: keyboard, keys: keys)
        keyboard.updateTheme(theme: Theme.current(for: .current))
        keys.layoutIfNeeded()
        keyboard.touchesEnded([touch], with: nil)
        XCTAssertEqual(typed.letters, ["?"])
    }

    /// The page changes under the flicked key: there is nothing left to type.
    func testAPageChangeCancelsAFlick() throws {
        let typed = TypedKeys()
        let keyboard = try keyboardWithATwoSymbolKey(delegate: typed)
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        let touch = try flick(on: keyboard, keys: keys)
        keyboard.page = .symbols1
        keys.layoutIfNeeded()
        keyboard.touchesEnded([touch], with: nil)
        XCTAssertEqual(typed.letters, [])
    }

    /// The finger moves a little while the grid has no width: the flick it holds stays.
    func testAMoveWithoutAWidthKeepsTheFlick() throws {
        let typed = TypedKeys()
        let keyboard = try keyboardWithATwoSymbolKey(delegate: typed)
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        let touch = try flick(on: keyboard, keys: keys)
        keyboard.frame.size.width = 0
        keyboard.layoutIfNeeded()
        XCTAssertEqual(keys.bounds.width, 0)
        touch.point.y += 1
        keyboard.touchesMoved([touch], with: nil)
        keyboard.frame.size.width = docked.width
        keyboard.layoutIfNeeded()
        nextMainQueueTurn()
        keyboard.touchesEnded([touch], with: nil)
        XCTAssertEqual(typed.letters, ["?"])
    }

    // MARK: - A hold let go away from its popup (#1354)

    /// The docked iPad's « - » holds « · »: let go away from the popup, it types « - », in an
    /// iPhone-only app as in any other.
    func testASymbolHoldLetGoAwayTypesItsKeyInAnIPhoneApp() throws {
        try useIPad()
        let typed = TypedKeys()
        let rows = ["1-", "34", "56", "78"]
        let keyboard = makeKeyboard(delegate: typed, rows: rows, padLayout: layout(rows))
        try showInAnIPhoneApp(keyboard)
        try hold(on: keyboard, lettingGoAway: false)
        XCTAssertEqual(typed.letters, ["\u{00B7}"], "the popup is up")
        typed.letters = []
        try hold(on: keyboard, lettingGoAway: true)
        XCTAssertEqual(typed.letters, ["-"])
    }

    /// An accent popup let go away from it types nothing there, nor on the iPhone.
    func testAnAccentHoldLetGoAwayTypesNothingInAnIPhoneApp() throws {
        for model in ["iPhone18,3", "iPad16,3"] {
            try useDevice(model)
            let typed = TypedKeys()
            let rows = ["ae", "qs", "wx", "cv"]
            let keyboard = makeKeyboard(delegate: typed, rows: rows, padLayout: layout(rows), longPress: ["e": ["é", "è"]])
            try showInAnIPhoneApp(keyboard)
            try hold(on: keyboard, lettingGoAway: false)
            XCTAssertEqual(typed.letters, ["e"], "\(model): the popup is up")
            typed.letters = []
            try hold(on: keyboard, lettingGoAway: true)
            XCTAssertEqual(typed.letters, [], model)
        }
    }

    /// The docked iPad's accents open in Apple's places, the middle one of the lower row selected
    /// (#1387). The held letter is the second key, « e » : ę ê **é** è ë under ē ė.
    func testAnAccentHoldOnADockedIPad() throws {
        try useIPad()
        // Moves are from the middle of the key.
        let lifts: [(name: String, move: (_ key: CGRect) -> CGVector, types: String)] = [
            ("in place", { _ in .zero }, "é"),
            ("a tremble", { _ in CGVector(dx: 6, dy: -6) }, "é"),
            ("20 pt down", { _ in CGVector(dx: 0, dy: 20) }, "é"),
            ("30 pt down", { _ in CGVector(dx: 0, dy: 30) }, "e"),
            ("beside the key", { key in CGVector(dx: key.width, dy: 0) }, "e"),
            // The key is by the left edge, so its menu opens to the right: « ê » is over the key,
            // « ę » over the one before. 30 pt above the key drawn is in their row in Apple's 11" rows
            // and in the even grid of the other simulators. 40 pt is the row above in the 11" ones (#1439).
            ("up", { key in CGVector(dx: 0, dy: -key.height / 2 - 30) }, "ê"),
            ("up and left", { key in CGVector(dx: -key.width, dy: -key.height / 2 - 30) }, "ę")
        ]
        for lift in lifts {
            XCTAssertEqual(try lettersTyped(holding: 1, page: .normal, move: lift.move), [lift.types], lift.name)
        }
        // The same slide sideways from anywhere in the key: near its top, the menu of a real iPad is
        // within an option's height of the finger. Only an iPad simulator draws that key, in a grid
        // tall enough for its rows. An iPhone one draws its own rows, the menu far above them.
        let tall = CGSize(width: docked.width, height: 420)
        for start in [0.05, 0.25, 0.75, 0.95] {
            XCTAssertEqual(
                try lettersTyped(
                    holding: 1, page: .normal, size: tall, from: { CGPoint(x: $0.midX, y: $0.minY + $0.height * start) },
                    move: { key in CGVector(dx: key.width, dy: 0) }),
                ["e"], "beside the key, from \(start) of its height")
        }
        XCTAssertEqual(try lettersTyped(holding: 1, page: .capslock) { _ in .zero }, ["É"])
        XCTAssertEqual(try lettersTyped(holding: 2, page: .normal) { _ in .zero }, ["y"], "one accent: none selected")
        XCTAssertEqual(try lettersTyped(holding: 3, page: .normal) { _ in .zero }, ["b"], "not measured")
    }

    /// How far down the letter comes back is Apple's distance for the iPad's size and way up (#1387).
    func testTheDropThatTypesTheLetterFollowsTheIPad() throws {
        try useIPad()
        for (screen, accentDown, letterDown) in [
            (CGSize(width: 744, height: 1133), 28.0, 30.0), (CGSize(width: 1133, height: 744), 28, 30),
            (CGSize(width: 820, height: 1180), 28, 30),
            (CGSize(width: 1032, height: 1376), 30, 31), (CGSize(width: 1376, height: 1032), 34, 38)
        ] {
            GiellaKeyboardView.padScreenSize = { screen }
            for (down, types) in [(accentDown, "é"), (letterDown, "e")] {
                XCTAssertEqual(
                    try lettersTyped(holding: 1, page: .normal, size: CGSize(width: screen.width, height: docked.height)) { _ in
                        CGVector(dx: 0, dy: down)
                    }, [types], "\(screen), \(down) pt")
            }
        }
    }

    /// Within the hold's slop the accent stays, wherever in the key the finger landed, unless it
    /// ends under the key. Measured on Apple's mini and 13", but for the drop that stays on the key.
    func testASmallMoveKeepsTheAccentUnlessItEndsUnderTheKey() throws {
        try useIPad()
        let holds: [(name: String, start: (_ drawn: CGRect) -> CGPoint, move: CGVector, types: String)] = [
            ("still at the bottom", { CGPoint(x: $0.midX, y: $0.maxY - 2) }, .zero, "é"),
            ("still at the side", { CGPoint(x: $0.maxX - 2, y: $0.midY) }, .zero, "é"),
            ("out of the bottom", { CGPoint(x: $0.midX, y: $0.maxY - 4) }, CGVector(dx: 0, dy: 8), "e"),
            ("out of the side", { CGPoint(x: $0.maxX - 3, y: $0.midY) }, CGVector(dx: 8, dy: 0), "é"),
            ("out of the top", { CGPoint(x: $0.midX, y: $0.minY + 3) }, CGVector(dx: 0, dy: -8), "é")
        ]
        for hold in holds {
            XCTAssertEqual(try lettersTyped(holding: 1, page: .normal, from: hold.start) { _ in hold.move }, [hold.types], hold.name)
        }
        // Only a key taller than twice the drop has room for this one: an 11" iPad's is on its side,
        // not upright, where 33 pt under the middle is already under the key (#1439).
        let onItsSide = CGSize(width: 1180, height: 368)
        XCTAssertEqual(
            try lettersTyped(holding: 1, page: .normal, size: onItsSide, from: { CGPoint(x: $0.midX, y: $0.midY + 25) }, move: { _ in
                CGVector(dx: 0, dy: 8)
            }), ["é"], "past the drop, on the key")
    }

    /// Near the edge of a key, a touch can be given to the neighbor the word makes likelier
    /// (`KeyTargetPicker`). A finger still on « e » as drawn holds « e »; between two keys, the menu
    /// is the one of the key the touch was given to, never its neighbor's over it.
    func testAHoldOffTheKeyDrawnBelongsToTheKeyTheTouchWasGiven() throws {
        try useIPad()
        let holds: [(name: String, given: IndexPath, at: (_ e: CGRect, _ y: CGRect) -> CGPoint, types: String)] = [
            ("on « e », given to « l »", [1, 2], { e, _ in CGPoint(x: e.midX, y: e.maxY - 2) }, "é"),
            ("under « e », given to « l »", [1, 2], { e, _ in CGPoint(x: e.midX, y: e.maxY + 1) }, "l"),
            ("beside « y », given to « e »", [0, 1], { _, y in CGPoint(x: y.minX - 1, y: y.midY) }, "é")
        ]
        for hold in holds {
            // Tall enough for the iPad's rows, which leave a gap between the keys.
            let press = try pressed(item: 1, height: 420)
            let e = try XCTUnwrap(press.keyboard.longpressHeldKeyFrame())
            let cell = try XCTUnwrap(press.keys.layoutAttributesForItem(at: [0, 1])?.frame)
            try XCTSkipIf(e.height >= cell.height, "this simulator leaves no gap between the keys here: run it on an iPad mini")
            press.keyboard.touchesEnded([press.finger], with: nil)
            press.typed.letters = []
            let next = try XCTUnwrap(press.keys.layoutAttributesForItem(at: [0, 2])?.frame)
            let y = e.offsetBy(dx: next.midX - cell.midX, dy: 0)
            let given = try XCTUnwrap(press.keys.layoutAttributesForItem(at: hold.given)?.frame)
            let finger = FixedTouch(at: CGPoint(x: given.midX, y: given.midY))
            land(finger, on: press.keyboard)
            finger.point = hold.at(e, y)
            press.keyboard.touchesFoundLongpress(FixedHold(at: finger.point))
            press.keyboard.touchesEnded([finger], with: nil)
            XCTAssertEqual(press.typed.letters, [hold.types], hold.name)
        }
    }

    /// The accent typed is the one drawn under the finger, up to the edges of its cell (#1387).
    func testAnAccentHoldTypesTheCellUnderTheFinger() throws {
        try useIPad()
        // « a » has 9 accents on a wide keyboard, « e » 7: rows of different lengths and margins.
        for (item, width) in [(0, 820.0), (1, 820.0), (1, 745.0), (1, 1133.0)] {
            let first = try openMenu(holding: item, width: width)
            first.keyboard.window?.isHidden = true
            let count = first.cells.count
            XCTAssertGreaterThan(count, 3)
            for index in 0..<count {
                for side in [0.25, -0.25] {
                    let menu = try openMenu(holding: item, width: width)
                    // Left on screen until the end, the 64 keyboards slow each other down: on an iPad,
                    // UIKit's focus engine goes through every visible window on the main thread (#1439).
                    defer { menu.keyboard.window?.isHidden = true }
                    let cell = menu.cells[index]
                    menu.finger.point = CGPoint(x: side > 0 ? cell.frame.minX + side : cell.frame.maxX + side, y: cell.frame.midY)
                    menu.keyboard.touchesMoved([menu.finger], with: nil)
                    menu.keyboard.touchesEnded([menu.finger], with: nil)
                    XCTAssertEqual(menu.typed.letters, [cell.letter], "key \(item), \(width) pt, cell \(index), \(side) pt inside")
                }
            }
        }
    }

    // MARK: - Two fingers and the docked iPad's accent menu (#1387)

    /// « e » is held, and « y » lands in a later event, which types « e ». The hold on « e », if
    /// UIKit still recognizes it, opens nothing: its lift would type an accent on top.
    func testAKeyLandingDuringAnAccentHoldTypesEachLetterOnce() throws {
        try useIPad()
        for heldLiftsFirst in [true, false] {
            let hold = try pressed(item: 1)
            let other = FixedTouch(at: try hold.middle(ofItem: 2))
            hold.keyboard.touchesBegan([other], with: nil)
            XCTAssertEqual(hold.typed.letters, ["e"])
            hold.keyboard.touchesFoundLongpress(FixedHold(at: hold.finger.point))
            for finger in heldLiftsFirst ? [hold.finger, other] : [other, hold.finger] {
                hold.keyboard.touchesEnded([finger], with: nil)
            }
            XCTAssertEqual(hold.typed.letters, ["e", "y"], "held key lifted first: \(heldLiftsFirst)")
            try assertATapTypes(hold)
        }
    }

    /// With the menu open, another finger landing, moving and lifting changes nothing.
    func testAnotherFingerLeavesTheAccentMenuAlone() throws {
        try useIPad()
        for item in [2, 9] {
            let menu = try openMenu(holding: 1)
            let other = FixedTouch(at: try menu.middle(ofItem: item))
            menu.keyboard.touchesBegan([other], with: nil)
            // Over the first accent, which it would pick if it were read.
            let first = try XCTUnwrap(menu.cells.first)
            other.point = CGPoint(x: first.frame.midX, y: first.frame.midY)
            menu.keyboard.touchesMoved([other], with: nil)
            menu.keyboard.touchesEnded([other], with: nil)
            XCTAssertEqual(menu.typed.letters, [], "the menu is still up")
            menu.keyboard.touchesEnded([menu.finger], with: nil)
            XCTAssertEqual(menu.typed.letters, ["é"])
            try assertATapTypes(menu)
        }
    }

    /// Both fingers move and lift in the same events: only the one that held is read.
    func testTheHoldingFingerPicksTheAccentAmongTwo() throws {
        try useIPad()
        let count = try openMenu(holding: 1).cells.count
        for index in 0..<count {
            let menu = try openMenu(holding: 1)
            let other = FixedTouch(at: try menu.middle(ofItem: 9))
            menu.keyboard.touchesBegan([other], with: nil)
            let cell = menu.cells[index]
            menu.finger.point = CGPoint(x: cell.frame.midX, y: cell.frame.midY)
            menu.keyboard.touchesMoved([menu.finger, other], with: nil)
            menu.keyboard.touchesEnded([menu.finger, other], with: nil)
            XCTAssertEqual(menu.typed.letters, [cell.letter])
        }
    }

    /// The held finger lifts in the event that lands the next one: the accent, then the key.
    func testAFingerLandingAsTheHoldLiftsTypesItsKey() throws {
        try useIPad()
        let menu = try openMenu(holding: 1)
        let other = FixedTouch(at: try menu.middle(ofItem: 2))
        menu.finger.now = .ended
        menu.keyboard.touchesBegan([other], with: nil)
        menu.keyboard.touchesEnded([menu.finger], with: nil)
        menu.keyboard.touchesEnded([other], with: nil)
        XCTAssertEqual(menu.typed.letters, ["é", "y"])
    }

    /// A cancel of the other finger leaves the menu up; one of the held finger types nothing.
    func testACancelClosesTheAccentMenuOnlyForItsFinger() throws {
        try useIPad()
        let kept = try openMenu(holding: 1)
        let other = FixedTouch(at: try kept.middle(ofItem: 2))
        kept.keyboard.touchesBegan([other], with: nil)
        kept.keyboard.touchesCancelled([other], with: nil)
        kept.keyboard.touchesEnded([kept.finger], with: nil)
        XCTAssertEqual(kept.typed.letters, ["é"])

        let closed = try openMenu(holding: 1)
        closed.keyboard.touchesCancelled([closed.finger], with: nil)
        XCTAssertEqual(closed.typed.letters, [])
        try assertATapTypes(closed)

        let gone = try openMenu(holding: 1)
        gone.keyboard.cancelKeyRepeat(reason: "test")
        XCTAssertEqual(gone.typed.letters, [])
        try assertATapTypes(gone)
    }

    /// A finger down on a key of the first row, and the accent menu when it is up.
    private struct Press {
        let keyboard: GiellaKeyboardView
        let typed: TypedKeys
        let finger: FixedTouch
        let keys: UICollectionView
        /// The accents drawn, first row first, in the coordinates of `keys`, as the fingers.
        var cells: [(letter: String, frame: CGRect)] = []

        func middle(ofItem item: Int) throws -> CGPoint {
            let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: item, section: 0))?.frame)
            return CGPoint(x: frame.midX, y: frame.midY)
        }
    }

    /// Nothing is left of the gesture: the next tap types its key, once, and a new hold opens.
    private func assertATapTypes(_ press: Press, line: UInt = #line) throws {
        press.typed.letters = []
        let tap = FixedTouch(at: try press.middle(ofItem: 4))
        land(tap, on: press.keyboard)
        press.keyboard.touchesEnded([tap], with: nil)
        XCTAssertEqual(press.typed.letters, ["c"], line: line)
        let hold = FixedTouch(at: try press.middle(ofItem: 1))
        land(hold, on: press.keyboard)
        press.keyboard.touchesFoundLongpress(FixedHold(at: hold.point))
        press.keyboard.touchesEnded([hold], with: nil)
        XCTAssertEqual(press.typed.letters, ["c", "é"], line: line)
    }

    private func pressed(item: Int, width: CGFloat? = nil, height: CGFloat? = nil) throws -> Press {
        let typed = TypedKeys()
        let size = CGSize(width: width ?? docked.width, height: height ?? docked.height)
        let (keyboard, window) = try accentKeyboard(typed: typed, page: .normal, idiom: .pad, size: size)
        addTeardownBlock { @MainActor in window.isHidden = true }
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: item, section: 0))?.frame)
        let finger = FixedTouch(at: CGPoint(x: frame.midX, y: frame.midY))
        land(finger, on: keyboard)
        return Press(keyboard: keyboard, typed: typed, finger: finger, keys: keys)
    }

    private func openMenu(holding item: Int, width: CGFloat? = nil) throws -> Press {
        var press = try pressed(item: item, width: width)
        press.keyboard.touchesFoundLongpress(FixedHold(at: press.finger.point))
        let root = try XCTUnwrap(press.keyboard.superview)
        root.layoutIfNeeded()
        let menu = try XCTUnwrap(Self.menu(in: root), "the menu is up")
        menu.layoutIfNeeded()
        for section in 0..<menu.numberOfSections {
            for item in 0..<menu.numberOfItems(inSection: section) {
                let cell = try XCTUnwrap(
                    menu.cellForItem(at: IndexPath(item: item, section: section)) as? LongPressOverlayController.LongpressKeyCell)
                press.cells.append((try XCTUnwrap(cell.label.text), cell.convert(cell.bounds, to: press.keys)))
            }
        }
        return press
    }

    private static func menu(in view: UIView) -> UICollectionView? {
        if let menu = view as? LongPressOverlayController.LongpressCollectionView { return menu }
        return view.subviews.lazy.compactMap { menu(in: $0) }.first
    }

    /// The same hold on the iPhone, and on an iPad's floating keyboard, whose menu is the iPhone's.
    func testAnAccentHoldElsewhereTypesTheLetter() throws {
        for (model, idiom, size) in [("iPhone18,3", UIUserInterfaceIdiom.phone, docked), ("iPad16,3", .phone, CGSize(width: 320, height: 216))] {
            try useDevice(model)
            XCTAssertEqual(try lettersTyped(holding: 1, page: .normal, idiom: idiom, size: size) { _ in .zero }, ["e"], model)
        }
    }

    /// Holds a key of the first row, moves the finger from its middle, or from another point of
    /// the key drawn, and lifts.
    private func lettersTyped(
        holding item: Int, page: KeyboardPage, idiom: UIUserInterfaceIdiom = .pad, size: CGSize? = nil,
        from start: ((_ drawn: CGRect) -> CGPoint)? = nil, move: (_ drawn: CGRect) -> CGVector
    ) throws -> [String] {
        let typed = TypedKeys()
        let (keyboard, window) = try accentKeyboard(typed: typed, page: page, idiom: idiom, size: size ?? docked)
        defer { window.isHidden = true }
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: item, section: 0))?.frame)
        let touch = FixedTouch(at: CGPoint(x: frame.midX, y: frame.midY))
        land(touch, on: keyboard)
        // The first row's cell reaches above the key drawn, so its middle is higher.
        let drawn = try XCTUnwrap(keyboard.longpressHeldKeyFrame())
        touch.point = start?(drawn) ?? CGPoint(x: drawn.midX, y: drawn.midY)
        keyboard.touchesFoundLongpress(FixedHold(at: touch.point))
        keyboard.layoutIfNeeded()
        let by = move(drawn)
        touch.point.x += by.dx
        touch.point.y += by.dy
        keyboard.touchesMoved([touch], with: nil)
        keyboard.touchesEnded([touch], with: nil)
        return typed.letters
    }

    /// The first finger down, as UIKit reports it: to the hold's delegate, then to the view.
    private func land(_ touch: FixedTouch, on keyboard: GiellaKeyboardView) {
        _ = keyboard.gestureRecognizer(keyboard.longpressGestureRecognizer, shouldReceive: touch)
        keyboard.touchesBegan([touch], with: nil)
    }

    private func accentKeyboard(
        typed: TypedKeys, page: KeyboardPage, idiom: UIUserInterfaceIdiom, size: CGSize
    ) throws -> (GiellaKeyboardView, UIWindow) {
        let rows = ["aeybcdfghi", "qslkjhgfdm", "wxvnnuotrz", "pp"]
        let capitals = layout(rows.map { $0.uppercased() })
        let lower = layout(rows)
        let pages = KeyboardDefinition.Layout(
            normal: lower.normal, shifted: capitals.normal, symbols1: lower.symbols1, symbols2: lower.symbols2)
        let keyboard = makeKeyboard(
            delegate: typed, rows: rows, padLayout: pages, longPress: ["e": ["é", "è"], "y": ["ÿ"], "b": ["ḃ"]])
        keyboard.traitOverrides.userInterfaceIdiom = idiom
        let window = try show(keyboard, size: size)
        // The menu stays inside the view around the keyboard, and the iPhone's screen is too narrow.
        let screen = UIView(frame: CGRect(origin: .zero, size: CGSize(width: max(size.width, docked.width), height: 800)))
        keyboard.superview?.addSubview(screen)
        screen.addSubview(keyboard)
        keyboard.page = page
        keyboard.update()
        nextMainQueueTurn()
        keyboard.layoutIfNeeded()
        return (keyboard, window)
    }

    private func showInAnIPhoneApp(_ keyboard: GiellaKeyboardView) throws {
        keyboard.traitOverrides.userInterfaceIdiom = .phone
        let window = try show(keyboard, size: docked)
        addTeardownBlock { @MainActor in window.isHidden = true }
        keyboard.update()
        nextMainQueueTurn()
        keyboard.layoutIfNeeded()
        XCTAssertFalse(keyboard.shouldUseiPadLayout)
    }

    /// Holds the second key of the first row, then lifts on it or on the bottom row.
    private func hold(on keyboard: GiellaKeyboardView, lettingGoAway: Bool) throws {
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: 1, section: 0))?.frame)
        let touch = FixedTouch(at: CGPoint(x: frame.midX, y: frame.midY))
        land(touch, on: keyboard)
        keyboard.touchesFoundLongpress(FixedHold(at: touch.point))
        if lettingGoAway { touch.point.y = keys.bounds.height - 5 }
        keyboard.touchesMoved([touch], with: nil)
        keyboard.touchesEnded([touch], with: nil)
    }

    private func keyboardWithATwoSymbolKey(delegate: TypedKeys) throws -> GiellaKeyboardView {
        try useIPad()
        let letters = [[KeyDefinition(type: .input(key: "a", alternate: nil)), KeyDefinition(type: .input(key: ",", alternate: "?"))]]
        let keyboard = makeKeyboard(delegate: delegate, padLayout: KeyboardDefinition.Layout(
            normal: letters, shifted: letters, symbols1: page(["12"]), symbols2: page(["34"])))
        let window = try show(keyboard, size: docked)
        addTeardownBlock { @MainActor in window.isHidden = true }
        keyboard.update()
        nextMainQueueTurn()
        keyboard.layoutIfNeeded()
        return keyboard
    }

    /// Lands on « , » and goes 40 pt down, without lifting.
    private func flick(on keyboard: GiellaKeyboardView, keys: UICollectionView) throws -> FixedTouch {
        let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: 1, section: 0))?.frame)
        XCTAssertGreaterThan(frame.width, 0)
        let touch = FixedTouch(at: CGPoint(x: frame.midX, y: frame.midY))
        keyboard.touchesBegan([touch], with: nil)
        touch.point.y += 40
        keyboard.touchesMoved([touch], with: nil)
        return touch
    }

    // MARK: - Shift tapped twice (#1355)

    /// Two quick taps on shift lock the capitals. With a key typed between them they do not.
    func testAKeyBetweenTwoTapsOnShiftIsNotADoubleTap() throws {
        for key in ["a", ",", "⏎"] {
            let typed = TypedKeys()
            let keyboard = makeKeyboard(delegate: typed, rows: ["⇧a", ",⏎"])
            let window = try show(keyboard)
            defer { window.isHidden = true }
            keyboard.update()
            nextMainQueueTurn()
            let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
            keys.layoutIfNeeded()
            try tap("⇧", on: keyboard, keys: keys)
            try tap(key, on: keyboard, keys: keys)
            try tap("⇧", on: keyboard, keys: keys)
            XCTAssertEqual(typed.letters, ["⇧", key, "⇧"], "shift, \(key), shift")
            try tap("⇧", on: keyboard, keys: keys)
            XCTAssertEqual(typed.letters, ["⇧", key, "⇧", "⇧⇧"], "a real double tap")
        }
    }

    private func tap(_ key: String, on keyboard: GiellaKeyboardView, keys: UICollectionView) throws {
        let (section, item) = try XCTUnwrap(["⇧": (0, 0), "a": (0, 1), ",": (1, 0), "⏎": (1, 1)][key])
        let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: item, section: section))?.frame)
        let touch = FixedTouch(at: CGPoint(x: frame.midX, y: frame.midY))
        keyboard.touchesBegan([touch], with: nil)
        keyboard.touchesEnded([touch], with: nil)
    }

    /// The rows follow the device, and CI runs these tests on an iPhone.
    private func useIPad() throws { try useDevice("iPad16,3") }

    private func useDevice(_ model: String) throws {
        let real = GiellaKeyboardView.deviceCapabilities
        GiellaKeyboardView.deviceCapabilities = DeviceCapabilities(
            physicalMemoryGB: 8, availableMemoryMB: 0, deviceModelIdentifier: model, thermalState: .nominal)
        // The 11" that `useIPad` names, whatever simulator runs this.
        let realScreen = GiellaKeyboardView.padScreenSize
        GiellaKeyboardView.padScreenSize = { CGSize(width: 820, height: 1180) }
        addTeardownBlock { @MainActor in
            GiellaKeyboardView.deviceCapabilities = real
            GiellaKeyboardView.padScreenSize = realScreen
        }
    }

    /// Every row spans the grid with no gap, and the middle of each key types its letter.
    private func assertKeysTypeTheirLetters(
        _ rows: [String], width: CGFloat, on keyboard: GiellaKeyboardView, keys: UICollectionView,
        typed: TypedKeys, line: UInt = #line
    ) throws {
        nextMainQueueTurn()
        keys.layoutIfNeeded()
        XCTAssertEqual(keys.numberOfSections, rows.count, "rows on screen", line: line)
        for (section, row) in rows.enumerated() where section < keys.numberOfSections {
            XCTAssertEqual(keys.numberOfItems(inSection: section), row.count, "row \(section): keys", line: line)
            guard keys.numberOfItems(inSection: section) == row.count else { continue }
            var edge: CGFloat = 0
            for (item, letter) in row.enumerated() {
                let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: item, section: section))?.frame)
                // Sizes are rounded to the pixel, and the row's rest can all go between two keys.
                XCTAssertEqual(frame.minX, edge, accuracy: 2, "row \(section), key \(item): left edge", line: line)
                edge = frame.maxX
                let touch = FixedTouch(at: CGPoint(x: frame.midX, y: frame.midY))
                typed.letters = []
                keyboard.touchesBegan([touch], with: nil)
                keyboard.touchesEnded([touch], with: nil)
                XCTAssertEqual(typed.letters, [String(letter)], "row \(section), key \(item)", line: line)
            }
            XCTAssertEqual(edge, width, accuracy: 2, "row \(section): right edge", line: line)
        }
    }

    // MARK: - Checks

    private func assertKeysSpanTheGrid(_ keys: UICollectionView, line: UInt = #line) {
        for section in rows.indices {
            let frames = (0..<rows[section].count).compactMap { item in
                keys.cellForItem(at: IndexPath(item: item, section: section))?.frame
            }
            XCTAssertEqual(frames.count, rows[section].count, "row \(section): keys on screen", line: line)
            XCTAssertEqual(frames.first?.minX ?? -1, 0, accuracy: 1, "row \(section): left edge", line: line)
            XCTAssertEqual(frames.last?.maxX ?? -1, grid.width, accuracy: 2, "row \(section): right edge", line: line)
        }
    }

    /// Taps the middle of each key's place in a grid of ten equal columns and four equal rows.
    private func assertTapsTypeTheKeysDrawn(on keyboard: GiellaKeyboardView, typed: TypedKeys, line: UInt = #line) {
        for (section, row) in rows.enumerated() {
            for (item, letter) in row.enumerated() {
                let touch = FixedTouch(at: CGPoint(
                    x: (CGFloat(item) + 0.5) * grid.width / 10,
                    y: (CGFloat(section) + 0.5) * grid.height / 4
                ))
                typed.letters = []
                keyboard.touchesBegan([touch], with: nil)
                keyboard.touchesEnded([touch], with: nil)
                XCTAssertEqual(typed.letters, [String(letter)], "row \(section), key \(item)", line: line)
            }
        }
    }

    // MARK: - Helpers

    private func width(of indexPath: IndexPath, in keys: UICollectionView) -> CGFloat? {
        keys.layoutAttributesForItem(at: indexPath)?.frame.width
    }

    private func page(_ rows: [String]) -> [[KeyDefinition]] {
        rows.map { row in
            row.map { key in
                switch key {
                case "⇥": return KeyDefinition(type: .tab)
                case "⇪": return KeyDefinition(type: .caps)
                case "⇧": return KeyDefinition(type: .shift)
                case "⏎": return KeyDefinition(type: .returnkey(name: ""))
                case "⌫": return KeyDefinition(type: .backspace)
                default: return KeyDefinition(type: .input(key: String(key), alternate: nil))
                }
            }
        }
    }

    private func layout(_ rows: [String]) -> KeyboardDefinition.Layout {
        let page = page(rows)
        return KeyboardDefinition.Layout(normal: page, shifted: page, symbols1: page, symbols2: page)
    }

    private func makeKeyboard(
        delegate: TypedKeys, rows: [String]? = nil, padLayout: KeyboardDefinition.Layout? = nil,
        padFieldLayout: KeyboardDefinition.Layout? = nil, longPress: [String: [String]] = [:]
    ) -> GiellaKeyboardView {
        let definition = KeyboardDefinition(
            name: "Test", locale: "fr", spaceName: "", returnName: "", longPress: longPress,
            layout: layout(rows ?? self.rows), padLayout: padLayout, padFieldLayout: padFieldLayout
        )
        let keyboard = GiellaKeyboardView(definition: definition, theme: Theme.current(for: .current))
        keyboard.delegate = delegate
        return keyboard
    }

    private func show(_ keyboard: GiellaKeyboardView, size: CGSize? = nil) throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIViewController()
        window.rootViewController = host
        window.isHidden = false
        keyboard.frame = CGRect(origin: CGPoint(x: 0, y: 200), size: size ?? grid)
        host.view.addSubview(keyboard)
        keyboard.layoutIfNeeded()
        return window
    }

    /// Returns once the blocks already on the main queue have run.
    private func nextMainQueueTurn() {
        let turn = expectation(description: "next main queue turn")
        DispatchQueue.main.async { turn.fulfill() }
        wait(for: [turn], timeout: 5)
    }
}

// MARK: - A key held while the keyboard docks or floats (#1394)

extension KeyGridWidthTests {
    /// The rows of the 11" iPad and those of its floating keyboard, where the same place in the
    /// rows is not the same key: « t » is the sixth key of row 1 docked, the fifth floating.
    private static let dockedKeys = ["⇥azertyuiop⌫", "⇪qsdfghjklm⏎", "⇧wxcvbn;:⇧", "123"]
    private static let floatingKeys = ["azertyuiop", "qsdfghjklm", "⇧wxcvbn⌫", "123"]

    private enum Pose: CaseIterable {
        case docked, floating

        var width: CGFloat { self == .docked ? 820 : 320 }
        var keys: [String] { self == .docked ? dockedKeys : floatingKeys }
        var other: Pose { self == .docked ? .floating : .docked }
    }

    /// Case 1 of the issue. The finger does not move, and lifts after the swap: a key typed then
    /// goes to autocorrect with a point read on the rows that are gone.
    func testALiftAfterTheSwapSendsNoPointOfTheOldRows() throws {
        for pose in Pose.allCases {
            let press = try holding("t", in: pose)
            try swapRows(of: press, to: pose.other)
            press.keyboard.touchesEnded([press.finger], with: nil)
            assertEachTapIsOnItsKey(press.typed, "\(pose) to \(pose.other)")
            XCTAssertEqual(press.typed.letters, [], "\(pose) to \(pose.other)")
            try assertEveryKeyTypes(press, in: pose.other)
        }
    }

    /// Case 2 of the issue. After the swap the finger moves on the key now at the old place in the
    /// rows, and lifts there: that key is another one, and the old one must not be typed.
    func testAMoveAfterTheSwapDoesNotKeepTheOldKey() throws {
        for pose in Pose.allCases {
            let press = try holding("t", in: pose)
            let place = try path(of: "t", in: pose)
            try swapRows(of: press, to: pose.other)
            let now = Array(pose.other.keys[place.section])[place.item]
            XCTAssertNotEqual(now, "t", "the same key is there, so this test proves nothing")
            press.finger.point = try middle(of: place, in: press.keys)
            press.keyboard.touchesMoved([press.finger], with: nil)
            press.finger.point.x += 1
            press.keyboard.touchesMoved([press.finger], with: nil)
            press.keyboard.touchesEnded([press.finger], with: nil)
            XCTAssertFalse(press.typed.letters.contains("t"), "\(pose) to \(pose.other): typed « t » from « \(now) »")
            XCTAssertEqual(press.typed.letters, [], "\(pose) to \(pose.other)")
            try assertEveryKeyTypes(press, in: pose.other)
        }
    }

    /// The held key's place in the rows is gone: « p » is the eleventh key docked, and the
    /// floating row has ten.
    func testAPlaceThatIsGoneTypesNothing() throws {
        for moves in [false, true] {
            let press = try holding("p", in: .docked)
            try swapRows(of: press, to: .floating)
            if moves {
                press.finger.point = CGPoint(x: 300, y: press.finger.point.y)
                press.keyboard.touchesMoved([press.finger], with: nil)
            }
            press.keyboard.touchesEnded([press.finger], with: nil)
            XCTAssertEqual(press.typed.letters, [], "moves: \(moves)")
            try assertEveryKeyTypes(press, in: .floating)
        }
    }

    /// No key of the new rows is drawn pressed.
    func testNoKeyStaysPressedAfterTheSwap() throws {
        for pose in Pose.allCases {
            let press = try holding("t", in: pose)
            try swapRows(of: press, to: pose.other)
            let pressed = press.keys.visibleCells.compactMap { ($0 as? GiellaKeyboardView.KeyCell)?.keyView }.filter(\.active)
            XCTAssertEqual(pressed.count, 0, "\(pose) to \(pose.other)")
        }
    }

    /// « , ? » held, flicked down or not, while the rows change, even for rows with the same key
    /// at the same place: neither symbol is typed. Without a change, each is.
    func testAHeldTwoSymbolKeyTypesNothingAfterTheSwap() throws {
        let comma = KeyDefinition(type: .input(key: ",", alternate: "?"))
        func rows(_ letters: String) -> KeyboardDefinition.Layout {
            let rows = [page([letters])[0] + [comma]]
            return KeyboardDefinition.Layout(normal: rows, shifted: rows, symbols1: rows, symbols2: rows)
        }
        for pose in Pose.allCases {
            for floating in ["az", "azer"] {
                for (down, symbol) in [(40.0, "?"), (4, ",")] {
                    for swaps in [false, true] {
                        let press = try keyboard(in: pose, floating: rows(floating), docked: rows("az"))
                        let item = pose == .docked ? 2 : floating.count
                        press.finger.point = try middle(of: IndexPath(item: item, section: 0), in: press.keys)
                        press.finger.point.y = 60
                        land(press.finger, on: press.keyboard)
                        press.finger.point.y += down
                        press.keyboard.touchesMoved([press.finger], with: nil)
                        if swaps { try setWidth(pose.other.width, of: press) }
                        press.keyboard.touchesEnded([press.finger], with: nil)
                        XCTAssertEqual(press.typed.letters, swaps ? [] : [symbol],
                                       "from \(pose), floating « \(floating) », \(down) pt down, swaps: \(swaps)")
                    }
                }
            }
        }
    }

    /// Backspace held while the rows change: the finger's new place is not a slide, which would
    /// delete words, nothing is deleted once it has lifted, and the next hold repeats again.
    func testAHeldBackspaceStopsWithItsFinger() throws {
        for pose in Pose.allCases {
            let press = try holding("⌫", in: pose)
            XCTAssertEqual(press.typed.letters, ["⌫"])
            wait(0.75)
            XCTAssertGreaterThan(press.typed.repeats, 0, "the hold repeats")
            let before = press.typed.repeats
            try swapRows(of: press, to: pose.other)
            // The finger is still down, for more than two ticks of the repeat.
            wait(0.25)
            XCTAssertEqual(press.typed.repeats, before, "\(pose) to \(pose.other): repeats under the finger")
            press.finger.point = CGPoint(x: 100, y: press.finger.point.y)
            press.keyboard.touchesMoved([press.finger], with: nil)
            XCTAssertEqual(press.typed.deleteSlides, 0, "\(pose) to \(pose.other): read as a slide")
            press.keyboard.touchesEnded([press.finger], with: nil)
            let lifted = press.typed.repeats
            wait(0.75)
            XCTAssertEqual(press.typed.repeats, lifted, "\(pose) to \(pose.other): repeats after the lift")
            XCTAssertNil(press.keyboard.keyRepeatTimer)
            XCTAssertEqual(press.typed.letters, ["⌫"])

            let next = FixedTouch(at: try middle(of: path(of: "⌫", in: pose.other), in: press.keys))
            land(next, on: press.keyboard)
            wait(0.75)
            press.keyboard.touchesEnded([next], with: nil)
            XCTAssertGreaterThan(press.typed.repeats, lifted, "\(pose) to \(pose.other): the next hold repeats")
        }
    }

    /// An accent menu open while the rows change closes, and its finger types nothing.
    func testAnAccentMenuOpenDuringTheSwapTypesNothing() throws {
        for pose in Pose.allCases {
            let press = try holding("e", in: pose)
            press.keyboard.touchesFoundLongpress(FixedHold(at: press.finger.point))
            try swapRows(of: press, to: pose.other)
            press.keyboard.touchesMoved([press.finger], with: nil)
            press.keyboard.touchesEnded([press.finger], with: nil)
            XCTAssertEqual(press.typed.letters, [], "\(pose) to \(pose.other)")
            wait(0.1)
            XCTAssertTrue(press.keyboard.overlays.isEmpty, "\(pose) to \(pose.other): the menu is still up")
            try assertEveryKeyTypes(press, in: pose.other)
        }
    }

    /// The rows change before the hold is long enough, and UIKit still reports it: no menu opens on
    /// the key now under the finger. A menu, even one that is not drawn, takes the next finger's key.
    func testAHoldStillBeingTimedOpensNoMenuAfterTheSwap() throws {
        for pose in Pose.allCases {
            for swaps in [false, true] {
                let press = try holding("e", in: pose)
                press.keyboard.longpressGestureRecognizer.touchesBegan([press.finger], with: UIEvent())
                if swaps {
                    try swapRows(of: press, to: pose.other)
                    press.finger.point = try middle(of: path(of: "e", in: pose.other), in: press.keys)
                }
                wait(0.75)
                XCTAssertEqual(press.keyboard.longpressGestureRecognizer.state, .began, "UIKit saw no hold, so this test proves nothing")
                // The same hold, where the finger is: UIKit does not read a test's finger.
                press.keyboard.touchesFoundLongpress(FixedHold(at: press.finger.point))
                let next = FixedTouch(at: try middle(of: path(of: "a", in: swaps ? pose.other : pose), in: press.keys))
                press.keyboard.touchesBegan([next], with: nil)
                press.keyboard.touchesEnded([next], with: nil)
                press.keyboard.touchesEnded([press.finger], with: nil)
                if swaps {
                    XCTAssertEqual(press.typed.letters, ["a"], "from \(pose)")
                } else {
                    XCTAssertFalse(press.typed.letters.contains("a"), "from \(pose): no menu without a swap either")
                }
            }
        }
    }

    /// Two fingers landed in turn, which typed the first one's key: after the swap, neither types
    /// anything more.
    func testTwoFingersHeldThroughTheSwapTypeNothingMore() throws {
        let press = try holding("t", in: .docked)
        let other = FixedTouch(at: try middle(of: path(of: "p", in: .docked), in: press.keys))
        press.keyboard.touchesBegan([other], with: nil)
        XCTAssertEqual(press.typed.letters, ["t"])
        try swapRows(of: press, to: .floating)
        for finger in [press.finger, other] {
            finger.point.x = 100
            press.keyboard.touchesMoved([finger], with: nil)
            press.keyboard.touchesEnded([finger], with: nil)
        }
        XCTAssertEqual(press.typed.letters, ["t"])
        try assertEveryKeyTypes(press, in: .floating)
    }

    /// How UIKit ends the finger that was down when the rows changed, with a new one on « a » and,
    /// in the last three, in the same event as the new one's.
    private enum OldFingerEnd: CaseIterable {
        case moves, lifts, isCancelled, movesWithTheNewOne, liftsWithTheNewOne, isCancelledWithTheNewOne
    }

    /// The finger down when the rows changed is out until it ends: whatever it does, the finger
    /// that landed since keeps its key.
    func testAFingerFromBeforeTheSwapLeavesTheNextPressAlone() throws {
        for pose in Pose.allCases {
            for end in OldFingerEnd.allCases {
                let press = try holding("t", in: pose)
                try swapRows(of: press, to: pose.other)
                let (old, keyboard) = (press.finger, press.keyboard)
                let next = FixedTouch(at: try middle(of: path(of: "a", in: pose.other), in: press.keys))
                keyboard.touchesBegan([next], with: nil)
                old.point = try middle(of: path(of: "p", in: pose.other), in: press.keys)
                switch end {
                case .moves: keyboard.touchesMoved([old], with: nil)
                case .lifts: keyboard.touchesEnded([old], with: nil)
                case .isCancelled: keyboard.touchesCancelled([old], with: nil)
                case .movesWithTheNewOne: keyboard.touchesMoved([old, next], with: nil)
                case .liftsWithTheNewOne: keyboard.touchesEnded([old, next], with: nil)
                case .isCancelledWithTheNewOne: keyboard.touchesCancelled([old, next], with: nil)
                }
                if ![.liftsWithTheNewOne, .isCancelledWithTheNewOne].contains(end) {
                    keyboard.touchesEnded([next], with: nil)
                }
                XCTAssertEqual(press.typed.letters, end == .isCancelledWithTheNewOne ? [] : ["a"], "\(pose) to \(pose.other), \(end)")
                try assertEveryKeyTypes(press, in: pose.other)
            }
        }
    }

    /// UIKit can give a new finger the object of one that has ended: it types as any other.
    func testATouchObjectUsedAgainAfterTheSwapTypes() throws {
        for pose in Pose.allCases {
            for lifts in [true, false] {
                let press = try holding("t", in: pose)
                try swapRows(of: press, to: pose.other)
                if lifts { press.keyboard.touchesEnded([press.finger], with: nil) }
                press.finger.point = try middle(of: path(of: "a", in: pose.other), in: press.keys)
                land(press.finger, on: press.keyboard)
                press.keyboard.touchesEnded([press.finger], with: nil)
                XCTAssertEqual(press.typed.letters, ["a"], "\(pose) to \(pose.other), its end was reported: \(lifts)")
            }
        }
    }

    /// Two fingers land in one event after the swap, which types the first one's key: a cancel of
    /// the old finger drops neither key, nor the rule that a key typed on landing opens no menu.
    func testAFingerFromBeforeTheSwapLeavesTwoNewOnesAlone() throws {
        for pose in Pose.allCases {
            let press = try holding("t", in: pose)
            try swapRows(of: press, to: pose.other)
            let fingers = try ["e", "y"].map { FixedTouch(at: try middle(of: path(of: $0, in: pose.other), in: press.keys)) }
            _ = press.keyboard.gestureRecognizer(press.keyboard.longpressGestureRecognizer, shouldReceive: fingers[0])
            press.keyboard.touchesBegan(Set(fingers), with: nil)
            // Which of the two is typed first is up to the order of the set.
            let first = try XCTUnwrap(press.typed.letters.first)
            press.keyboard.touchesCancelled([press.finger], with: nil)
            let typedFinger = fingers[first == "e" ? 0 : 1]
            press.keyboard.touchesFoundLongpress(FixedHold(at: typedFinger.point))
            press.keyboard.touchesEnded([typedFinger], with: nil)
            press.keyboard.touchesEnded(Set(fingers).subtracting([typedFinger]), with: nil)
            XCTAssertEqual(press.typed.letters.sorted(), ["e", "y"], "\(pose) to \(pose.other)")
        }
    }

    /// A new finger's accent menu stays its own while the old finger moves and ends, and picks.
    func testAFingerFromBeforeTheSwapLeavesTheNextMenuAlone() throws {
        for pose in Pose.allCases {
            for cancels in [false, true] {
                let press = try holding("t", in: pose)
                try swapRows(of: press, to: pose.other)
                let next = FixedTouch(at: try middle(of: path(of: "e", in: pose.other), in: press.keys))
                land(next, on: press.keyboard)
                press.keyboard.touchesFoundLongpress(FixedHold(at: next.point))
                press.finger.point = try middle(of: path(of: "p", in: pose.other), in: press.keys)
                press.keyboard.touchesMoved([press.finger], with: nil)
                if cancels {
                    press.keyboard.touchesCancelled([press.finger], with: nil)
                } else {
                    press.keyboard.touchesEnded([press.finger], with: nil)
                }
                XCTAssertEqual(press.typed.letters, [], "\(pose) to \(pose.other), cancels: \(cancels): the menu is still up")
                // The same hold without a finger from before the swap says what it types.
                let alone = try holding("e", in: pose.other)
                alone.keyboard.touchesFoundLongpress(FixedHold(at: alone.finger.point))
                alone.keyboard.touchesEnded([alone.finger], with: nil)
                XCTAssertEqual(alone.typed.letters.count, 1)
                press.keyboard.touchesEnded([next], with: nil)
                XCTAssertEqual(press.typed.letters, alone.typed.letters, "\(pose) to \(pose.other), cancels: \(cancels)")
            }
        }
    }

    /// A new finger swipes a word while the old one is cancelled: the swipe goes on, and its lift
    /// delivers the word, once.
    func testAFingerFromBeforeTheSwapLeavesTheNextSwipeAlone() throws {
        let extensions = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let keyboardBundle = try XCTUnwrap(Bundle(url: extensions.appendingPathComponent("DictusKeyboard.appex")))
        let file = try XCTUnwrap(keyboardBundle.path(forResource: "fr", ofType: "hextm"))
        let model = try XCTUnwrap(SpatialDecoderModel(path: file))
        for pose in Pose.allCases {
            let press = try holding("t", in: pose)
            let swipe = SwipeTypingController(model: model, showsTrail: false)
            swipe.allowsSwipes = { true }
            let spy = SwipeSpy()
            swipe.output = spy
            press.keyboard.swipeTyping = swipe
            try swapRows(of: press, to: pose.other)
            // Straight from letter to letter, a sample every 10 ms.
            let stops = try "salut".map { try middle(of: path(of: $0, in: pose.other), in: press.keys) }
            let next = FixedTouch(at: stops[0])
            press.keyboard.touchesBegan([next], with: nil)
            for (from, to) in zip(stops, stops.dropFirst()) {
                for step in 1...10 {
                    let part = CGFloat(step) / 10
                    next.point = CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part)
                    next.time += 0.01
                    press.keyboard.touchesMoved([next], with: nil)
                }
                guard to == stops[2] else { continue }
                XCTAssertTrue(swipe.isSwiping, "no swipe, so this test proves nothing")
                press.finger.point = next.point
                press.keyboard.touchesMoved([press.finger], with: nil)
                press.keyboard.touchesCancelled([press.finger], with: nil)
                XCTAssertTrue(swipe.isSwiping, "\(pose) to \(pose.other)")
            }
            XCTAssertEqual(spy.ends, [], "\(pose) to \(pose.other): before the lift")
            press.keyboard.touchesEnded([next], with: nil)
            XCTAssertFalse(swipe.isSwiping)
            XCTAssertEqual(spy.ends.map(\.first), ["salut"], "\(pose) to \(pose.other)")
            XCTAssertEqual(spy.cancels, 0, "\(pose) to \(pose.other)")
            XCTAssertEqual(press.typed.letters, [], "\(pose) to \(pose.other)")
        }
    }

    /// A swipe under way when the rows change is cancelled: it delivers no word, not when the next finger
    /// lands, nor when its own lifts. Without a change, its lift delivers one.
    func testASwipeUnderWayDuringTheSwapDeliversNothing() throws {
        let extensions = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let keyboardBundle = try XCTUnwrap(Bundle(url: extensions.appendingPathComponent("DictusKeyboard.appex")))
        let file = try XCTUnwrap(keyboardBundle.path(forResource: "fr", ofType: "hextm"))
        let model = try XCTUnwrap(SpatialDecoderModel(path: file))
        for pose in Pose.allCases {
            for swaps in [false, true] {
                let press = try keyboard(in: pose, floating: layout(Self.floatingKeys), docked: layout(Self.dockedKeys))
                let swipe = SwipeTypingController(model: model, showsTrail: false)
                swipe.allowsSwipes = { true }
                let spy = SwipeSpy()
                swipe.output = spy
                press.keyboard.swipeTyping = swipe
                let stops = try "salut".map { try middle(of: path(of: $0, in: pose), in: press.keys) }
                press.finger.point = stops[0]
                land(press.finger, on: press.keyboard)
                for (from, to) in zip(stops, stops.dropFirst()) {
                    for step in 1...10 {
                        let part = CGFloat(step) / 10
                        press.finger.point = CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part)
                        press.finger.time += 0.01
                        press.keyboard.touchesMoved([press.finger], with: nil)
                    }
                }
                XCTAssertTrue(swipe.isSwiping, "no swipe, so this test proves nothing")
                guard swaps else {
                    press.keyboard.touchesEnded([press.finger], with: nil)
                    XCTAssertEqual(spy.ends.map(\.first), ["salut"], "\(pose): no word without a swap either")
                    continue
                }
                try swapRows(of: press, to: pose.other)
                let next = FixedTouch(at: try middle(of: path(of: "a", in: pose.other), in: press.keys))
                press.keyboard.touchesBegan([next], with: nil)
                press.keyboard.touchesEnded([next], with: nil)
                for moment in ["the new finger lifted", "the old one lifted too"] {
                    if moment == "the old one lifted too" { press.keyboard.touchesEnded([press.finger], with: nil) }
                    XCTAssertEqual(spy.cancels, 1, "\(pose) to \(pose.other), \(moment): cancels")
                    XCTAssertEqual(spy.ends, [], "\(pose) to \(pose.other), \(moment): readings")
                    XCTAssertEqual(press.typed.letters, ["a"], "\(pose) to \(pose.other), \(moment)")
                }
            }
        }
    }

    /// A width set through the frame leaves the old rows until the next main queue turn. A finger that
    /// lands before then types the key the new rows draw under it, once, though the letter held on the
    /// shifted page would turn that page back as it lands.
    func testAFingerLandingBeforeTheNewRowsTypesItsKey() throws {
        func shiftedRows(_ rows: [String]) -> KeyboardDefinition.Layout {
            let (normal, shifted) = (page(rows), page(rows.map { $0.uppercased() }))
            return KeyboardDefinition.Layout(normal: normal, shifted: shifted, symbols1: normal, symbols2: normal)
        }
        for pose in Pose.allCases {
            for holdsALetter in [true, false] {
                for laidOut in [true, false] {
                    let message = "\(pose) to \(pose.other), a letter held: \(holdsALetter), laid out: \(laidOut)"
                    let place = try path(of: "p", in: pose.other)
                    let there = try holding("p", in: pose.other).finger.point
                    let press = try keyboard(in: pose, floating: shiftedRows(Self.floatingKeys), docked: shiftedRows(Self.dockedKeys))
                    let keyboard = press.keyboard
                    keyboard.page = .shifted
                    nextMainQueueTurn()
                    keyboard.layoutIfNeeded()
                    press.typed.onLetter = { [weak keyboard] in keyboard?.page = .normal }
                    if holdsALetter {
                        press.finger.point = try middle(of: path(of: "t", in: pose), in: press.keys)
                        land(press.finger, on: keyboard)
                    }
                    keyboard.frame.size.width = pose.other.width
                    if laidOut { keyboard.layoutIfNeeded() }
                    XCTAssertEqual(press.keys.numberOfItems(inSection: 0), pose.keys[0].count,
                                   "\(message): the new rows are there, so this test proves nothing")
                    let next = FixedTouch(at: there)
                    // UIKit offers the hold only the first finger down.
                    if holdsALetter { keyboard.touchesBegan([next], with: nil) } else { land(next, on: keyboard) }
                    XCTAssertEqual(press.typed.letters, [], "\(message): on landing")
                    XCTAssertEqual(pressedKeys(press), [place], "\(message): drawn pressed")
                    keyboard.touchesEnded([next], with: nil)
                    XCTAssertEqual(press.typed.letters, ["P"], message)
                    if holdsALetter { keyboard.touchesEnded([press.finger], with: nil) }
                    nextMainQueueTurn()
                    press.keys.layoutIfNeeded()
                    XCTAssertEqual(press.typed.letters, ["P"], "\(message): after the next turn")
                    XCTAssertNil(keyboard.activeKey, message)
                    XCTAssertEqual(pressedKeys(press), [], "\(message): after the lift")
                    press.typed.onLetter = nil
                    try assertEveryKeyTypes(press, in: pose.other)
                }
            }
        }
    }

    /// The same finger held: its hold is not the old rows', and opens the accents of its key.
    func testAFingerLandingBeforeTheNewRowsKeepsItsHold() throws {
        for pose in Pose.allCases {
            for laidOut in [true, false] {
                let message = "\(pose) to \(pose.other), laid out: \(laidOut)"
                // The same hold on rows already there says what it types.
                let alone = try holding("e", in: pose.other)
                alone.keyboard.touchesFoundLongpress(FixedHold(at: alone.finger.point))
                XCTAssertNotNil(Self.menu(in: try XCTUnwrap(alone.keyboard.superview)), "no menu, so this test proves nothing")
                alone.keyboard.touchesEnded([alone.finger], with: nil)
                XCTAssertEqual(alone.typed.letters.count, 1)
                let press = try keyboard(in: pose, floating: layout(Self.floatingKeys), docked: layout(Self.dockedKeys))
                press.keyboard.frame.size.width = pose.other.width
                if laidOut { press.keyboard.layoutIfNeeded() }
                press.finger.point = alone.finger.point
                land(press.finger, on: press.keyboard)
                nextMainQueueTurn()
                press.keyboard.touchesFoundLongpress(FixedHold(at: press.finger.point))
                XCTAssertNotNil(Self.menu(in: try XCTUnwrap(press.keyboard.superview)), "\(message): the menu")
                press.keyboard.touchesEnded([press.finger], with: nil)
                XCTAssertEqual(press.typed.letters, alone.typed.letters, message)
            }
        }
    }

    /// Why the view need not time a hold for a finger that lands while the old one is down: UIKit
    /// reports one hold until every finger is up, the first one's.
    func testUIKitReportsNoSecondHoldWhileTheFirstFingerIsDown() throws {
        for lifts in [false, true] {
            let press = try holding("t", in: .docked)
            let recognizer = press.keyboard.longpressGestureRecognizer
            let holds = HoldCounter()
            recognizer.addTarget(holds, action: #selector(HoldCounter.changed))
            recognizer.touchesBegan([press.finger], with: UIEvent())
            wait(0.75)
            XCTAssertEqual(holds.began, 1)
            let next = FixedTouch(at: press.finger.point)
            recognizer.touchesBegan([next], with: UIEvent())
            if lifts { recognizer.touchesEnded([press.finger], with: UIEvent()) }
            wait(0.75)
            XCTAssertEqual(holds.began, 1, "the first finger lifted: \(lifts)")
        }
    }

    /// A letter lifted just before the swap: its preview, up for 40 ms more, goes with the rows.
    /// Only an iPhone-only app shows previews on an iPad.
    func testAKeyPreviewGoesWithTheRows() throws {
        for pose in Pose.allCases {
            for lifts in [false, true] {
                let press = try keyboard(in: pose, floating: layout(Self.floatingKeys), docked: layout(Self.dockedKeys))
                press.keyboard.traitOverrides.userInterfaceIdiom = .phone
                press.keyboard.updateTraitsIfNeeded()
                XCTAssertFalse(press.keyboard.shouldUseiPadLayout)
                press.finger.point = try middle(of: path(of: "t", in: pose), in: press.keys)
                land(press.finger, on: press.keyboard)
                XCTAssertFalse(press.keyboard.overlays.isEmpty, "no preview, so this test proves nothing")
                if lifts { press.keyboard.touchesEnded([press.finger], with: nil) }
                press.keyboard.bounds.size.width = pose.other.width
                XCTAssertTrue(press.keyboard.overlays.isEmpty, "\(pose) to \(pose.other), lifted first: \(lifts): at the swap")
                wait(0.2)
                XCTAssertTrue(press.keyboard.overlays.isEmpty, "\(pose) to \(pose.other), lifted first: \(lifts): 0.2 s later")
            }
        }
    }

    /// Return held while the rows change: it types nothing, and the next letters' previews have their own
    /// height. Only an iPhone-only app shows previews on an iPad.
    func testAHeldReturnLeavesTheNextPreviewItsSize() throws {
        // The floating rows, with Return where delete is.
        let floating = Self.floatingKeys.map { $0.replacingOccurrences(of: "⌫", with: "⏎") }
        func inAnIPhoneApp(_ pose: Pose) throws -> Press {
            let press = try keyboard(in: pose, floating: layout(floating), docked: layout(Self.dockedKeys))
            press.keyboard.traitOverrides.userInterfaceIdiom = .phone
            press.keyboard.updateTraitsIfNeeded()
            XCTAssertFalse(press.keyboard.shouldUseiPadLayout)
            return press
        }
        func previewSize(of finger: FixedTouch, on press: Press, in pose: Pose) throws -> CGSize {
            finger.point = try middle(of: path(of: "t", in: pose), in: press.keys)
            land(finger, on: press.keyboard)
            press.keyboard.layoutIfNeeded()
            let preview = try XCTUnwrap(press.keyboard.overlays.values.first, "no preview, so this test proves nothing")
            return try XCTUnwrap(preview.overlayContentView.subviews.first).bounds.size
        }
        for pose in Pose.allCases {
            let alone = try inAnIPhoneApp(pose.other)
            let size = try previewSize(of: alone.finger, on: alone, in: pose.other)

            let press = try inAnIPhoneApp(pose)
            let place = pose == .docked ? try path(of: "⏎", in: pose) : try path(of: "⌫", in: pose)
            press.finger.point = try middle(of: place, in: press.keys)
            land(press.finger, on: press.keyboard)
            press.keyboard.touchesFoundLongpress(FixedHold(at: press.finger.point))
            try swapRows(of: press, to: pose.other)
            press.keyboard.touchesEnded([press.finger], with: nil)
            XCTAssertEqual(press.typed.letters, [], "\(pose) to \(pose.other)")
            let next = FixedTouch(at: .zero)
            XCTAssertEqual(try previewSize(of: next, on: press, in: pose.other), size, "\(pose) to \(pose.other)")
            press.keyboard.touchesEnded([next], with: nil)
            XCTAssertEqual(press.typed.letters, ["t"], "\(pose) to \(pose.other)")
        }
    }

    /// The width goes to 0 and back, or changes, and the rows stay: the press is as it was. Its
    /// point, its key through a small drift, its slide to another key, and its repeat.
    func testAPressWithoutASwapIsUnchanged() throws {
        for (model, pose, width) in [
            ("iPad16,3", Pose.docked, 820.0), ("iPad16,3", .docked, 1180), ("iPad16,3", .floating, 320),
            ("iPhone18,3", .floating, 320), ("iPhone18,3", .floating, 820)
        ] {
            let place = try path(of: "t", in: pose)
            func check(types letter: String, _ move: (Press) throws -> Void) throws {
                let press = try holding("t", in: pose, model: model)
                try setWidth(width, of: press)
                try move(press)
                press.keyboard.touchesEnded([press.finger], with: nil)
                XCTAssertEqual(press.typed.letters, [letter], "\(model), \(pose), \(width) pt")
                XCTAssertEqual(press.keyboard.lastTriggerPoint, press.finger.point, "\(model), \(pose), \(width) pt")
            }
            try check(types: "t") { _ in }
            // Past the border by less than the cushion: the key stays, with the point it landed at.
            let drift = try holding("t", in: pose, model: model)
            let landed = drift.finger.point
            try setWidth(width, of: drift)
            let frame = try XCTUnwrap(drift.keys.layoutAttributesForItem(at: place)?.frame)
            drift.finger.point = CGPoint(x: frame.maxX + 5, y: frame.midY)
            drift.keyboard.touchesMoved([drift.finger], with: nil)
            drift.keyboard.touchesEnded([drift.finger], with: nil)
            XCTAssertEqual(drift.typed.letters, ["t"], "\(model), \(pose), \(width) pt")
            XCTAssertEqual(drift.keyboard.lastTriggerPoint, landed, "\(model), \(pose), \(width) pt")
            // Two keys further.
            try check(types: "u") { press in
                press.finger.point = try self.middle(of: IndexPath(item: place.item + 2, section: 0), in: press.keys)
                press.keyboard.touchesMoved([press.finger], with: nil)
            }

            let delete = try holding("⌫", in: pose, model: model)
            try setWidth(width, of: delete)
            wait(0.75)
            XCTAssertGreaterThan(delete.typed.repeats, 0, "\(model), \(pose), \(width) pt: the hold repeats")
            delete.keyboard.touchesEnded([delete.finger], with: nil)
        }
    }

    // MARK: - Return held (#1437)

    /// Holding return opens nothing, and lifting types what a tap types: one return on the key or a
    /// little off it, and otherwise what a tap that slid as far types. On an iPhone, a docked iPad and
    /// an iPad's floating keyboard.
    func testAHeldReturnTypesWhatATapTypes() throws {
        let moves: [(name: String, by: CGVector, types: [String]?)] = [
            ("still", .zero, ["⏎"]), ("a small drift", CGVector(dx: 3, dy: 3), ["⏎"]),
            ("up", CGVector(dx: 0, dy: -60), nil), ("left", CGVector(dx: -60, dy: 0), nil),
            ("far below", CGVector(dx: 0, dy: 300), nil)
        ]
        for (model, pose) in [("iPhone18,3", Pose.floating), ("iPad16,3", .docked), ("iPad16,3", .floating)] {
            for move in moves {
                func press(held: Bool) throws -> [String] {
                    let press = try pressOnReturn(in: pose, model: model)
                    let message = "\(model), \(pose), \(move.name)"
                    if held {
                        press.keyboard.touchesFoundLongpress(FixedHold(at: press.finger.point))
                        XCTAssertNil(Self.menu(in: try XCTUnwrap(press.keyboard.superview)), message)
                        XCTAssertTrue(press.keyboard.overlays.isEmpty, message)
                        XCTAssertEqual(press.typed.letters, [], "\(message): typed before the lift")
                    }
                    if move.by != .zero {
                        press.finger.point.x += move.by.dx
                        press.finger.point.y += move.by.dy
                        press.keyboard.touchesMoved([press.finger], with: nil)
                    }
                    press.keyboard.touchesEnded([press.finger], with: nil)
                    XCTAssertEqual(pressedKeys(press), [], message)
                    return press.typed.letters
                }
                let tapped = try press(held: false)
                if let types = move.types { XCTAssertEqual(tapped, types, "\(model), \(pose), \(move.name): tapped") }
                XCTAssertEqual(try press(held: true), tapped, "\(model), \(pose), \(move.name): held")
            }
        }
    }

    /// After a held return, lifted, the next letter's preview has its usual size.
    func testAHeldReturnLeavesTheNextPreviewItsSizeOnAnIPhone() throws {
        let tapped = try pressOnReturn(in: .floating, model: "iPhone18,3")
        tapped.keyboard.touchesEnded([tapped.finger], with: nil)
        let held = try pressOnReturn(in: .floating, model: "iPhone18,3")
        held.keyboard.touchesFoundLongpress(FixedHold(at: held.finger.point))
        held.keyboard.touchesEnded([held.finger], with: nil)
        XCTAssertEqual(try nextPreviewSize(on: held), try nextPreviewSize(on: tapped))
    }

    /// UIKit takes a held return away, with the width and the rows unchanged (#1435): no return is
    /// typed, and the next letter's preview has its usual size.
    func testACancelledHeldReturnTypesNothingAndLeavesTheNextPreviewItsSizeOnAnIPhone() throws {
        let tapped = try pressOnReturn(in: .floating, model: "iPhone18,3")
        tapped.keyboard.touchesEnded([tapped.finger], with: nil)
        let held = try pressOnReturn(in: .floating, model: "iPhone18,3")
        held.keyboard.touchesFoundLongpress(FixedHold(at: held.finger.point))
        held.keyboard.touchesCancelled([held.finger], with: nil)
        XCTAssertEqual(held.typed.letters, [])
        XCTAssertEqual(try nextPreviewSize(on: held), try nextPreviewSize(on: tapped))
        XCTAssertEqual(held.typed.letters, ["t"], "the next key types, and still no return")
    }

    /// UIKit goes on reporting a held return as the finger moves. Slid over Tab, whose hold would end
    /// the dictation's undo offer, then back or taken away, it triggers no hold; and the next
    /// finger's hold opens its menu.
    func testAHeldReturnSlidOverTabTriggersNoHold() throws {
        for cancelled in [false, true] {
            let press = try pressOnReturn(in: .docked, model: "iPad16,3")
            let keyboard = press.keyboard, finger = press.finger
            func report(_ state: UIGestureRecognizer.State) {
                keyboard.touchesFoundLongpress(FixedHold(at: finger.point, state: state))
            }
            let start = finger.point
            report(.began)
            finger.point = try middle(of: path(of: "⇥", in: .docked), in: press.keys)
            keyboard.touchesMoved([finger], with: nil)
            report(.changed)
            if cancelled {
                keyboard.touchesCancelled([finger], with: nil)
                report(.cancelled)
            } else {
                finger.point = start
                keyboard.touchesMoved([finger], with: nil)
                report(.changed)
                keyboard.touchesEnded([finger], with: nil)
                report(.ended)
            }
            let message = cancelled ? "cancelled on Tab" : "back on return"
            XCTAssertEqual(press.typed.holds, [], message)
            XCTAssertEqual(press.typed.letters, cancelled ? [] : ["⏎"], message)

            let next = FixedTouch(at: try middle(of: path(of: "e", in: .docked), in: press.keys))
            land(next, on: keyboard)
            keyboard.touchesFoundLongpress(FixedHold(at: next.point))
            XCTAssertNotNil(Self.menu(in: try XCTUnwrap(keyboard.superview)), "\(message): the next hold opens its menu")
            keyboard.touchesCancelled([next], with: nil)
        }
    }

    /// The size of the preview of « t », pressed next on the iPhone's rows, then lifted.
    private func nextPreviewSize(on press: Press) throws -> CGSize {
        let finger = FixedTouch(at: try middle(of: path(of: "t", in: .floating), in: press.keys))
        land(finger, on: press.keyboard)
        press.keyboard.layoutIfNeeded()
        let preview = try XCTUnwrap(
            press.keyboard.overlays[.input(key: "t", alternate: nil)], "no preview, so this test proves nothing")
        let size = try XCTUnwrap(preview.overlayContentView.subviews.first).bounds.size
        press.keyboard.touchesEnded([finger], with: nil)
        return size
    }

    /// A finger down on return, which ends row 2 docked and takes delete's place floating.
    private func pressOnReturn(in pose: Pose, model: String) throws -> Press {
        let floating = Self.floatingKeys.map { $0.replacingOccurrences(of: "⌫", with: "⏎") }
        let press = try keyboard(in: pose, model: model, floating: layout(floating), docked: layout(Self.dockedKeys))
        press.keyboard.traitOverrides.userInterfaceIdiom = pose == .docked ? .pad : .phone
        press.keyboard.updateTraitsIfNeeded()
        press.finger.point = try middle(of: path(of: pose == .docked ? "⏎" : "⌫", in: pose), in: press.keys)
        land(press.finger, on: press.keyboard)
        return press
    }

    // MARK: Helpers

    /// A finger down on `key` in `pose`.
    private func holding(_ key: Character, in pose: Pose, model: String = "iPad16,3") throws -> Press {
        let press = try keyboard(in: pose, model: model, floating: layout(Self.floatingKeys), docked: layout(Self.dockedKeys))
        press.finger.point = try middle(of: path(of: key, in: pose), in: press.keys)
        land(press.finger, on: press.keyboard)
        return press
    }

    private func keyboard(
        in pose: Pose, model: String = "iPad16,3", floating: KeyboardDefinition.Layout, docked: KeyboardDefinition.Layout
    ) throws -> Press {
        try useDevice(model)
        let typed = TypedKeys()
        let definition = KeyboardDefinition(
            name: "Test", locale: "fr", spaceName: "", returnName: "", longPress: ["e": ["é", "è"]],
            layout: floating, padLayout: docked)
        let keyboard = GiellaKeyboardView(definition: definition, theme: Theme.current(for: .current))
        keyboard.delegate = typed
        typed.keyboard = keyboard
        let window = try show(keyboard, size: CGSize(width: pose.width, height: 284))
        addTeardownBlock { @MainActor in window.isHidden = true }
        keyboard.update()
        nextMainQueueTurn()
        keyboard.layoutIfNeeded()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        return Press(keyboard: keyboard, typed: typed, finger: FixedTouch(at: .zero), keys: keys)
    }

    /// Docks or floats the keyboard under the finger.
    private func swapRows(of press: Press, to pose: Pose) throws {
        try setWidth(pose.width, of: press)
        XCTAssertEqual((0..<press.keys.numberOfSections).map { press.keys.numberOfItems(inSection: $0) }, pose.keys.map(\.count),
                       "the rows did not change, so this test proves nothing")
    }

    /// Takes the width through 0, as iPadOS does.
    private func setWidth(_ width: CGFloat, of press: Press) throws {
        press.keyboard.bounds.size.width = 0
        press.keyboard.layoutIfNeeded()
        press.keyboard.bounds.size.width = width
        press.keyboard.layoutIfNeeded()
        nextMainQueueTurn()
        press.keys.layoutIfNeeded()
    }

    private func path(of key: Character, in pose: Pose) throws -> IndexPath {
        let section = try XCTUnwrap(pose.keys.firstIndex { $0.contains(key) })
        return IndexPath(item: try XCTUnwrap(Array(pose.keys[section]).firstIndex(of: key)), section: section)
    }

    private func middle(of path: IndexPath, in keys: UICollectionView) throws -> CGPoint {
        let frame = try XCTUnwrap(keys.layoutAttributesForItem(at: path)?.frame)
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    private func pressedKeys(_ press: Press) -> [IndexPath] {
        press.keys.visibleCells.filter { ($0 as? GiellaKeyboardView.KeyCell)?.keyView?.active == true }
            .compactMap { press.keys.indexPath(for: $0) }
    }

    /// Autocorrect weighs the letters around the point a key was typed at: the nearest is the key.
    private func assertEachTapIsOnItsKey(_ typed: TypedKeys, _ message: String, line: UInt = #line) {
        for tap in typed.taps {
            XCTAssertEqual(tap.nearest, tap.letter, "\(message): « \(tap.letter) » sent with a point of « \(tap.nearest) »", line: line)
        }
    }

    /// Nothing is left of the press: a tap on each letter types it, once, at its own point.
    private func assertEveryKeyTypes(_ press: Press, in pose: Pose, line: UInt = #line) throws {
        press.typed.taps = []
        for letter in "azertyuiopqsdfghjklmwxcvbn" {
            press.typed.letters = []
            let tap = FixedTouch(at: try middle(of: path(of: letter, in: pose), in: press.keys))
            land(tap, on: press.keyboard)
            press.keyboard.touchesEnded([tap], with: nil)
            XCTAssertEqual(press.typed.letters, [String(letter)], line: line)
        }
        XCTAssertEqual(press.typed.taps.count, 26, line: line)
        assertEachTapIsOnItsKey(press.typed, "a new tap", line: line)
    }

    /// Lets the keyboard's own timers run.
    private func wait(_ seconds: TimeInterval) {
        let done = expectation(description: "\(seconds) s")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { done.fulfill() }
        wait(for: [done], timeout: seconds + 5)
    }
}

// MARK: - A finger landing on the shadow of a key's bubble (#1475)

extension KeyGridWidthTests {
    /// The bubble of « n » is up when the next finger lands on « k », above it in these rows, where
    /// the bubble's shadow is drawn. The shadow leaves the screen with the bubble, and a view that has left no
    /// longer passes its finger's lift on: the keyboard has to be the one that is touched.
    func testAFingerLandingOnABubblesShadowTypesItsKeyOnLift() throws {
        let press = try keyboard(
            in: .floating, model: "iPhone18,3", floating: layout(Self.floatingKeys), docked: layout(Self.dockedKeys))
        press.keyboard.traitOverrides.userInterfaceIdiom = .phone
        press.keyboard.updateTraitsIfNeeded()
        press.finger.point = try middle(of: path(of: "n", in: .floating), in: press.keys)
        land(press.finger, on: press.keyboard)
        press.keyboard.layoutIfNeeded()

        let bubble = try XCTUnwrap(press.keyboard.overlays[.input(key: "n", alternate: nil)], "no bubble")
        let shadow = try XCTUnwrap(
            press.keyboard.subviews.first { $0 !== bubble && $0.layer.shadowOpacity > 0 }, "the bubble has no shadow")
        let key = try XCTUnwrap(press.keys.layoutAttributesForItem(at: path(of: "k", in: .floating))?.frame)
        let onBoth = shadow.frame.intersection(key)
        XCTAssertFalse(onBoth.isEmpty, "the shadow does not reach « k », so this test proves nothing")
        let next = FixedTouch(at: CGPoint(x: onBoth.midX, y: onBoth.midY))

        // As UIKit does: the view under the finger gets the whole touch, and hands it up the
        // responder chain.
        let touched = try XCTUnwrap(press.keyboard.hitTest(next.point, with: nil))
        XCTAssertTrue(touched === press.keyboard, "the finger is given to \(type(of: touched))")
        press.keyboard.touchesEnded([press.finger], with: nil)
        touched.touchesBegan([next], with: nil)
        wait(0.2)
        XCTAssertNil(shadow.superview, "the shadow is still there, so this test proves nothing")
        touched.touchesEnded([next], with: nil)
        XCTAssertEqual(press.typed.letters, ["n", "k"])
    }
}

/// A finger at one point of the grid.
private final class FixedTouch: UITouch {
    var point: CGPoint
    var now = UITouch.Phase.began

    init(at point: CGPoint) {
        self.point = point
        super.init()
    }

    override var phase: UITouch.Phase { now }

    var time: TimeInterval = 0
    override var timestamp: TimeInterval { time }

    override func location(in view: UIView?) -> CGPoint { point }
}

/// Records what each swipe's lift delivers.
private final class SwipeSpy: SwipeTypingOutput {
    var ends: [[String]] = []
    var cancels = 0

    func swipeTypingContextBefore() -> String? { nil }
    func swipeTypingDidBegin() {}
    func swipeTypingPreview(_ readings: [String]) {}
    func swipeTypingDidEnd(readings: [String]) { ends.append(readings) }
    func swipeTypingDidCancel() { cancels += 1 }
    func swipeTypingOwnWords(language: String) -> [String] { [] }
}

/// Counts the holds a recognizer reports.
private final class HoldCounter: NSObject {
    var began = 0

    @objc func changed(_ recognizer: UIGestureRecognizer) {
        if recognizer.state == .began { began += 1 }
    }
}

/// A hold as UIKit reports it: just recognized, unless told otherwise.
private final class FixedHold: UILongPressGestureRecognizer {
    private let point: CGPoint
    private let reported: UIGestureRecognizer.State

    init(at point: CGPoint, state: UIGestureRecognizer.State = .began) {
        self.point = point
        reported = state
        super.init(target: nil, action: nil)
    }

    override var state: UIGestureRecognizer.State {
        get { reported }
        set {}
    }

    override func location(in view: UIView?) -> CGPoint { point }
}

/// Records the letters the keyboard types, and its tab, shift, caps lock and return keys.
private final class TypedKeys: NSObject, GiellaKeyboardViewDelegate, GiellaKeyboardViewKeyboardKeyDelegate {
    var letters: [String] = []
    /// Set to record `taps`: each letter typed, and the one whose centre is nearest to the point
    /// autocorrect reads for it.
    weak var keyboard: GiellaKeyboardView?
    var taps: [(letter: String, nearest: String)] = []
    /// The keys whose hold is triggered.
    var holds: [KeyType] = []
    /// The ticks of a held backspace, and its moves read as a slide.
    var repeats = 0
    var deleteSlides = 0
    /// Runs as a letter is typed: the bridge turns the shifted page back there.
    var onLetter: (() -> Void)?

    func didTriggerKey(_ key: KeyDefinition) {
        if case .input(let letter, _) = key.type, let point = keyboard?.spatialTriggerPoint,
           let nearest = keyboard?.spatialKeys()?.centres.min(by: { distance($0.value, point) < distance($1.value, point) }) {
            taps.append((letter, String(nearest.key)))
        }
        switch key.type {
        case .input(let letter, _):
            letters.append(letter)
            onLetter?()
        case .tab: letters.append("⇥")
        case .caps: letters.append("⇪")
        case .shift: letters.append("⇧")
        case .returnkey: letters.append("⏎")
        case .backspace: letters.append("⌫")
        default: break
        }
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    func didSwipeKey(_ key: KeyDefinition) {
        if case .input(_, let upper?) = key.type { letters.append(upper) }
    }

    func didTriggerDoubleTap(forKey key: KeyDefinition) {
        if key.type == .shift { letters.append("⇧⇧") }
    }

    func didTriggerHoldKey(_ key: KeyDefinition) { holds.append(key.type) }
    func didTriggerRepeat(_ key: KeyDefinition, wordMode: Bool) -> KeyRepeatOutcome {
        repeats += 1
        return .unavailable
    }

    func didMoveCursor(_ movement: Int) {}
    func trackpadTextContext() -> (before: String, after: String) { ("", "") }
    func deleteSwipeBegan(atX x: CGFloat, step: CGFloat) {}
    func deleteSwipeMoved(toX x: CGFloat) -> Bool {
        deleteSlides += 1
        return false
    }

    func deleteSwipeEnded() {}
    func didTriggerKeyboardButton(sender: UIView, forEvent event: UIEvent) {}
}
