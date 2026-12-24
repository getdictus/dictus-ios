// DictusAppTests/KeyGridWidthTests.swift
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

    /// The rows follow the device, and CI runs these tests on an iPhone.
    private func useIPad() throws {
        let real = GiellaKeyboardView.deviceCapabilities
        GiellaKeyboardView.deviceCapabilities = DeviceCapabilities(
            physicalMemoryGB: 8, availableMemoryMB: 0, deviceModelIdentifier: "iPad16,3", thermalState: .nominal)
        addTeardownBlock { @MainActor in GiellaKeyboardView.deviceCapabilities = real }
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
                XCTAssertEqual(frame.minX, edge, accuracy: 1, "row \(section), key \(item): left edge", line: line)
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
                case "⏎": return KeyDefinition(type: .returnkey(name: ""))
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
        delegate: TypedKeys, rows: [String]? = nil, padLayout: KeyboardDefinition.Layout? = nil
    ) -> GiellaKeyboardView {
        let definition = KeyboardDefinition(
            name: "Test", locale: "fr", spaceName: "", returnName: "",
            layout: layout(rows ?? self.rows), padLayout: padLayout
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

/// A finger at one point of the grid.
private final class FixedTouch: UITouch {
    private let point: CGPoint

    init(at point: CGPoint) {
        self.point = point
        super.init()
    }

    override func location(in view: UIView?) -> CGPoint { point }
}

/// Records the letters the keyboard types, and its tab, caps lock and return keys.
private final class TypedKeys: NSObject, GiellaKeyboardViewDelegate, GiellaKeyboardViewKeyboardKeyDelegate {
    var letters: [String] = []

    func didTriggerKey(_ key: KeyDefinition) {
        switch key.type {
        case .input(let letter, _): letters.append(letter)
        case .tab: letters.append("⇥")
        case .caps: letters.append("⇪")
        case .returnkey: letters.append("⏎")
        default: break
        }
    }

    func didSwipeKey(_ key: KeyDefinition) {}
    func didTriggerDoubleTap(forKey key: KeyDefinition) {}
    func didTriggerHoldKey(_ key: KeyDefinition) {}
    func didTriggerRepeat(_ key: KeyDefinition, wordMode: Bool) -> KeyRepeatOutcome { .unavailable }
    func didMoveCursor(_ movement: Int) {}
    func trackpadTextContext() -> (before: String, after: String) { ("", "") }
    func deleteSwipeBegan(atX x: CGFloat, step: CGFloat) {}
    func deleteSwipeMoved(toX x: CGFloat) -> Bool { false }
    func deleteSwipeEnded() {}
    func didTriggerKeyboardButton(sender: UIView, forEvent event: UIEvent) {}
}
