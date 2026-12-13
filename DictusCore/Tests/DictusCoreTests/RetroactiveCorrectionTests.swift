// DictusCore/Tests/DictusCoreTests/RetroactiveCorrectionTests.swift
// The next word corrects the word before it (#980).

import XCTest
@testable import DictusCore

final class RetroactiveCorrectionTests: XCTestCase {

    private let rules = frenchProfile.retroactiveHomographs

    /// The document as the keyboard sees it: what the mirror reports is what it holds.
    private final class Document: TextDocumentEditing {
        var text: String
        private(set) var edits = 0
        init(_ text: String) { self.text = text }
        var contextBeforeInput: String? { text.isEmpty ? nil : text }
        func deleteBackward() {
            edits += 1
            if !text.isEmpty { text.removeLast() }
        }
        func insertText(_ inserted: String) {
            edits += 1
            text += inserted
        }
    }

    /// `sentence` typed word by word, a space after each, the last word left before the caret
    /// uncommitted: what the keyboard holds when the space after the last word is pressed.
    /// The word before it was committed as typed, unless `written` says otherwise.
    private func typing(_ sentence: String, written: String? = nil)
        -> (context: String, word: String, previous: RetroactiveCorrection.CommittedWord) {
        var words = sentence.components(separatedBy: " ")
        let word = words.removeLast()
        let typed = words.removeLast()
        let head = words.isEmpty ? "" : words.joined(separator: " ") + " "
        let anchor = head + (written ?? typed) + " "
        return (anchor + word, word,
                RetroactiveCorrection.CommittedWord(anchor: anchor, typed: typed, written: written ?? typed))
    }

    private func revised(_ sentence: String, written: String? = nil) -> String? {
        let t = typing(sentence, written: written)
        return RetroactiveCorrection.revision(context: t.context, word: t.word, previous: t.previous, rules: rules)?
            .replacement
    }

    // MARK: - Each pair

    func testAccentFromAnInfinitive() {
        XCTAssertEqual(revised("une machine a laver"), "\u{00E0} laver")
        XCTAssertEqual(revised("un fer a repasser"), "\u{00E0} repasser")
        XCTAssertEqual(revised("quelque chose a manger"), "\u{00E0} manger")
    }

    func testAccentFromASetPhrase() {
        XCTAssertEqual(revised("je suis venu a pied"), "\u{00E0} pied")
        XCTAssertEqual(revised("le train arrive a l'heure"), "\u{00E0} l'heure")
    }

    func testTakesBackItsOwnAccentBeforeAParticiple() {
        XCTAssertEqual(revised("la boulangerie a ferm\u{00E9}", written: "\u{00E0}"), "a ferm\u{00E9}")
        XCTAssertEqual(revised("ce qui est arriv\u{00E9} a \u{00E9}t\u{00E9}", written: "\u{00E0}"), "a \u{00E9}t\u{00E9}")
        // A capital the keyboard wrote at a sentence's start comes back with it.
        XCTAssertEqual(revised("A \u{00E9}t\u{00E9}", written: "\u{00C0}"), "A \u{00E9}t\u{00E9}")
    }

    func testMaBecomesMA() {
        XCTAssertEqual(revised("il ma dit"), "m'a dit")
        XCTAssertNil(revised("Ma dit"), "no subject: not at a sentence's start")
        // A name is a subject here too: `Marie ma dit` is `m'a`.
        XCTAssertEqual(revised("hier Marie ma dit"), "m'a dit")
    }

    func testSaBecomesCa() {
        XCTAssertEqual(revised("bon sa va"), "\u{00E7}a va")
        // A sentence's first word, its capital kept.
        XCTAssertEqual(revised("Sa va"), "\u{00C7}a va")
        XCTAssertEqual(revised("merci. Sa va"), "\u{00C7}a va")
    }

    func testOuBecomesOu() {
        XCTAssertEqual(revised("dis moi ou est"), "o\u{00F9} est")
        XCTAssertEqual(revised("Ou est"), "O\u{00F9} est")
        // A capital inside a sentence is a name or an initial.
        XCTAssertNil(revised("dis moi Ou est"))
    }

    func testLaBecomesLa() {
        XCTAssertEqual(revised("je suis la ce"), "l\u{00E0} ce")
        XCTAssertEqual(revised("il est la maintenant"), "l\u{00E0} maintenant")
    }

    func testEtBecomesEstAfterASubjectPronoun() {
        XCTAssertEqual(revised("il et parti"), "est parti")
        XCTAssertEqual(revised("venu et parti"), nil, "the conjunction stays")
        XCTAssertEqual(revised("le chat et parti"), nil)
    }

    func testSonBecomesSontAfterIls() {
        XCTAssertEqual(revised("ils son partis"), "sont partis")
        XCTAssertEqual(revised("le chien et son partis"), nil)
    }

    // MARK: - What it leaves alone

    func testTheVerbStaysWhenTheWordsBeforeProveIt() {
        XCTAssertNil(revised("il a manger"), "a subject: `il a mangé` typed badly, not `à`")
        XCTAssertNil(revised("ce que tu as fait a laver"), "a clause opener")
        XCTAssertNil(revised("Thomas a laver"), "a name opening the sentence")
        XCTAssertNil(revised("Pierre a manger"), "a name subject, `mangé` typed badly")
        XCTAssertNil(revised("hier Marie a laver"), "a name can be the subject")
        XCTAssertNil(revised("le chien a mang\u{00E9}"), "a participle after the verb")
        XCTAssertNil(revised("le chien a un"), "a word no set holds")
    }

    func testAnAccentTheUserTypedIsTheirs() {
        // Typed `à` on the accent key: not this keyboard's guess, never taken back.
        let t = (context: "la boulangerie \u{00E0} ferm\u{00E9}", word: "ferm\u{00E9}",
                 previous: RetroactiveCorrection.CommittedWord(anchor: "la boulangerie \u{00E0} ",
                                                              typed: "\u{00E0}", written: "\u{00E0}"))
        XCTAssertNil(RetroactiveCorrection.revision(context: t.context, word: t.word, previous: t.previous, rules: rules))
    }

    func testNeverOnTopOfAnotherCorrection() {
        // The space bar wrote something else than `a` for it: nothing to revise.
        XCTAssertNil(revised("une machine a laver", written: "as"))
    }

    func testACapitalInsideASentenceIsLeft() {
        XCTAssertNil(revised("une machine A laver"))
    }

    func testTheAnchorMustHold() {
        let t = typing("une machine a laver")
        // The caret moved, or the host changed the text, since the space after `a`.
        let moved = RetroactiveCorrection.CommittedWord(anchor: "autre chose a ", typed: "a", written: "a")
        XCTAssertNil(RetroactiveCorrection.revision(context: t.context, word: t.word, previous: moved, rules: rules))
        XCTAssertNil(RetroactiveCorrection.revision(context: t.context, word: t.word, previous: nil, rules: rules))
    }

    func testOnlyAcrossOneSpace() {
        let previous = RetroactiveCorrection.CommittedWord(anchor: "une machine a. ", typed: "a", written: "a")
        XCTAssertNil(RetroactiveCorrection.revision(context: "une machine a. laver", word: "laver",
                                                    previous: previous, rules: rules))
        let twoSpaces = RetroactiveCorrection.CommittedWord(anchor: "une machine a  ", typed: "a", written: "a")
        XCTAssertNil(RetroactiveCorrection.revision(context: "une machine a  laver", word: "laver",
                                                    previous: twoSpaces, rules: rules))
    }

    func testOtherLanguagesHaveNoRules() {
        XCTAssertTrue(englishProfile.retroactiveHomographs.isEmpty)
        let t = typing("une machine a laver")
        XCTAssertNil(RetroactiveCorrection.revision(context: t.context, word: t.word, previous: t.previous,
                                                    rules: englishProfile.retroactiveHomographs))
    }

    /// The take-back and the forward rule never read the same next word, so a word cannot be
    /// sent back and forth.
    func testTheSetsAreDisjoint() {
        XCTAssertTrue(FrenchRetroactiveWords.aGraveBefore.isDisjoint(with: FrenchRetroactiveWords.aTypedBefore))
    }

    // MARK: - The counting site

    private func spaceAfter(_ sentence: String, written: String? = nil, memory: AutocorrectRejectionMemory,
                            mirror: MirrorSyncState, spaceChangedText: Bool = false) -> (Document, Bool) {
        let t = typing(sentence, written: written)
        let document = Document(t.context)
        let revision = RetroactiveCountingSite.revise(
            editor: document,
            at: .init(word: t.word, previous: t.previous, rules: rules, changedText: spaceChangedText),
            memory: memory, mirror: mirror
        )
        return (document, revision != nil)
    }

    func testTheSiteRewritesBothWordsAndTheSpace() {
        let (document, changed) = spaceAfter("une machine a laver", memory: AutocorrectRejectionMemory(),
                                             mirror: MirrorSyncState())
        XCTAssertTrue(changed)
        XCTAssertEqual(document.text, "une machine \u{00E0} laver ")
    }

    func testRefusedWhileTheMirrorIsSuspect() {
        let mirror = MirrorSyncState()
        // A backspace the mirror did not follow.
        mirror.observe(before: 20, after: 20, deleted: 1, inserted: 0)
        XCTAssertTrue(mirror.isSuspect)
        let (document, changed) = spaceAfter("une machine a laver", memory: AutocorrectRejectionMemory(), mirror: mirror)
        XCTAssertFalse(changed)
        XCTAssertEqual(document.text, "une machine a laver")
        XCTAssertEqual(document.edits, 0)
    }

    func testRefusedWhileASurplusIsDormant() {
        let mirror = MirrorSyncState()
        mirror.observe(before: 20, after: 20, deleted: 1, inserted: 0)
        // The next space ends suspicion for the current word, and puts the surplus to sleep
        // behind it: exactly where the retroactive edit counts.
        mirror.noteBoundaryInserted(reason: "space", atLength: 21)
        XCTAssertFalse(mirror.isSuspect)
        XCTAssertTrue(mirror.hasDormantSurplus)
        let t = typing("une machine a laver")
        let document = Document(t.context)
        let revision = RetroactiveCorrection.revision(context: t.context, word: t.word, previous: t.previous,
                                                      rules: rules)
        XCTAssertNotNil(revision)
        let outcome = revision.map {
            RetroactiveCountingSite.apply(editor: document, revision: $0, memory: AutocorrectRejectionMemory(),
                                          mirror: mirror)
        }
        XCTAssertEqual(outcome, .refused(reason: RetroactiveCountingSite.dormantReason))
        XCTAssertEqual(document.edits, 0)
    }

    func testAnUndoSticks() {
        let memory = AutocorrectRejectionMemory()
        let mirror = MirrorSyncState()
        let (document, changed) = spaceAfter("une machine a laver", memory: memory, mirror: mirror)
        XCTAssertTrue(changed)
        // The undo chip puts the two words back and tells the memory, at the word before's
        // position, as `KeyboardRootView.performUndo` does.
        memory.correctionUndone(prefix: Substring("une machine "), original: "a laver")
        document.text = "une machine a laver"
        // The user erases `laver` and types it again: the same place, refused.
        let (again, changedAgain) = spaceAfter("une machine a laver", memory: memory, mirror: mirror)
        XCTAssertFalse(changedAgain)
        XCTAssertEqual(again.text, "une machine a laver")
    }

    func testAtMostOneVisibleChangePerSpace() {
        let (document, changed) = spaceAfter("une machine a laver", memory: AutocorrectRejectionMemory(),
                                             mirror: MirrorSyncState(), spaceChangedText: true)
        XCTAssertFalse(changed)
        XCTAssertEqual(document.edits, 0)
    }

    func testRefusedWhenTheLiveTextNoLongerEndsWithTheTwoWords() {
        let t = typing("une machine a laver")
        let document = Document("une machine a lave")
        let revision = RetroactiveCorrection.Revision(span: "a laver", replacement: "\u{00E0} laver",
                                                      original: "a", revised: "\u{00E0}")
        XCTAssertEqual(
            RetroactiveCountingSite.apply(editor: document, revision: revision, memory: AutocorrectRejectionMemory(),
                                          mirror: MirrorSyncState()),
            .refused(reason: "suffix-mismatch")
        )
        XCTAssertEqual(document.edits, 0)
        XCTAssertNotNil(t.previous)
    }

    // MARK: - The switch

    func testTheSwitchIsOffByDefaultOnEveryBuild() throws {
        let suite = "dictus.tests.retroactive"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite)
        defer { store.removePersistentDomain(forName: suite) }
        for channel in [BuildChannel.testBuild, .appStore] {
            for configuration in [BuildConfiguration.debug, .release] {
                let settings = KeyboardFeatureSettings(store: store, channel: channel, configuration: configuration)
                XCTAssertFalse(settings.isRetroactiveCorrectionEffective, "\(channel) \(configuration)")
            }
        }
        // Turned on: it acts in a test build, and the App Store build reads the default
        // whatever is stored (#1203).
        KeyboardFeatureSettings(store: store).retroactiveCorrection = true
        for channel in [BuildChannel.testBuild, .appStore] {
            for configuration in [BuildConfiguration.debug, .release] {
                let settings = KeyboardFeatureSettings(store: store, channel: channel, configuration: configuration)
                XCTAssertEqual(settings.isRetroactiveCorrectionEffective, channel == .testBuild, "\(channel) \(configuration)")
            }
        }
        XCTAssertEqual(SharedKeys.keyboardRetroactiveCorrection, "dictus.keyboard.retroactiveCorrection")
    }
}
