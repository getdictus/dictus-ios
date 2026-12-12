// DictusCore/Tests/DictusCoreTests/DuoSplitKeyboardTests.swift
// The iPhone Duo's split keyboard (#1190): when it applies (posture × switch × choice ×
// device), the two halves' geometry, and the duplicated key read as one key by spatial
// autocorrect and swipe typing (`SplitKeyPlane.unsplit`, Hex's `KeyboardLayout.unsplitX`).
import CoreGraphics
import XCTest
@testable import DictusCore

final class DuoSplitKeyboardTests: XCTestCase {

    private let accuracy: CGFloat = 0.001

    // MARK: - Fixtures

    private typealias Key = SplitKeyPlane.Key

    private func chars(_ count: Int) -> [Key] { Array(repeating: Key(units: 1, kind: .character), count: count) }

    /// `KeyboardLayouts`' bottom row on the Duo, which needs a globe:
    /// `[🌐 1] [123 1.5] [emoji 1.5] [space 4] [return 2]`.
    private let bottomWithGlobe: [Key] = [
        Key(units: 1, kind: .other), Key(units: 1.5, kind: .other), Key(units: 1.5, kind: .character),
        Key(units: 4, kind: .space), Key(units: 2, kind: .other)
    ]

    /// QWERTY's letter page (`KeyboardLayouts.qwertyNormal`).
    private var qwerty: [[Key]] {
        [
            chars(10),
            [Key(units: 0.5, kind: .spacer)] + chars(9) + [Key(units: 0.5, kind: .spacer)],
            [Key(units: 1.5, kind: .other)] + chars(7) + [Key(units: 1.5, kind: .other)],
            bottomWithGlobe
        ]
    }

    /// AZERTY's letter page: row 3 is shift, w x c v b n, the accent key, delete.
    private var azerty: [[Key]] {
        [chars(10), chars(10), [Key(units: 1.5, kind: .other)] + chars(7) + [Key(units: 1.5, kind: .other)], bottomWithGlobe]
    }

    /// QWERTZ's letter page: 11, 11, then shift + 7 + delete.
    private var qwertz: [[Key]] {
        [chars(11), chars(11), [Key(units: 1.5, kind: .other)] + chars(7) + [Key(units: 1.5, kind: .other)], bottomWithGlobe]
    }

    /// The 123 page: digits, punctuation, then #+=, a spacer, five 1.2-unit keys, a spacer, delete.
    private var numbers: [[Key]] {
        [
            chars(10), chars(10),
            [Key(units: 1.5, kind: .other), Key(units: 0.5, kind: .spacer)]
                + Array(repeating: Key(units: 1.2, kind: .character), count: 5)
                + [Key(units: 0.5, kind: .spacer), Key(units: 1.5, kind: .other)],
            bottomWithGlobe
        ]
    }

    /// The Duo open upright: Dictus's view is 801 pt wide (the 951 pt screen less iOS's 75 pt
    /// platter on each side), its grid 170 pt today and 199 pt with the Duo heights (#1158).
    private let width: CGFloat = 801
    private let grid: CGFloat = 170
    /// What the joined keyboard draws there by default: the SE's turned plane, since
    /// `UIScreen.main` is the cover (#1157).
    private let defaultPlane = KeyPlaneGeometry.apple(.small, .landscape)

    private let cover = CGSize(width: 466, height: 678)
    private let coverTurned = CGSize(width: 678, height: 466)
    private let openUpright = CGSize(width: 951, height: 669)
    private let openTurned = CGSize(width: 669, height: 951)

    private func split(_ rows: [[Key]], width: CGFloat? = nil, height: CGFloat? = nil, base: KeyPlaneGeometry? = nil) throws -> SplitKeyPlane {
        try XCTUnwrap(SplitKeyPlane(rows: rows, width: width ?? self.width, height: height ?? grid, base: base ?? defaultPlane))
    }

    private func centre(_ rect: CGRect) -> CGPoint { CGPoint(x: rect.midX, y: rect.midY) }

    /// The split items of row `row` that come from joined key `source`.
    private func copies(of source: Int, row: Int, in plane: SplitKeyPlane) -> [(SplitKeyPlane.Item, KeyPlaneSlot)] {
        zip(plane.rows[row], plane.slots[row]).filter { $0.0.source == source }
    }

    // MARK: - When it applies

    func testSplitsOnlyOnTheDuoOpenUprightWithTheSwitchAndTheChoice() {
        XCTAssertTrue(DuoSplitKeyboard.applies(isFoldable: true, enabled: true, selected: true, screen: openUpright))
        for screen in [cover, coverTurned, openTurned] {
            XCTAssertFalse(
                DuoSplitKeyboard.applies(isFoldable: true, enabled: true, selected: true, screen: screen),
                "joined at \(screen): folded, turned"
            )
        }
        XCTAssertFalse(DuoSplitKeyboard.applies(isFoldable: true, enabled: false, selected: true, screen: openUpright), "switch off")
        XCTAssertFalse(DuoSplitKeyboard.applies(isFoldable: true, enabled: true, selected: false, screen: openUpright), "joined chosen")
        XCTAssertFalse(DuoSplitKeyboard.applies(isFoldable: true, enabled: true, selected: true, screen: .zero), "no screen yet")
    }

    /// Any other iPhone or iPad stops at `isFoldable`: whatever is stored and whatever the
    /// screen (an iPad's is wider than tall too), it is joined and reads nothing.
    func testAnyOtherDeviceIsJoinedAndReadsNothing() {
        var reads = 0
        func read<T>(_ value: T) -> T {
            reads += 1
            return value
        }
        let screens = [openUpright, CGSize(width: 1180, height: 820), CGSize(width: 874, height: 402), CGSize(width: 402, height: 874)]
        for screen in screens {
            XCTAssertFalse(DuoSplitKeyboard.applies(
                isFoldable: false, enabled: read(true), selected: read(true), screen: read(screen)
            ))
        }
        XCTAssertEqual(reads, 0)

        // On the Duo with the switch off, neither the choice nor the screen is read.
        XCTAssertFalse(DuoSplitKeyboard.applies(isFoldable: true, enabled: false, selected: read(true), screen: read(openUpright)))
        XCTAssertEqual(reads, 0)
    }

    // MARK: - The switch and the choice

    /// An Experiments switch (#1203's rule, `ExperimentsMenu.value`): off by default; a Debug
    /// or TestFlight build acts on the stored choice; the App Store build reads the default,
    /// whatever is stored, and writes nothing. The ☰ choice is joined by default.
    func testTheSwitchFollowsTheExperimentsMenuRuleAndTheChoiceIsJoinedByDefault() throws {
        let suite = "dictus.tests.duoSplit"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        defer { store.removePersistentDomain(forName: suite) }

        XCTAssertEqual(SharedKeys.keyboardDuoSplit, "dictus.keyboard.duoSplit")
        XCTAssertEqual(SharedKeys.keyboardDuoSplitSelected, "dictus.keyboard.duoSplitSelected")
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.duoSplit)
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.duoSplitSelected)

        let debug = KeyboardFeatureSettings(store: store, channel: .testBuild, configuration: .debug)
        let testFlight = KeyboardFeatureSettings(store: store, channel: .testBuild, configuration: .release)
        let appStore = KeyboardFeatureSettings(store: store, channel: .appStore, configuration: .release)
        for settings in [debug, testFlight, appStore] {
            XCTAssertFalse(settings.isDuoSplitEffective, "off by default")
            XCTAssertFalse(settings.duoSplitSelected, "joined by default")
        }
        XCTAssertNil(store.object(forKey: SharedKeys.keyboardDuoSplit), "reading the default stores nothing")
        XCTAssertNil(store.object(forKey: SharedKeys.keyboardDuoSplitSelected))

        debug.duoSplit = true
        debug.duoSplitSelected = true
        XCTAssertTrue(debug.isDuoSplitEffective, "Debug: the stored choice")
        XCTAssertTrue(testFlight.isDuoSplitEffective, "TestFlight: the stored choice")
        XCTAssertFalse(appStore.isDuoSplitEffective, "App Store: the default, whatever is stored")
        XCTAssertEqual(store.object(forKey: SharedKeys.keyboardDuoSplit) as? Bool, true, "the choice is kept, not reset")
        XCTAssertTrue(testFlight.duoSplitSelected, "the ☰ choice is kept in the App Group")

        // The keyboard reads the channel the app recorded: nothing recorded is the App Store.
        XCTAssertFalse(KeyboardFeatureSettings.forKeyboard(store: store).isDuoSplitEffective)
    }

    // MARK: - Which half

    /// QWERTY: the top row splits five and five; G (home row) and V (bottom row) go to both
    /// halves, as on Apple's English split keyboard; the space bar is cut at the middle.
    func testQWERTYDuplicatesGAndVAndCutsTheSpaceBar() {
        let rows = qwerty.map(SplitKeyPlane.items(for:))
        XCTAssertEqual(rows[0].filter { $0.half == .left }.map(\.source), [0, 1, 2, 3, 4])
        XCTAssertEqual(rows[0].filter { $0.half == .right }.map(\.source), [5, 6, 7, 8, 9])

        // Home row: spacer, a s d f g | g h j k l, spacer. G is source 5.
        XCTAssertEqual(rows[1].filter { $0.half == .left }.map(\.source), [0, 1, 2, 3, 4, 5])
        XCTAssertEqual(rows[1].filter { $0.half == .right }.map(\.source), [5, 6, 7, 8, 9, 10])
        let gs = rows[1].filter { $0.source == 5 }
        XCTAssertEqual(gs.count, 2)
        XCTAssertEqual(gs[0].start, gs[1].start, accuracy: accuracy, "both copies carry G's own span")

        // Bottom letter row: shift z x c v | v b n m delete. V is source 4.
        XCTAssertEqual(rows[2].filter { $0.half == .left }.map(\.source), [0, 1, 2, 3, 4])
        XCTAssertEqual(rows[2].filter { $0.half == .right }.map(\.source), [4, 5, 6, 7, 8])

        // globe 123 emoji space | space return; the space bar [4, 8) is cut at 5.
        let spaces = rows[3].filter { $0.source == 3 }
        XCTAssertEqual(spaces.map(\.half), [.left, .right])
        XCTAssertEqual(spaces[0].end, 5, accuracy: accuracy)
        XCTAssertEqual(spaces[1].start, 5, accuracy: accuracy)
        XCTAssertEqual(rows[3].filter { $0.half == .left }.map(\.source), [0, 1, 2, 3])
        XCTAssertEqual(rows[3].filter { $0.half == .right }.map(\.source), [3, 4])
    }

    func testAZERTYQWERTZAndThe123PageSplitByTheSameRule() {
        let azertyRows = azerty.map(SplitKeyPlane.items(for:))
        XCTAssertEqual(azertyRows[0].count, 10, "a z e r t | y u i o p: no key across the middle")
        XCTAssertEqual(azertyRows[1].count, 10, "q s d f g | h j k l m")
        XCTAssertEqual(azertyRows[2].filter { $0.source == 4 }.count, 2, "V on both halves")

        let qwertzRows = qwertz.map(SplitKeyPlane.items(for:))
        XCTAssertEqual(qwertzRows[0].filter { $0.source == 5 }.count, 2, "Z on both halves (11 keys)")
        XCTAssertEqual(qwertzRows[1].filter { $0.source == 5 }.count, 2, "H on both halves (11 keys)")

        let numberRows = numbers.map(SplitKeyPlane.items(for:))
        XCTAssertEqual(numberRows[2].filter { $0.source == 4 }.count, 2, "? on both halves")
        XCTAssertFalse(numberRows[2].contains { $0.source == 1 && $0.half == .right })
    }

    /// A spacer across the middle is left out, and any other key across it goes whole to the
    /// half that holds more of it.
    func testASpacerAcrossTheMiddleIsLeftOutAndAnotherKeyGoesWhole() {
        let spacer = SplitKeyPlane.items(for: [Key(units: 4, kind: .other), Key(units: 2, kind: .spacer), Key(units: 4, kind: .other)])
        XCTAssertEqual(spacer.map(\.source), [0, 2])
        let other = SplitKeyPlane.items(for: [Key(units: 4.5, kind: .other), Key(units: 1.5, kind: .other), Key(units: 4, kind: .other)])
        XCTAssertEqual(other.map(\.half), [.left, .right, .right], "the key [4.5, 6) is mostly right of 5")
    }

    // MARK: - The two halves

    /// On the Duo open upright: Apple's split keys (57 pt a unit, 46.3 pt letter keycaps),
    /// the left half from 10 pt in, the right half to 10 pt in, the middle between them, and
    /// the rows exactly where the joined keyboard draws them.
    func testTheHalvesSitAtTheSidesWithApplesSplitKeys() throws {
        for page in [qwerty, azerty, numbers] {
            let plane = try split(page)
            XCTAssertEqual(plane.pitch, SplitKeyPlane.keyPitch, accuracy: accuracy)
            for (r, slots) in plane.slots.enumerated() {
                let items = plane.rows[r]
                let firstKey = zip(items, slots).first { $0.0.source != nil && page[r][$0.0.source ?? 0].kind != .spacer }
                let lastKey = zip(items, slots).reversed().first { $0.0.source != nil && page[r][$0.0.source ?? 0].kind != .spacer }
                if page[r].first?.kind != .spacer {
                    XCTAssertEqual(try XCTUnwrap(firstKey).1.cap.minX, SplitKeyPlane.sideInset, accuracy: accuracy, "row \(r)")
                }
                if page[r].last?.kind != .spacer {
                    XCTAssertEqual(try XCTUnwrap(lastKey).1.cap.maxX, width - SplitKeyPlane.sideInset, accuracy: accuracy, "row \(r)")
                }
                // Rows: Apple's vertical plane, the same keycaps' tops and heights as joined.
                for slot in slots where slot.cap.width > 0 {
                    XCTAssertEqual(slot.cap.minY, plane.joined[r][0].cap.minY, accuracy: accuracy)
                    XCTAssertEqual(slot.cap.height, defaultPlane.keyHeight, accuracy: accuracy)
                }
            }
            let letter = plane.slots[0][0].cap
            XCTAssertEqual(letter.width, SplitKeyPlane.keyPitch - SplitKeyPlane.keyGap, accuracy: accuracy, "46.3 pt")
        }
    }

    /// Each row's targets tile the grid: from 0 to the width with no gap and no overlap, the
    /// middle one item that types nothing, at least `minimumMiddle` wide; every keycap inside
    /// its target; the first row up to the grid's top and the last down to its bottom, so
    /// the grid, and the declared height with it, do not change.
    func testTheTargetsTileTheGridAndTheMiddleIsNoKeys() throws {
        for page in [qwerty, azerty, qwertz, numbers] {
            let plane = try split(page)
            for (r, slots) in plane.slots.enumerated() {
                XCTAssertEqual(slots.first?.hit.minX ?? -1, 0, accuracy: accuracy)
                XCTAssertEqual(slots.last?.hit.maxX ?? -1, width, accuracy: accuracy)
                for (a, b) in zip(slots, slots.dropFirst()) {
                    XCTAssertEqual(a.hit.maxX, b.hit.minX, accuracy: accuracy, "row \(r) tiles")
                }
                for slot in slots where slot.cap.width > 0 {
                    XCTAssertTrue(slot.hit.insetBy(dx: -accuracy, dy: -accuracy).contains(slot.cap), "row \(r): keycap in its target")
                }
                let middles = zip(plane.rows[r], slots).filter { $0.0.half == .middle }
                XCTAssertEqual(middles.count, 1)
                XCTAssertNil(middles[0].0.source)
                XCTAssertGreaterThanOrEqual(middles[0].1.hit.width, SplitKeyPlane.minimumMiddle - accuracy)
                XCTAssertEqual(plane.rows[r].count, slots.count)
            }
            XCTAssertEqual(plane.slots[0][0].hit.minY, 0, accuracy: accuracy)
            XCTAssertEqual(plane.slots[3][0].hit.maxY, grid, accuracy: accuracy)
        }
    }

    /// QWERTZ's 11-key rows fit too: the unit narrows only if the middle would get too thin.
    func testANarrowGridNarrowsTheUnitAndATooNarrowOneStaysJoined() throws {
        let narrow = try split(qwerty, width: 600)
        XCTAssertLessThan(narrow.pitch, SplitKeyPlane.keyPitch)
        for slots in narrow.slots {
            let middle = slots.first { $0.cap.width == 0 }
            XCTAssertGreaterThanOrEqual(middle?.hit.width ?? 0, SplitKeyPlane.minimumMiddle - accuracy)
        }
        XCTAssertNil(SplitKeyPlane(rows: qwerty, width: 150, height: grid, base: defaultPlane))
    }

    /// The vertical plane is the joined keyboard's: Apple's Duo rows where the grid holds
    /// them (199 pt with the Duo heights), the SE's turned rows where it does not (170 pt).
    func testTheRowsAreTheJoinedKeyboards() throws {
        let duo = KeyPlaneGeometry.appleDuo(.openUpright)
        let short = try split(qwerty, base: duo)
        XCTAssertEqual(short.geometry.keyHeight, defaultPlane.keyHeight, accuracy: accuracy, "170 pt: Apple's Duo rows do not fit")
        XCTAssertEqual(short.joined, try XCTUnwrap(defaultPlane.layout(rows: qwerty.map { $0.map(\.units) }, width: width, height: grid)))

        let tall = try split(qwerty, height: 199, base: duo)
        XCTAssertEqual(tall.geometry.keyHeight, duo.keyHeight, accuracy: accuracy)
        XCTAssertEqual(tall.geometry.rowPitch, duo.rowPitch, accuracy: accuracy)
        XCTAssertEqual(tall.geometry.keyGap, SplitKeyPlane.keyGap, accuracy: accuracy)
    }

    func testAPageOfAnotherRowCountStaysJoined() {
        XCTAssertNil(SplitKeyPlane(rows: [chars(10)] + qwerty, width: width, height: 270, base: defaultPlane))
        XCTAssertNil(SplitKeyPlane(rows: [], width: width, height: grid, base: defaultPlane))
    }

    // MARK: - One key for spatial autocorrect and swipe typing

    /// The duplicated key is one key: both copies' centres land on that key's centre on the
    /// joined page, which is the keyboard the spatial decoder and swipe typing score against.
    func testBothCopiesOfTheDuplicatedKeyAreOneKey() throws {
        let cases: [([[Key]], Int, Int, String)] = [
            (qwerty, 1, 5, "QWERTY G"), (qwerty, 2, 4, "QWERTY V"), (azerty, 2, 4, "AZERTY V"),
            (qwertz, 0, 5, "QWERTZ Z"), (qwertz, 1, 5, "QWERTZ H"), (numbers, 2, 4, "123 ?")
        ]
        for (page, row, source, name) in cases {
            let plane = try split(page)
            let both = copies(of: source, row: row, in: plane)
            XCTAssertEqual(both.map(\.0.half), [.left, .right], name)
            let joined = centre(plane.joined[row][source].cap)
            for (_, slot) in both {
                let read = plane.unsplit(centre(slot.cap))
                XCTAssertEqual(read.x, joined.x, accuracy: accuracy, name)
                XCTAssertEqual(read.y, joined.y, accuracy: accuracy, name)
            }
        }
    }

    /// Every other key's centre reads as its own centre on the joined page, and each half of
    /// the space bar as a point on the joined space bar.
    func testEveryKeyReadsAsItselfOnTheJoinedPage() throws {
        for page in [qwerty, azerty, qwertz, numbers] {
            let plane = try split(page)
            for (r, row) in plane.rows.enumerated() {
                for (item, slot) in zip(row, plane.slots[r]) {
                    guard let source = item.source else { continue }
                    let read = plane.unsplit(centre(slot.cap))
                    let joined = plane.joined[r][source]
                    switch page[r][source].kind {
                    case .space:
                        XCTAssertTrue(joined.cap.insetBy(dx: -accuracy, dy: -accuracy).contains(read), "row \(r) space")
                    case .character, .other, .spacer:
                        XCTAssertEqual(read.x, joined.cap.midX, accuracy: accuracy, "row \(r) key \(source)")
                    }
                }
            }
        }
    }

    /// A swipe from one half to the other never jumps back: along a row the joined x only
    /// grows, through the middle as well.
    func testASwipeAcrossTheMiddleNeverJumpsBack() throws {
        let plane = try split(qwerty)
        for row in plane.slots {
            let y = row[0].cap.midY
            var previous = -CGFloat.infinity
            for step in 0...801 {
                let x = plane.unsplit(CGPoint(x: CGFloat(step), y: y)).x
                XCTAssertGreaterThanOrEqual(x, previous - accuracy)
                previous = x
            }
        }
    }

    /// The tap's row is kept: unsplit moves x only, and a point above or below the grid reads
    /// on the nearest row.
    func testUnsplitKeepsTheRow() throws {
        let plane = try split(azerty)
        for point in [CGPoint(x: 700, y: -5), CGPoint(x: 700, y: 60), CGPoint(x: 20, y: grid + 3)] {
            XCTAssertEqual(plane.unsplit(point).y, point.y)
        }
        let rightP = plane.slots[0].last?.cap ?? .zero
        XCTAssertEqual(plane.unsplit(centre(rightP)).x, plane.joined[0][9].cap.midX, accuracy: accuracy, "P")
    }
}
