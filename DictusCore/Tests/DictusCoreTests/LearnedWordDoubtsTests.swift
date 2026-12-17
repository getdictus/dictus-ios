// DictusCore/Tests/DictusCoreTests/LearnedWordDoubtsTests.swift
// A typo learned by repetition is offered its correction again (#1297).
import XCTest
@testable import DictusCore

/// WHY a small lexicon written here, then the shipped lists: the behaviour (offered, never
/// applied, forgotten on the second pick, protected otherwise) is shown by a few words,
/// while the shipped lists are what say the keyboard's reading of the rule is exactly the
/// screen's (#820), and what it costs.
final class LearnedWordDoubtsTests: XCTestCase {

    override func setUp() {
        super.setUp()
        clearStore()
    }

    override func tearDown() {
        clearStore()
        super.tearDown()
    }

    private func clearStore() {
        UserDictionary.shared.resetAll()
        let defaults = AppGroup.defaults
        defaults.removeObject(forKey: UserDictionary.prunedTrieDuplicatesKey)
        defaults.removeObject(forKey: UserDictionary.originKey)
        defaults.removeObject(forKey: UserDictionary.correctionPicksKey)
        UserDictionary.shared.reload()
    }

    private var store: UserDictionary { .shared }

    private func learnByRepetition(_ word: String) {
        for _ in 0..<UserDictionary.repetitionThreshold { store.recordUsage(word) }
    }

    /// The keyboard language's common words, most common first.
    private static let common: [(String, Int)] = [
        ("bonjour", 41_413), ("pourquoi", 30_000), ("maintenant", 28_000), ("marche", 12_581),
        ("trace", 3_223), ("manche", 1_770), ("rayon", 1_500)
    ]

    /// `{"word": count}`, the shape of the shipped `<language>_frequency.json` files.
    private static func list(_ words: [String]) -> Data {
        let body = words.enumerated().map { "\"\($0.element)\":\(1_000 - $0.offset)" }.joined(separator: ",")
        return Data("{\(body)}".utf8)
    }

    /// Four lists, as shipped: the keyboard language's, and three others.
    private static let lists: [Data] = [
        list(common.map { $0.0 } + ["vraiment"]),
        list(["hello", "grace", "because"]),
        list(["hola", "porque"]),
        list(["hallo", "warum"])
    ]

    private func makeDoubts() -> LearnedWordDoubts {
        let doubts = LearnedWordDoubts(dictionary: .shared, shippedLists: { Self.lists })
        doubts.prepare(language: "fr") { Self.common }
        doubts.waitUntilIdle()
        return doubts
    }

    // MARK: - Offered, never applied

    func testARepeatedWordNearACommonWordIsOfferedItsCorrectionAndNeverGivenIt() {
        learnByRepetition("bonjuor")
        let doubts = makeDoubts()

        XCTAssertEqual(doubts.nearWord(for: "bonjuor"), "bonjour")
        let proposal = doubts.proposal(forLearned: "bonjuor")
        XCTAssertEqual(proposal, .suggest(["bonjour"]))
        XCTAssertNil(proposal?.autocorrection, "the space bar applies nothing")
        XCTAssertEqual(proposal?.suggestionRow(typedWord: "bonjuor"), ["bonjuor", "bonjour"])
        XCTAssertTrue(store.isLearned("bonjuor"), "offering the correction forgets nothing")
    }

    /// A word learned during the session is checked off the caller's thread: the first
    /// question keeps the word, the answer comes once the check ran.
    func testAWordLearnedDuringTheSessionIsCheckedWithoutWaitingForIt() {
        let doubts = makeDoubts()
        learnByRepetition("pourquio")

        XCTAssertNil(doubts.nearWord(for: "pourquio"), "not checked yet: protected meanwhile")
        doubts.waitUntilIdle()
        XCTAssertEqual(doubts.nearWord(for: "pourquio"), "pourquoi")
    }

    // MARK: - Picking the correction

    func testPickingTheCorrectionTwiceForgetsTheWordSoTheCorrectorTakesItAgain() {
        learnByRepetition("bonjuor")
        let doubts = makeDoubts()

        XCTAssertFalse(doubts.correctionPicked(typed: "bonjuor", picked: "bonjour"))
        XCTAssertTrue(store.isLearned("bonjuor"))
        XCTAssertEqual(doubts.nearWord(for: "bonjuor"), "bonjour", "still offered after one pick")

        XCTAssertTrue(doubts.correctionPicked(typed: "Bonjuor", picked: "Bonjour"))

        // No longer learned, so `checkWord` no longer stops at it: the ordinary corrector
        // decides the word again, and the space bar corrects it as it did before.
        XCTAssertFalse(store.isLearned("bonjuor"))
        XCTAssertNil(doubts.proposal(forLearned: "bonjuor"))
    }

    func testPickingTheCorrectionOnceKeepsTheWord() {
        learnByRepetition("bonjuor")
        let doubts = makeDoubts()

        XCTAssertFalse(doubts.correctionPicked(typed: "bonjuor", picked: "bonjour"))

        XCTAssertTrue(store.isLearned("bonjuor"))
        XCTAssertEqual(store.correctionPicks(of: "bonjuor"), 1)
    }

    func testPickingAnotherWordIsNotPickingTheCorrection() {
        learnByRepetition("bonjuor")
        let doubts = makeDoubts()

        XCTAssertFalse(doubts.correctionPicked(typed: "bonjuor", picked: "bonsoir"))
        XCTAssertFalse(doubts.correctionPicked(typed: "kubernetes", picked: "bonjour"))

        XCTAssertEqual(store.correctionPicks(of: "bonjuor"), 0)
    }

    func testTheLearnedPartOfAWordIsTheOneAfterItsApostrophe() {
        XCTAssertEqual(LearnedWordDoubts.learnedKey(of: "L'Bonjuor"), "bonjuor")
        XCTAssertEqual(LearnedWordDoubts.learnedKey(of: "Bonjuor"), "bonjuor")
    }

    // MARK: - Protected words

    func testAWordKeptWithUndoOrTappedInTheBarIsNotQuestioned() {
        store.learn("bonjuor")
        let doubts = makeDoubts()

        XCTAssertNil(doubts.nearWord(for: "bonjuor"))
        XCTAssertFalse(doubts.correctionPicked(typed: "bonjuor", picked: "bonjour"))
    }

    func testAnExplicitChoiceAfterRepetitionEndsTheQuestionAtOnce() {
        learnByRepetition("bonjuor")
        let doubts = makeDoubts()
        XCTAssertEqual(doubts.nearWord(for: "bonjuor"), "bonjour")

        store.learn("bonjuor")

        XCTAssertNil(doubts.nearWord(for: "bonjuor"), "no wait: the store answers first")
    }

    func testAWordTypedAgainAfterARefusalIsNotQuestioned() {
        store.recordUsage("bonjuor")
        store.noteInsistence(on: "bonjuor", .keepInsisted(countUsage: true))
        let doubts = makeDoubts()

        XCTAssertNil(doubts.nearWord(for: "bonjuor"))
    }

    func testAWordLearnedBeforeOriginsWereKeptIsNotQuestioned() {
        AppGroup.defaults.set(["bonjuor": 4], forKey: UserDictionary.storageKey)
        store.reload()
        let doubts = makeDoubts()

        XCTAssertNil(doubts.nearWord(for: "bonjuor"))
    }

    func testARepeatedWordFarFromEveryCommonWordIsLeftAlone() {
        learnByRepetition("kubernetes")
        let doubts = makeDoubts()

        XCTAssertNil(doubts.nearWord(for: "kubernetes"))
        XCTAssertNil(doubts.proposal(forLearned: "kubernetes"))
        XCTAssertEqual(store.allLearnedWords, ["kubernetes": 2], "nothing changed")
    }

    /// « grace » is one change from « trace », and English knows it: a word of another
    /// language the user types is not a typo.
    func testARepeatedWordAShippedListKnowsIsLeftAlone() {
        learnByRepetition("grace")
        let doubts = makeDoubts()

        XCTAssertNil(doubts.nearWord(for: "grace"))
    }

    func testANameWithACapitalPastItsFirstLetterIsLeftAlone() {
        learnByRepetition("BonJuor")
        let doubts = makeDoubts()

        XCTAssertNil(doubts.nearWord(for: "bonjuor"))
    }

    func testAShortWordIsLeftAlone() {
        learnByRepetition("tace")
        let doubts = makeDoubts()

        XCTAssertNil(doubts.nearWord(for: "tace"))
    }

    func testAnotherKeyboardLanguageChecksAgainstItsOwnCommonWords() {
        learnByRepetition("bonjuor")
        let doubts = makeDoubts()
        XCTAssertEqual(doubts.nearWord(for: "bonjuor"), "bonjour")

        doubts.prepare(language: "en") { [("hello", 9_000), ("because", 8_000)] }
        doubts.waitUntilIdle()

        XCTAssertNil(doubts.nearWord(for: "bonjuor"))
    }

    // MARK: - The keyboard reads the screen's rule (#820) exactly

    func testTheKeyScanReadsTheSameWordsAsJSONSerialization() throws {
        for language in Self.languages {
            let data = try Self.shippedFile(language)
            var scanned: [String] = []
            LearnedWordReview.forEachKey(in: data) { scanned.append($0) }
            let parsed = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Int])
            XCTAssertEqual(scanned.count, parsed.count, language)
            XCTAssertEqual(Set(scanned), Set(parsed.keys), language)
        }
    }

    /// The keyboard keeps the 10,000 most common words of its language
    /// (`FrequencyDictionary`); the rule's 5,000 are all among them, so the keyboard
    /// reuses them instead of reading the list a second time.
    func testTheKeyboardsWordListGivesTheScreensCommonWords() throws {
        for language in Self.languages {
            let data = try Self.shippedFile(language)
            var keyboard = FrequencyDictionary()
            keyboard.load(from: data)
            let parsed = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Int])

            let fromKeyboard = LearnedWordReview.Lexicon(commonWords: keyboard.entries, knownWords: [])
            let fromFile = LearnedWordReview.Lexicon(commonWords: parsed.map { ($0.key, $0.value) }, knownWords: [])

            XCTAssertEqual(Self.words(of: fromKeyboard), Self.words(of: fromFile), language)
        }
    }

    /// The screen's own test words (`LearnedWordReviewTests`), learned by repetition: the
    /// keyboard doubts exactly the words the screen flags, near the same word.
    func testOnTheShippedListsTheKeyboardDoubtsExactlyWhatTheScreenFlags() throws {
        let typed = ["Maeche", "vraimant", "pourquio", "boujour", "mainetant", "aujourdui", "troce",
                     "grokbot", "dictus", "kubernetes", "chatgpt", "testflight", "figma", "cringe", "chelou",
                     "daronne", "maëlle", "kylian", "mdr", "askip", "XCode", "WisprFlow", "SNCF", "Rayan",
                     "because", "porque", "warum"]
        for word in typed { learnByRepetition(word) }
        let files = try Self.languages.map(Self.shippedFile)
        var french = FrequencyDictionary()
        french.load(from: try Self.shippedFile("fr"))
        let commonWords = french.entries

        let doubts = LearnedWordDoubts(dictionary: .shared, shippedLists: { files })
        doubts.prepare(language: "fr") { commonWords }
        doubts.waitUntilIdle()

        let screen = LearnedWordReview.entries(
            learned: store.allLearnedWords,
            casing: { self.store.casing(of: $0) },
            lexicon: try XCTUnwrap(LearnedWordReview.Lexicon(frequencyFiles: files,
                                                             activeLanguageFile: try Self.shippedFile("fr")))
        )
        XCTAssertEqual(screen.count, typed.count)
        for entry in screen {
            XCTAssertEqual(doubts.nearWord(for: entry.word), entry.nearWord, entry.word)
        }
        XCTAssertEqual(doubts.nearWord(for: "maeche"), "marche")
        XCTAssertEqual(doubts.nearWord(for: "rayan"), "rayon")
        XCTAssertNil(doubts.nearWord(for: "because"))
    }

    // MARK: - What it costs the keyboard

    /// A full store (1,000 words learned by repetition, two of them typos) checked against
    /// the shipped lists, as the keyboard does at its first appearance. Prints the delay
    /// and the memory, peak and after; asserts only that the check answers.
    ///
    /// Run alone for a clean peak: `swift test --filter LearnedWordDoubtsTests/testTheKeyboardsCostIsMeasured`.
    func testTheKeyboardsCostIsMeasured() throws {
        for index in 0..<998 { learnByRepetition("grokword\(index)") }
        learnByRepetition("maeche")
        learnByRepetition("boujour")
        let files = try Self.languages.map(Self.shippedFile)
        var french = FrequencyDictionary()
        french.load(from: try Self.shippedFile("fr"))
        let commonWords = french.entries

        let sampler = PeakSampler()
        let before = MemoryFootprint.residentKB()
        sampler.start()
        let start = CFAbsoluteTimeGetCurrent()
        let doubts = LearnedWordDoubts(dictionary: .shared, shippedLists: { files })
        doubts.prepare(language: "fr") { commonWords }
        doubts.waitUntilIdle()
        let elapsed = CFAbsoluteTimeGetCurrent() - start
        let peak = sampler.stop()
        let after = MemoryFootprint.residentKB()

        print("MEASURE learned-word doubts: 1000 words checked in \(String(format: "%.3f", elapsed)) s, "
              + "footprint before \(before) KB, peak +\(peak - before) KB, after +\(after - before) KB")

        let lookups = CFAbsoluteTimeGetCurrent()
        for _ in 0..<10_000 { _ = doubts.nearWord(for: "maeche") }
        print("MEASURE learned-word doubts: one lookup in "
              + "\(String(format: "%.2f", (CFAbsoluteTimeGetCurrent() - lookups) / 10_000 * 1_000_000)) µs")

        XCTAssertEqual(doubts.nearWord(for: "maeche"), "marche")
        XCTAssertEqual(doubts.nearWord(for: "boujour"), "bonjour")
        XCTAssertNil(doubts.nearWord(for: "grokword1"))
        withExtendedLifetime(doubts) {}
    }

    // MARK: - Helpers

    private static let languages = ["fr", "en", "es", "de"]

    private static func shippedFile(_ language: String) throws -> Data {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // DictusCoreTests/
            .deletingLastPathComponent()   // Tests/
            .deletingLastPathComponent()   // DictusCore/
            .deletingLastPathComponent()   // repo root
            .appendingPathComponent("DictusKeyboard/Resources")
        return try Data(contentsOf: resources.appendingPathComponent("\(language)_frequency.json"))
    }

    /// The common words a lexicon compares against, by length.
    private static func words(of lexicon: LearnedWordReview.Lexicon) -> [Int: Set<String>] {
        lexicon.candidatesByLength.mapValues { Set($0.map(\.word)) }
    }
}

/// The highest footprint seen while it runs, read every millisecond on a thread of its own.
private final class PeakSampler: @unchecked Sendable {
    private let lock = NSLock()
    private var peak = 0
    private var running = false

    func start() {
        lock.lock()
        running = true
        peak = MemoryFootprint.residentKB()
        lock.unlock()
        Thread.detachNewThread { [self] in
            while true {
                let current = MemoryFootprint.residentKB()
                lock.lock()
                peak = max(peak, current)
                let keepGoing = running
                lock.unlock()
                guard keepGoing else { return }
                usleep(1_000)
            }
        }
    }

    func stop() -> Int {
        lock.lock()
        running = false
        let result = max(peak, MemoryFootprint.residentKB())
        lock.unlock()
        return result
    }
}
