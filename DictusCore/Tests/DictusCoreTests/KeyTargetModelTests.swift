// DictusCore/Tests/DictusCoreTests/KeyTargetModelTests.swift
// Key-target resizing (#949): the trie's prefix mass, the model's guardrails (the centre
// rule, the bounded boundary shift), accent folding, the word prefix, the fallback for a
// language without data, the switch, and the "off" path that must stay today's hit test.

import CoreGraphics
import XCTest
@testable import DictusCore

final class KeyTargetModelTests: XCTestCase {

    // MARK: - A trie of our own

    /// Writes a `DTRI` file in the shipped format (`dictus_trie_format.h`): one node per
    /// character, 4-byte child pointers, frequencies stored as `65535 · ln(1+c)/ln(1+max)`
    /// the way `tools/dict_builder.py` stores them.
    private final class TrieNode {
        var children: [(UInt16, TrieNode)] = []
        var count: Double?

        func child(_ unit: UInt16) -> TrieNode {
            if let found = children.first(where: { $0.0 == unit }) { return found.1 }
            let node = TrieNode()
            children.append((unit, node))
            return node
        }
    }

    private func writeTrie(_ words: [String: Double]) throws -> String {
        let root = TrieNode()
        for (word, count) in words {
            var node = root
            for unit in word.utf16 { node = node.child(unit) }
            node.count = count
        }
        let maxCount = words.values.max() ?? 1
        func size(_ node: TrieNode) -> Int { 1 + 2 + (node.count != nil ? 2 : 0) + (node.children.isEmpty ? 0 : 5) }
        // Sibling blocks breadth first: the root's, then each node's children in the order
        // the nodes are met, so every child pointer is known before its parent is written.
        var blocks: [[(UInt16, TrieNode)]] = [root.children]
        var next = 0
        while next < blocks.count {
            for (_, node) in blocks[next] where !node.children.isEmpty { blocks.append(node.children) }
            next += 1
        }
        var starts: [Int] = []
        var cursor = 32
        for block in blocks {
            starts.append(cursor)
            cursor += block.reduce(0) { $0 + size($1.1) }
        }
        var startOfChildren: [ObjectIdentifier: Int] = [:]
        var index = 1
        for block in blocks {
            for (_, node) in block where !node.children.isEmpty {
                startOfChildren[ObjectIdentifier(node)] = starts[index]
                index += 1
            }
        }
        var bytes = [UInt8](repeating: 0, count: 32)
        bytes.replaceSubrange(0..<4, with: Array("DTRI".utf8))
        bytes[4] = 1
        func le(_ value: Int, _ count: Int) -> [UInt8] { (0..<count).map { UInt8((value >> (8 * $0)) & 0xFF) } }
        for block in blocks {
            for (unit, node) in block {
                var flags: UInt8 = 0
                if node.count != nil { flags |= 0x10 }
                if !node.children.isEmpty { flags |= 0xC0 }
                bytes.append(flags)
                bytes += le(Int(unit), 2)
                if let count = node.count {
                    let stored = Int((65535 * log(1 + count) / log(1 + maxCount)).rounded())
                    bytes += le(stored, 2)
                }
                if let start = startOfChildren[ObjectIdentifier(node)] {
                    bytes.append(UInt8(node.children.count))
                    bytes += le(start, 4)
                }
            }
        }
        bytes.replaceSubrange(16..<20, with: le(Int(maxCount), 4))
        bytes[20] = UInt8(root.children.count)
        let path = NSTemporaryDirectory() + "keytargets-\(UUID().uuidString).dict"
        try Data(bytes).write(to: URL(fileURLWithPath: path))
        addTeardownBlock { try? FileManager.default.removeItem(atPath: path) }
        return path
    }

    private func prior(_ words: [String: Double]) throws -> NextLetterPrior {
        try XCTUnwrap(NextLetterPrior(path: writeTrie(words)))
    }

    private func f(_ text: String) -> [UInt16] { KeyTargetFold.folded(text) }

    // MARK: - Prefix mass

    func testMassSumsTheWordsUnderAPrefix() throws {
        let trie = try prior(["temps": 1000, "tempo": 10, "tes": 100, "ton": 50])
        XCTAssertEqual(trie.mass(f("temp")).value, 1010, accuracy: 1)
        XCTAssertEqual(trie.mass(f("te")).value, 1110, accuracy: 1)
        XCTAssertEqual(trie.mass(f("t")).value, 1160, accuracy: 1, "one letter: the table built at load")
        XCTAssertEqual(trie.mass(f("tx")).value, 0)
        XCTAssertEqual(trie.mass(f("tempsx")).value, 0)
        XCTAssertEqual(trie.mass([]).value, 0)
    }

    func testAccentsAndCaseAreFoldedOnBothSides() throws {
        let trie = try prior(["très": 500, "tres": 0.5, "été": 40])
        XCTAssertEqual(trie.mass(f("tre")).value, 500.5, accuracy: 1, "`tres` typed counts toward `très`")
        XCTAssertEqual(trie.mass(f("TRÈ")).value, 500.5, accuracy: 1)
        XCTAssertEqual(trie.mass(f("et")).value, 40, accuracy: 0.5)
        XCTAssertEqual(trie.mass(f("e")).value, 40, accuracy: 0.5)
        XCTAssertEqual(KeyTargetFold.folded("ÉÀçÜ"), f("eacu"))
        XCTAssertEqual(KeyTargetFold.folded("e\u{301}"), f("e"), "a decomposed accent folds like a precomposed one")
    }

    func testAMissingOrForeignFileHasNoPrior() throws {
        XCTAssertNil(NextLetterPrior(path: "/nonexistent/xx_spellcheck.dict"))
        let path = NSTemporaryDirectory() + "keytargets-\(UUID().uuidString).dict"
        try Data(repeating: 7, count: 64).write(to: URL(fileURLWithPath: path))
        defer { try? FileManager.default.removeItem(atPath: path) }
        XCTAssertNil(NextLetterPrior(path: path), "not a DTRI file")
    }

    /// A child pointer past the end of the file reads as no word, never past the map.
    func testADamagedTrieReadsAsEmptyInsteadOfReadingPastTheMap() throws {
        let path = try writeTrie(["ab": 10, "ac": 5])
        var bytes = try [UInt8](Data(contentsOf: URL(fileURLWithPath: path)))
        // The root "a" has children: point them far away.
        bytes[32 + 1 + 2 + 1] = 0xFF
        bytes[32 + 1 + 2 + 2] = 0xFF
        bytes[32 + 1 + 2 + 3] = 0x7F
        try Data(bytes).write(to: URL(fileURLWithPath: path))
        let trie = try XCTUnwrap(NextLetterPrior(path: path))
        XCTAssertEqual(trie.mass(f("ab")).value, 0)
    }

    // MARK: - A row of keys

    /// "o" and "p" side by side, one key unit apart, plus "l" below "o": enough for every
    /// rule. Unit 40 pt, rows 50 pt.
    private let unit: CGFloat = 40
    private let row: CGFloat = 50
    private var targets: [KeyTarget] {
        [
            KeyTarget(letter: "o", centre: CGPoint(x: 100, y: 25), unitWidth: unit, rowHeight: row),
            KeyTarget(letter: "p", centre: CGPoint(x: 140, y: 25), unitWidth: unit, rowHeight: row),
            KeyTarget(letter: "l", centre: CGPoint(x: 120, y: 75), unitWidth: unit, rowHeight: row)
        ]
    }

    private func point(_ keysRightOfO: CGFloat) -> CGPoint { CGPoint(x: 100 + keysRightOfO * unit, y: 25) }

    // MARK: - Guardrails

    /// A tap within 0.25 key of the centre of the key under it types that key, even when
    /// every word continues with the other letter.
    func testATapNearACentreAlwaysTypesThatKey() throws {
        let model = KeyTargetModel(prior: try prior(["temps": 1_000_000, "tempo": 0.001]))
        for dx in stride(from: -0.25, through: 0.25, by: 0.05) {
            for dy in stride(from: -0.25, through: 0.25, by: 0.05) {
                let tap = CGPoint(x: 100 + CGFloat(dx) * unit, y: 25 + CGFloat(dy) * row)
                let pick = model.pick(tap, plain: 0, targets: targets, prefix: { self.f("tem") })
                XCTAssertEqual(pick.index, 0, "dx \(dx) dy \(dy)")
                XCTAssertFalse(pick.consulted, "inside the core the language is not even read")
            }
        }
    }

    func testTheCoreDoesNotReadTheHostText() throws {
        let model = KeyTargetModel(prior: try prior(["temps": 10]))
        _ = model.pick(point(0.1), plain: 0, targets: targets, prefix: {
            XCTFail("the prefix was read for a tap inside the core")
            return []
        })
    }

    /// The boundary between "o" and "p" sits at 0.5 with no language. With every word
    /// continuing in "p" it moves toward "o", and the other way round, by at most 0.15 key
    /// width in either direction.
    func testNoBoundaryMovesMoreThanTheBound() throws {
        let bound = KeyTargetModel.Parameters.shipped.maxBoundaryShift
        XCTAssertEqual(bound, 0.15, accuracy: 0.001)
        for (words, towardP) in [(["temps": 1e9], true), (["temos": 1e9], false)] {
            let model = KeyTargetModel(prior: try prior(words))
            var boundary: Double?
            var previous: Int?
            for step in 0...1000 {
                let x = Double(step) / 1000
                let plain = x < 0.5 ? 0 : 1
                let pick = model.pick(point(CGFloat(x)), plain: plain, targets: targets, prefix: { self.f("tem") })
                if let previous, previous != pick.index { boundary = x }
                previous = pick.index
            }
            let found = try XCTUnwrap(boundary)
            XCTAssertEqual(abs(found - 0.5), bound, accuracy: 0.002, "\(words)")
            XCTAssertEqual(found < 0.5, towardP, "the favoured key grows")
        }
    }

    func testABoundaryTapGoesToTheLetterTheWordNeeds() throws {
        let model = KeyTargetModel(prior: try prior(["temps": 1000, "temoin": 1]))
        // 0.55 key right of "o": today's hit test types "p"... and so does the model.
        XCTAssertEqual(model.pick(point(0.55), plain: 1, targets: targets, prefix: { self.f("tem") }).index, 1)
        // 0.45: today "o", the model "p", the word needs it.
        let pick = model.pick(point(0.45), plain: 0, targets: targets, prefix: { self.f("tem") })
        XCTAssertEqual(pick.index, 1)
        XCTAssertTrue(pick.consulted)
        // Past the bound, the touch wins whatever the word.
        XCTAssertEqual(model.pick(point(0.30), plain: 0, targets: targets, prefix: { self.f("tem") }).index, 0)
    }

    /// A prefix no dictionary word continues: no language at all, the nearest centre.
    func testWithNoMassTheNearestCentreTypes() throws {
        let model = KeyTargetModel(prior: try prior(["abc": 10]))
        XCTAssertEqual(model.pick(point(0.45), plain: 0, targets: targets, prefix: { self.f("zzz") }).index, 0)
        XCTAssertEqual(model.pick(point(0.55), plain: 1, targets: targets, prefix: { self.f("zzz") }).index, 1)
    }

    /// A tap in a gap (no cell under it, a band #954 measured) still types a letter.
    func testATapInAGapTypesTheNearestLikelyLetter() throws {
        let model = KeyTargetModel(prior: try prior(["temps": 1000]))
        let pick = model.pick(point(0.5), plain: nil, targets: targets, prefix: { self.f("tem") })
        XCTAssertEqual(pick.index, 1)
        let far = model.pick(CGPoint(x: 900, y: 25), plain: nil, targets: targets, prefix: { [] })
        XCTAssertNil(far.index, "no letter key within reach: nothing, as today")
    }

    func testShiftedLabelsAndAccentedLettersAreFoldedKeys() {
        XCTAssertEqual(KeyTarget(letter: "P", centre: .zero, unitWidth: 1, rowHeight: 1).letter, f("p").first)
        XCTAssertEqual(KeyTarget(letter: "Ü", centre: .zero, unitWidth: 1, rowHeight: 1).letter, f("u").first)
        XCTAssertTrue(KeyTarget.isLetter("ü", alternate: nil))
        XCTAssertFalse(KeyTarget.isLetter("'", alternate: "accent"), "the AZERTY accent key keeps today's behaviour")
        XCTAssertFalse(KeyTarget.isLetter("é", alternate: "accent"))
        XCTAssertFalse(KeyTarget.isLetter("1", alternate: nil))
        XCTAssertFalse(KeyTarget.isLetter("ab", alternate: nil))
    }

    // MARK: - Review of #1199

    /// The capital sharp S a shifted long press types folds like `ß`: `STRAẞ` reads the
    /// German trie's `straße`.
    func testCapitalSharpSFoldsToSharpS() throws {
        XCTAssertEqual(KeyTargetFold.fold(0x1E9E), 0x00DF)
        XCTAssertEqual(KeyTargetFold.folded("STRAẞ"), f("straß"))
        let trie = try prior(["straße": 100, "strand": 10])
        XCTAssertEqual(trie.mass(f("STRAẞ")).value, 100, accuracy: 1)
        XCTAssertEqual(trie.mass(f("STRAẞ")), trie.mass(f("straß")))
    }

    /// A touch that goes down on a key that is not a letter (space) still forgets the word
    /// the touch before it read: its slide onto a letter border reads the text as it is now.
    func testANewTouchOnANonLetterKeyForgetsThePreviousWord() throws {
        let model = KeyTargetModel(prior: try prior(["temps": 1000, "tempo": 10]))
        var touch = KeyTargetTouch(model: model)
        var reads = 0
        var text = "tem"
        let context = { () -> String? in reads += 1; return text }
        // A letter touch on the o|p border reads `tem`.
        _ = touch.resolve(point: point(0.45), plain: .letter(0), targets: targets, newTouch: true, contextBefore: context)
        XCTAssertEqual(touch.prefix, f("tem"))
        XCTAssertEqual(reads, 1)
        // `p` went in; the next finger goes down on space, which the model never sees.
        text = "temp"
        let space = touch.resolve(point: CGPoint(x: 120, y: 175), plain: .other, targets: targets,
                                  newTouch: true, contextBefore: context)
        XCTAssertEqual(space.hit, .other)
        XCTAssertNil(touch.prefix, "the new touch forgot `tem`")
        // It slides onto the o|p border: the word is read again, as it is now.
        _ = touch.resolve(point: point(0.45), plain: .letter(0), targets: targets, newTouch: false, contextBefore: context)
        XCTAssertEqual(touch.prefix, f("temp"))
        XCTAssertEqual(reads, 2)
        // A further move of the same finger reuses it.
        _ = touch.resolve(point: point(0.44), plain: .letter(0), targets: targets, newTouch: false, contextBefore: context)
        XCTAssertEqual(reads, 2)
    }

    /// A load the switch overtook completes as stale: turning the feature off, or a newer
    /// request, invalidates every earlier ticket.
    func testTheLoadGateTurnsAwayALoadTheSwitchOvertook() {
        var gate = KeyTargetLoadGate()
        let first = gate.begin()
        XCTAssertTrue(gate.isCurrent(first))
        gate.cancel()
        XCTAssertFalse(gate.isCurrent(first), "switched off while loading: nothing installed")
        let second = gate.begin()
        let third = gate.begin()
        XCTAssertFalse(gate.isCurrent(second), "a newer request replaces it")
        XCTAssertTrue(gate.isCurrent(third))
    }

    /// The targets are rebuilt when the keycaps move at the same size, page and rows (a key
    /// plane switch), and reused when nothing they were built from changed.
    func testTheTargetCacheRebuildsWhenTheKeyPlaneChanges() {
        typealias Cache = KeyTargetCache<String, Int>
        var cache = Cache()
        var builds = 0
        let build = { () -> Int? in builds += 1; return builds }
        let size = CGSize(width: 402, height: 216)
        let caps = [[CGRect(x: 6.5, y: 8, width: 33.5, height: 43)]]
        let moved = [[CGRect(x: 7, y: 8, width: 32, height: 43)]]
        XCTAssertEqual(cache.value(for: .init(size: size, page: "normal", rows: 4, keycaps: caps), build: build), 1)
        XCTAssertEqual(cache.value(for: .init(size: size, page: "normal", rows: 4, keycaps: caps), build: build), 1, "reused")
        XCTAssertEqual(cache.value(for: .init(size: size, page: "normal", rows: 4, keycaps: moved), build: build), 2,
                       "same size, page and rows, keycaps moved: rebuilt")
        XCTAssertEqual(cache.value(for: .init(size: size, page: "normal", rows: 4, keycaps: nil), build: build), 3)
        cache.clear()
        XCTAssertEqual(cache.value(for: .init(size: size, page: "normal", rows: 4, keycaps: nil), build: build), 4)
        XCTAssertNil(cache.value(for: .init(size: size, page: "symbols", rows: 4, keycaps: nil), build: { nil }))
        XCTAssertEqual(cache.value(for: .init(size: size, page: "symbols", rows: 4, keycaps: nil), build: build), 5,
                       "nothing kept from a build that gave nothing")
    }

    // MARK: - The word being typed

    func testThePrefixIsTheWordAtTheEndOfTheText() {
        XCTAssertEqual(KeyTargetModel.prefix(before: "le tem"), f("tem"))
        XCTAssertEqual(KeyTargetModel.prefix(before: "Tem"), f("tem"))
        XCTAssertEqual(KeyTargetModel.prefix(before: "c'est trè"), f("tre"))
        XCTAssertEqual(KeyTargetModel.prefix(before: "j'"), [], "after an apostrophe a new word starts")
        XCTAssertEqual(KeyTargetModel.prefix(before: "l'ami"), f("ami"))
        XCTAssertEqual(KeyTargetModel.prefix(before: "peut-ê"), f("e"))
        XCTAssertEqual(KeyTargetModel.prefix(before: "hello "), [])
        XCTAssertEqual(KeyTargetModel.prefix(before: "fin."), [])
        XCTAssertEqual(KeyTargetModel.prefix(before: ""), [])
        XCTAssertEqual(KeyTargetModel.prefix(before: nil), [])
        let long = String(repeating: "a", count: 100)
        XCTAssertEqual(KeyTargetModel.prefix(before: long).count, KeyTargetModel.maxPrefixLength + 1)
    }

    // MARK: - Off is today's hit test

    /// No model (switch off, no dictionary for the language, a page without letters): the
    /// answer is today's, whatever was under the finger, and the text is never read.
    func testWithoutAModelTheHitIsTodays() {
        for plain in [KeyTargetModel.Hit.none, .letter(0), .letter(1), .other] {
            let result = KeyTargetModel.resolve(nil, point: point(0.45), plain: plain, targets: targets, prefix: {
                XCTFail("read the text with no model")
                return []
            })
            XCTAssertEqual(result.hit, plain)
            XCTAssertNil(result.pick)
        }
    }

    /// Space, shift, delete, the accent key: never redistributed, even with the model on.
    func testAKeyThatIsNotALetterKeepsTodaysAnswer() throws {
        let model = KeyTargetModel(prior: try prior(["temps": 1000]))
        let result = KeyTargetModel.resolve(model, point: point(0.45), plain: .other, targets: targets, prefix: { self.f("tem") })
        XCTAssertEqual(result.hit, .other)
        XCTAssertNil(result.pick)
        let changed = KeyTargetModel.resolve(model, point: point(0.45), plain: .letter(0), targets: targets, prefix: { self.f("tem") })
        XCTAssertEqual(changed.hit, .letter(1))
    }

    // MARK: - The shipped dictionaries

    private func shippedDictionary(_ language: String) -> String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/\(language)_spellcheck.dict").path
    }

    /// Every keyboard language ships a trie the prior reads; a language code without one
    /// has no prior, so the keyboard keeps today's hit test for it.
    func testEveryKeyboardLanguageHasAPriorAndOthersFallBack() throws {
        for language in SupportedLanguage.allCases {
            let trie = try XCTUnwrap(NextLetterPrior(path: shippedDictionary(language.rawValue)), language.rawValue)
            XCTAssertGreaterThan(trie.mass(f("e")).value, 0, language.rawValue)
        }
        XCTAssertNil(NextLetterPrior(path: shippedDictionary("it")))
    }

    /// The case from the issue: after `t-e-m`, `p` is far likelier than `o` (French), and
    /// after `th`, `e` than `w` (English).
    func testTheShippedTriesFavourTheNextLetterOfRealWords() throws {
        let fr = try XCTUnwrap(NextLetterPrior(path: shippedDictionary("fr")))
        XCTAssertGreaterThan(fr.mass(f("temp")).value, 10 * fr.mass(f("temo")).value)
        let en = try XCTUnwrap(NextLetterPrior(path: shippedDictionary("en")))
        XCTAssertGreaterThan(en.mass(f("the")).value, 10 * en.mass(f("thw")).value)
        XCTAssertEqual(fr.mass(f("te")).visited, 0, "two letters: the table built at load")
        let three = fr.mass(f("tem")).visited
        XCTAssertGreaterThan(three, 0)
        XCTAssertLessThan(three, 5_000, "three letters walk their subtree, bounded")
    }

    /// The one- and two-letter tables give, bit for bit, what walking the trie gives: the
    /// keyboard types the same letters with them as without (the bench checks it too).
    func testTheLoadTimeTablesEqualAWalk() throws {
        for language in SupportedLanguage.allCases {
            let trie = try XCTUnwrap(NextLetterPrior(path: shippedDictionary(language.rawValue)))
            for a in "abcdefghijklmnopqrstuvwxyzäöüñ" {
                XCTAssertEqual(trie.mass(f(String(a))).value, trie.walk(f(String(a))).value, "\(language) \(a)")
                for b in "aeiourstnlm" {
                    let prefix = f(String([a, b]))
                    XCTAssertEqual(trie.mass(prefix).value, trie.walk(prefix).value, "\(language) \(a)\(b)")
                }
            }
        }
        let synthetic = try prior(["temps": 1000, "tempo": 10, "été": 40, "ete": 2, "x": 3])
        for prefix in ["t", "te", "e", "et", "x", "xa"] {
            XCTAssertEqual(synthetic.mass(f(prefix)).value, synthetic.walk(f(prefix)).value, prefix)
        }
    }

    // MARK: - The switch

    /// An Experiments switch (#1203's rule, `ExperimentsMenu.value`): off by default; a Debug
    /// or TestFlight build acts on the stored choice; the App Store build reads the default,
    /// whatever is stored, and writes nothing.
    func testTheSwitchFollowsTheExperimentsMenuRule() throws {
        let suite = "dictus.tests.keyTargets"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        defer { store.removePersistentDomain(forName: suite) }

        XCTAssertEqual(SharedKeys.keyboardKeyTargets, "dictus.keyboard.keyTargets")
        XCTAssertFalse(KeyboardFeatureSettings.Defaults.keyTargets)
        let debug = KeyboardFeatureSettings(store: store, channel: .testBuild, configuration: .debug)
        let testFlight = KeyboardFeatureSettings(store: store, channel: .testBuild, configuration: .release)
        let appStore = KeyboardFeatureSettings(store: store, channel: .appStore, configuration: .release)
        for settings in [debug, testFlight, appStore] {
            XCTAssertFalse(settings.isKeyTargetsEffective, "off by default")
        }
        XCTAssertNil(store.object(forKey: SharedKeys.keyboardKeyTargets), "reading the default stores nothing")

        debug.keyTargets = true
        XCTAssertTrue(debug.isKeyTargetsEffective, "Debug: the stored choice")
        XCTAssertTrue(testFlight.isKeyTargetsEffective, "TestFlight: the stored choice")
        XCTAssertFalse(appStore.isKeyTargetsEffective, "App Store: the default, whatever is stored")
        XCTAssertEqual(store.object(forKey: SharedKeys.keyboardKeyTargets) as? Bool, true, "the choice is kept, not reset")
    }

    /// The keyboard reads the channel the app recorded: nothing recorded reads as the App
    /// Store, so the switch is at its default there.
    func testTheKeyboardWithNoRecordedChannelReadsTheDefault() throws {
        let suite = "dictus.tests.keyTargets.keyboard"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        defer { store.removePersistentDomain(forName: suite) }
        store.set(true, forKey: SharedKeys.keyboardKeyTargets)
        XCTAssertFalse(KeyboardFeatureSettings.forKeyboard(store: store).isKeyTargetsEffective)
    }
}
