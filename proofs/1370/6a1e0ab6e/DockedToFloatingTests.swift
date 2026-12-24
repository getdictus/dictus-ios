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

    /// 820 pt: a docked 11" iPad. Tall enough for Apple's key plane on every device.
    private let docked = CGSize(width: 820, height: 314)

    /// Docked → 0 → floating through Auto Layout, as in the extension.
    func testDockedKeyPlaneIsLaidOutAgainForTheFloatingWidthThroughAConstraint() throws {
        try checkDockedToFloating { keyboard in
            keyboard.translatesAutoresizingMaskIntoConstraints = false
            let width = keyboard.widthAnchor.constraint(equalToConstant: self.docked.width)
            let host = try XCTUnwrap(keyboard.superview)
            NSLayoutConstraint.activate([
                width,
                keyboard.heightAnchor.constraint(equalToConstant: self.docked.height),
                keyboard.leadingAnchor.constraint(equalTo: host.leadingAnchor),
                keyboard.topAnchor.constraint(equalTo: host.topAnchor, constant: 200)
            ])
            return {
                width.constant = $0
                host.layoutIfNeeded()
            }
        }
    }

    /// Docked → 0 → floating through `frame`, which does not call `bounds.didSet`.
    func testDockedKeyPlaneIsLaidOutAgainForTheFloatingWidthThroughAFrame() throws {
        try checkDockedToFloating { keyboard in
            return {
                keyboard.frame.size.width = $0
                keyboard.layoutIfNeeded()
            }
        }
    }

    private func checkDockedToFloating(
        settingWidthWith makeSetter: (GiellaKeyboardView) throws -> (CGFloat) -> Void
    ) throws {
        let typed = TypedKeys()
        let keyboard = makeKeyboard(delegate: typed)
        let window = try show(keyboard, size: docked)
        defer { window.isHidden = true }
        let setWidth = try makeSetter(keyboard)
        setWidth(docked.width)
        // `show` set the size through `frame`: lay out the docked key plane before the switch.
        keyboard.update()
        let keys = try XCTUnwrap(keyboard.subviews.compactMap { $0 as? UICollectionView }.first)
        nextMainQueueTurn()
        keys.layoutIfNeeded()
        assertKeysSpanTheGrid(keys, width: docked.width)
        // In the even grid every row is as tall; in a key plane the first one is taller.
        let first = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: 0, section: 0))?.frame.height)
        let second = try XCTUnwrap(keys.layoutAttributesForItem(at: IndexPath(item: 0, section: 1))?.frame.height)
        XCTAssertGreaterThan(abs(first - second), 1, "no key plane, so this test proves nothing about its widths")

        setWidth(0)
        setWidth(grid.width)
        nextMainQueueTurn()
        keys.layoutIfNeeded()
        assertKeysSpanTheGrid(keys, width: grid.width)
        assertTapsTypeTheKeysDrawn(on: keyboard, typed: typed, size: CGSize(width: grid.width, height: docked.height))
    }

    // MARK: - Checks

    private func assertKeysSpanTheGrid(_ keys: UICollectionView, width: CGFloat? = nil, line: UInt = #line) {
        let width = width ?? grid.width
        for section in rows.indices {
            let frames = (0..<rows[section].count).compactMap { item in
                keys.cellForItem(at: IndexPath(item: item, section: section))?.frame
            }
            XCTAssertEqual(frames.count, rows[section].count, "row \(section): keys on screen", line: line)
            XCTAssertEqual(frames.first?.minX ?? -1, 0, accuracy: 1, "row \(section): left edge", line: line)
            XCTAssertEqual(frames.last?.maxX ?? -1, width, accuracy: 2, "row \(section): right edge", line: line)
        }
    }

    /// Taps the middle of each key's place in a grid of ten equal columns and four equal rows.
    private func assertTapsTypeTheKeysDrawn(on keyboard: GiellaKeyboardView, typed: TypedKeys, size: CGSize? = nil, line: UInt = #line) {
        let size = size ?? grid
        for (section, row) in rows.enumerated() {
            for (item, letter) in row.enumerated() {
                let touch = FixedTouch(at: CGPoint(
                    x: (CGFloat(item) + 0.5) * size.width / 10,
                    y: (CGFloat(section) + 0.5) * size.height / 4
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

    private func makeKeyboard(delegate: TypedKeys) -> GiellaKeyboardView {
        let page = rows.map { row in row.map { KeyDefinition(type: .input(key: String($0), alternate: nil)) } }
        let definition = KeyboardDefinition(
            name: "Test", locale: "fr", spaceName: "", returnName: "",
            layout: KeyboardDefinition.Layout(normal: page, shifted: page, symbols1: page, symbols2: page)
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

/// Records the letters the keyboard types.
private final class TypedKeys: NSObject, GiellaKeyboardViewDelegate, GiellaKeyboardViewKeyboardKeyDelegate {
    var letters: [String] = []

    func didTriggerKey(_ key: KeyDefinition) {
        if case .input(let letter, _) = key.type { letters.append(letter) }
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
