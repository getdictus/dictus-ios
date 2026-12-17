// DictusCore/Tests/DictusCoreTests/EnglishContextChoiceTests.swift
import XCTest
@testable import DictusCore

/// English contractions chosen from the word pairs (#1104, Hex's context choice), on the
/// English model the keyboard ships (`DictusKeyboard/Resources/en.hextm`).
final class EnglishContextChoiceTests: XCTestCase {
    private static let model: SpatialDecoderModel? = SpatialDecoderModel(
        path: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DictusKeyboard/Resources/en.hextm").path
    )

    private func model() throws -> SpatialDecoderModel {
        try XCTUnwrap(Self.model, "no en.hextm")
    }

    private static let on = EnglishContextChoice.Conditions(switchOn: true, hostAddsCapitals: true)

    private func englishScope() throws -> EnglishContextChoice.Scope {
        .init(language: .english, conditions: Self.on, model: try model(), mayChange: { _ in true })
    }

    /// What the space bar writes for the last word of `context`, the engine having kept it.
    private func spaced(_ context: String, conditions: EnglishContextChoice.Conditions = on,
                        language: SupportedLanguage = .english, proposal: CorrectionProposal? = nil,
                        mayChange: @escaping (String) -> Bool = { _ in true }) throws -> String {
        let word = try XCTUnwrap(AutocorrectRejectionMemory.wordAtCursor(context: context)?.word)
        let applied = EnglishContextChoice.applied(
            to: proposal, typed: word, context: context,
            isAtSentenceStart: ProperNounGuard.isAtSentenceStart(context: context, word: word),
            scope: .init(language: language, conditions: conditions, model: try model(), mayChange: mayChange)
        )
        return applied?.autocorrection?.correction ?? word
    }

    /// The text after the space that commits the last word of `context`, when the word
    /// before it was committed by the previous space (the anchor is the text up to it).
    private func revised(_ context: String, conditions: EnglishContextChoice.Conditions = on,
                         language: SupportedLanguage = .english, anchor: String? = nil,
                         mayRevise: @escaping (String) -> Bool = { _ in true }) throws -> String {
        let word = try XCTUnwrap(AutocorrectRejectionMemory.wordAtCursor(context: context)?.word)
        let before = String(context.dropLast(word.count))
        guard let revision = EnglishContextChoice.revision(
            context: context, word: word, anchor: anchor ?? before,
            scope: .init(language: language, conditions: conditions, model: try model(), mayChange: mayRevise)
        ) else { return context }
        XCTAssertTrue(context.hasSuffix(revision.span))
        return String(context.dropLast(revision.span.count)) + revision.replacement
    }

    // MARK: - Each group, both ways

    func testIdBecomesIdWhereItMeansIWould() throws {
        XCTAssertEqual(try spaced("id"), "I'd")
        XCTAssertEqual(try revised("and id rather"), "and I'd rather")
    }

    func testIdStaysAnIdentifier() throws {
        XCTAssertEqual(try spaced("my id"), "id")
        XCTAssertEqual(try revised("my id number"), "my id number")
        XCTAssertEqual(try revised("the id card"), "the id card")
    }

    func testIllBecomesIllAfterAWordThatCallsForIWill() throws {
        XCTAssertEqual(try spaced("I think ill"), "I'll")
        XCTAssertEqual(try revised("tomorrow ill call"), "tomorrow I'll call")
    }

    /// `ill` meaning sick stays.
    func testIllMeaningSickStays() throws {
        XCTAssertEqual(try spaced("she is very ill"), "ill")
        XCTAssertEqual(try spaced("he was seriously ill"), "ill")
    }

    func testLetsBecomesLetUsAtASentenceStart() throws {
        XCTAssertEqual(try spaced("lets"), "let's")
        XCTAssertEqual(try spaced("Lets"), "Let's")
        XCTAssertEqual(try revised("ok lets do"), "ok let's do")
    }

    /// The verb `lets` stays.
    func testTheVerbLetsStays() throws {
        XCTAssertEqual(try spaced("she lets"), "lets")
        XCTAssertEqual(try revised("she lets me"), "she lets me")
        XCTAssertEqual(try revised("it lets you"), "it lets you")
    }

    /// `well see` -> `we'll see`: the next word revises the word before, as Apple does.
    func testWellBecomesWellOnceTheNextWordIsTyped() throws {
        XCTAssertEqual(try spaced("Well"), "Well", "on its own, `well` stays")
        XCTAssertEqual(try revised("Well see"), "We'll see")
        XCTAssertEqual(try revised("hope well be"), "hope we'll be")
    }

    /// The adverb and the interjection `well` stay.
    func testWellTheAdverbStays() throws {
        XCTAssertEqual(try spaced("pretty well"), "well")
        XCTAssertEqual(try spaced("as well"), "well")
        XCTAssertEqual(try revised("Well that"), "Well that")
        XCTAssertEqual(try revised("doing well today"), "doing well today")
    }

    func testItsBecomesItIsFromTheWordBeforeOrTheWordAfter() throws {
        XCTAssertEqual(try spaced("I think its"), "it's")
        XCTAssertEqual(try revised("Its raining"), "It's raining")
        XCTAssertEqual(try revised("you know its late"), "you know it's late")
    }

    /// The possessive `its` stays.
    func testThePossessiveItsStays() throws {
        XCTAssertEqual(try spaced("the dog hurt its"), "its")
        XCTAssertEqual(try revised("with its own"), "with its own")
        XCTAssertEqual(try revised("the dog wagged its tail"), "the dog wagged its tail")
        XCTAssertEqual(try revised("on its way"), "on its way")
    }

    func testHellShellAndWed() throws {
        XCTAssertEqual(try spaced("hell"), "he'll")
        XCTAssertEqual(try spaced("the hell"), "hell")
        XCTAssertEqual(try revised("shell be"), "she'll be")
        XCTAssertEqual(try revised("a sea shell"), "a sea shell")
        XCTAssertEqual(try spaced("wed"), "we'd")
    }

    // MARK: - wont

    func testWontIsWrittenWont() throws {
        XCTAssertEqual(try spaced("I wont"), "won't")
        XCTAssertEqual(try spaced("Wont"), "Won't")
        XCTAssertEqual(try spaced("I said WONT"), "WONT", "a word in capitals is left alone")
        XCTAssertEqual(EnglishContextChoice.sureFix(for: "wont"), "won't")
        XCTAssertNil(EnglishContextChoice.sureFix(for: "want"))
    }

    // MARK: - What it never touches

    func testWithTheSwitchOffNothingChanges() throws {
        for context in ["I think its", "id", "I wont", "lets", "hell"] {
            XCTAssertEqual(try spaced(context, conditions: .off),
                           AutocorrectRejectionMemory.wordAtCursor(context: context)?.word, context)
        }
        for context in ["Well see", "Its raining", "and id rather"] {
            XCTAssertEqual(try revised(context, conditions: .off), context)
        }
    }

    func testFrenchSpanishAndGermanAreUntouched() throws {
        for language in [SupportedLanguage.french, .spanish, .german] {
            XCTAssertEqual(try spaced("I think its", language: language), "its")
            XCTAssertEqual(try spaced("I wont", language: language), "wont")
            XCTAssertEqual(try revised("Well see", language: language), "Well see")
        }
        // The French override map and English's are develop's: `wont` is no table entry.
        XCTAssertNil(englishProfile.overrides["wont"])
    }

    /// The engine decides first: a correction it makes stands, and the choice only acts on a
    /// word the engine keeps (`ContextualContraction`'s `ill` -> `I'll` included).
    func testAWordTheEngineCorrectsIsLeftToTheEngine() throws {
        XCTAssertEqual(try spaced("think its", proposal: .autocorrect("itd", alternatives: [])), "itd")
        XCTAssertEqual(try spaced("think its", proposal: .suggest(["it's", "its"])), "it's",
                       "a suggestion keeps the word, so the choice may act")
    }

    func testALearnedWordOrAContactIsNeverChanged() throws {
        XCTAssertEqual(try spaced("I think its", mayChange: { $0 != "its" }), "its")
        XCTAssertEqual(try spaced("I wont", mayChange: { $0 != "wont" }), "wont")
        XCTAssertEqual(try revised("Well see", mayRevise: { $0 != "well" }), "Well see")
    }

    func testAWordTypedWithItsApostropheStays() throws {
        XCTAssertEqual(try spaced("on it's"), "it's")
        XCTAssertEqual(try revised("it's own"), "it's own", "only an apostrophe-less word is revised")
        XCTAssertEqual(try revised("it\u{2019}s own"), "it\u{2019}s own")
    }

    func testAWordInCapitalsIsLeftAlone() throws {
        XCTAssertEqual(try spaced("I think ITS"), "ITS")
        XCTAssertEqual(try revised("WELL see"), "WELL see")
    }

    /// The word before is the one right before the spaces: never across punctuation.
    func testNoRevisionAcrossPunctuation() throws {
        XCTAssertEqual(try revised("well, see"), "well, see")
        XCTAssertEqual(try revised("well. See"), "well. See")
    }

    // MARK: - Capitals

    /// In a field that adds no capitals (`autocapitalizationType == .none`), no capital
    /// the user did not type: "i'd", "i'll" (Hex's `withoutAddedCapitals`).
    func testAFieldWithoutAutoCapitalisationGetsNoAddedCapital() throws {
        let noCapitals = EnglishContextChoice.Conditions(switchOn: true, hostAddsCapitals: false)
        XCTAssertEqual(try spaced("id", conditions: noCapitals), "i'd")
        XCTAssertEqual(try spaced("I think ill", conditions: noCapitals), "i'll")
        XCTAssertEqual(try revised("and id rather", conditions: noCapitals), "and i'd rather")
        XCTAssertEqual(try spaced("Id", conditions: noCapitals), "I'd", "a capital typed stays")
        XCTAssertEqual(try spaced("I think its", conditions: noCapitals), "it's")
    }

    func testTheCaseOfTheTypedWordCarriesOver() {
        XCTAssertEqual(EnglishContextChoice.matchContextCase(of: "Its", onto: "it's"), "It's")
        XCTAssertEqual(EnglishContextChoice.matchContextCase(of: "its", onto: "it's"), "it's")
        XCTAssertEqual(EnglishContextChoice.matchContextCase(of: "id", onto: "I'd"), "I'd")
        XCTAssertEqual(EnglishContextChoice.written("I'd", typed: "id", hostAddsCapitals: true), "I'd")
        XCTAssertNil(EnglishContextChoice.written("id", typed: "id", hostAddsCapitals: false))
    }

    // MARK: - Revision guards

    /// The caret moved, or the host changed the text: the text before the word no longer ends
    /// as the space bar left it, and nothing is deleted.
    func testNoRevisionWhenTheTextBeforeTheWordIsNotWhatTheSpaceLeft() throws {
        XCTAssertEqual(try revised("Well see", anchor: "Elsewhere entirely "), "Well see", "caret moved")
        XCTAssertEqual(try revised("Well see", anchor: "Well  "), "Well see", "host changed the text")
        let context = "Well see"
        XCTAssertNil(EnglishContextChoice.revision(
            context: context, word: "see", anchor: nil, scope: try englishScope()
        ), "no space bar commit before this word")
        XCTAssertNil(EnglishContextChoice.revision(
            context: context, word: "sea", anchor: "Well ", scope: try englishScope()
        ), "the context does not end with the word")
    }

    /// Two long readings are matched on their last `anchorLength` characters: the host's
    /// context window may start at another place from one reading to the next.
    func testALongAnchorIsMatchedOnItsEnd() throws {
        let tail = String(repeating: "x", count: 40) + ". Well "
        XCTAssertEqual(try revised("abc " + tail + "see", anchor: "zzz " + tail), "abc " + tail.replacingOccurrences(of: "Well", with: "We'll") + "see",
                       "a window that starts elsewhere")
        XCTAssertEqual(try revised(tail + "see", anchor: tail.replacingOccurrences(of: ". Well", with: "! Well")),
                       tail + "see", "the last characters differ")
    }

    /// A short reading is the whole text before the caret, so it must match outright: "Well "
    /// typed at a field's start says nothing about a caret moved after another "Well " (review
    /// of #1114).
    func testAShortAnchorMustMatchOutright() throws {
        XCTAssertEqual(try revised("Well see", anchor: "Well "), "We'll see")
        XCTAssertEqual(try revised("Oh. Well see", anchor: "Well "), "Oh. Well see", "caret moved after another Well")
        XCTAssertEqual(try revised("Well see", anchor: "Oh. Well "), "Well see")
        XCTAssertEqual(try revised("Well see", anchor: "ll "), "Well see")
    }

    /// The revision keeps the spaces typed, and replaces exactly the two words.
    func testTheRevisionReplacesTheTwoWordsAndKeepsTheirSpaces() throws {
        let revision = try XCTUnwrap(EnglishContextChoice.revision(
            context: "Well  see", word: "see", anchor: "Well  ", scope: try englishScope()
        ))
        XCTAssertEqual(revision, EnglishContextChoice.Revision(span: "Well  see", replacement: "We'll  see",
                                                               revisedWord: "We'll"))
    }

    // MARK: - Undo

    private final class Document: TextDocumentEditing {
        var text: String
        init(_ text: String) { self.text = text }
        var contextBeforeInput: String? { text.isEmpty ? nil : text }
        func deleteBackward() { if !text.isEmpty { text.removeLast() } }
        func insertText(_ inserted: String) { text += inserted }
    }

    /// The keyboard's path (`reviseContractionBeforeCursor`): the rejection memory, then the
    /// counting site writes both words. Undo puts both back, as the undo chip does for a
    /// two-word correction, and the same place is never revised again.
    func testUndoAfterARevisionRestoresBothWordsAndIsNotRedone() throws {
        let document = Document("Well see")
        let memory = AutocorrectRejectionMemory()
        memory.enter(document: "doc")
        let context = try XCTUnwrap(document.contextBeforeInput)
        let revision = try XCTUnwrap(EnglishContextChoice.revision(
            context: context, word: "see", anchor: "Well ", scope: try englishScope()
        ))
        let prefix = context.dropLast(revision.span.count)
        XCTAssertEqual(memory.commit(prefix: prefix, word: revision.span, proposedCorrection: revision.replacement,
                                     countable: false), .correct)
        let outcome = AutocorrectCountingSite.apply(editor: document, word: revision.span,
                                                    correction: revision.replacement, mirror: MirrorSyncState())
        XCTAssertEqual(outcome, .applied(deleted: revision.span.count))
        memory.correctionApplied(prefix: prefix, typed: revision.span, corrected: revision.replacement)
        XCTAssertEqual(document.text, "We'll see ")

        // Undo: the chip deletes the correction and its space, then writes the original.
        for _ in 0..<(revision.replacement.count + 1) { document.deleteBackward() }
        document.insertText(revision.span + " ")
        memory.correctionUndone(prefix: prefix, original: revision.span)
        XCTAssertEqual(document.text, "Well see ")

        // Typed again at the same place: refused, both words stay.
        XCTAssertEqual(memory.commit(prefix: prefix, word: revision.span, proposedCorrection: revision.replacement,
                                     countable: false), .keepAndLearn)
    }

    /// A word whose correction the user refused at its place is not revised there either: the
    /// span's position is the word before's own.
    func testARefusalAtTheWordBeforeBlocksTheRevision() {
        let memory = AutocorrectRejectionMemory()
        memory.enter(document: "doc")
        let prefix: Substring = "ok "
        memory.correctionApplied(prefix: prefix, typed: "its", corrected: "it's")
        memory.correctionUndone(prefix: prefix, original: "its")
        XCTAssertEqual(memory.commit(prefix: prefix, word: "its raining", proposedCorrection: "it's raining",
                                     countable: false), .keepInsisted(countUsage: true))
    }

    // MARK: - Helpers

    func testThePreviousWordIsReadAsHexReadsIt() {
        XCTAssertEqual(EnglishContextChoice.previousWord(before: "I think its", token: "its"), "think")
        XCTAssertEqual(EnglishContextChoice.previousWord(before: "Yes, its", token: "its"), nil)
        XCTAssertEqual(EnglishContextChoice.previousWord(before: "its", token: "its"), nil)
        XCTAssertEqual(EnglishContextChoice.previousWord(before: "you\u{2019}re  well", token: "well"), "you're")
    }

    func testTheGroupsAreHexsApostropheGroupsOnly() {
        XCTAssertTrue(EnglishContextChoice.isGroupWord("Its"))
        XCTAssertTrue(EnglishContextChoice.isGroupWord("we'll"))
        for word in ["were", "your", "there", "then", "than"] {
            XCTAssertFalse(EnglishContextChoice.isGroupWord(word), word)
        }
    }

    // MARK: - With Apple's dictionary (#1113) and the capital I (#1112)

    private final class AppleTable: SystemSpellChecking {
        let words: Set<String>
        init(_ words: Set<String>) { self.words = words }
        func isWord(_ word: String) -> Bool { words.contains(word) }
    }

    /// The space bar's order with the three English switches on, for the last word of
    /// `context`: Apple's dictionary on a word the list lacks, the engine's override, the
    /// capital I on the word decided, then the context choice on a word still kept.
    private func allThree(_ context: String, listLacks: Bool = false, hostAddsCapitals: Bool = true) throws -> String {
        let word = try XCTUnwrap(AutocorrectRejectionMemory.wordAtCursor(context: context)?.word)
        var proposal: CorrectionProposal?
        if listLacks, let verdict = AppleDictionaryWords.verdict(
            for: word, language: .english,
            conditions: .init(switchOn: true, hostAddsCapitals: hostAddsCapitals),
            checker: AppleTable(["Venmo", "texted"])
        ) {
            proposal = verdict.written(for: word) == word ? nil : .autocorrect(verdict.written(for: word), alternatives: [])
        } else if let override = englishProfile.overrides[word.lowercased()] {
            proposal = .autocorrect(override, alternatives: [])
        }
        let capitalI = EnglishCapitalI.Conditions(switchOn: true, hostAddsCapitals: hostAddsCapitals)
        proposal = EnglishCapitalI.applied(to: proposal, typed: word, language: .english, conditions: capitalI)
        let chosen = EnglishContextChoice.applied(
            to: proposal, typed: word, context: context,
            isAtSentenceStart: ProperNounGuard.isAtSentenceStart(context: context, word: word),
            scope: .init(language: .english, conditions: .init(switchOn: true, hostAddsCapitals: hostAddsCapitals),
                         model: try model(), mayChange: { _ in true })
        )
        // The capital I applied after the choice instead changes nothing: the order is free.
        XCTAssertEqual(EnglishCapitalI.applied(to: chosen, typed: word, language: .english, conditions: capitalI),
                       chosen, "order with the capital I, \(context)")
        return chosen?.autocorrection?.correction ?? word
    }

    /// The three English switches on together: each word is decided by one of them, and the
    /// `I'd` / `I'll` this choice writes is the capital I's own spelling of `i'd` / `i'll`.
    func testTheThreeEnglishSwitchesTogether() throws {
        XCTAssertEqual(try allThree("so i"), "I", "the capital I")
        XCTAssertEqual(try allThree("so im"), "I'm", "the override, then the capital I")
        XCTAssertEqual(try allThree("I think its"), "it's", "the context choice")
        XCTAssertEqual(try allThree("I wont"), "won't", "the context choice's sure fix")
        XCTAssertEqual(try allThree("pay me on venmo", listLacks: true), "Venmo", "Apple's dictionary")
        XCTAssertEqual(try allThree("she texted", listLacks: true), "texted", "Apple's dictionary keeps it")
        XCTAssertEqual(try allThree("she is very ill"), "ill", "nobody changes it")

        // `I'd` and `I'll`: what this choice writes is what the capital I writes for the pronoun.
        let id = try allThree("id")
        let ill = try allThree("I think ill")
        XCTAssertEqual(id, "I'd")
        XCTAssertEqual(ill, "I'll")
        XCTAssertEqual(EnglishCapitalI.capitalized("i'd"), id)
        XCTAssertEqual(EnglishCapitalI.capitalized("i'll"), ill)

        // A field that does not capitalise: neither adds a capital.
        XCTAssertEqual(try allThree("id", hostAddsCapitals: false), "i'd")
        XCTAssertEqual(try allThree("I think ill", hostAddsCapitals: false), "i'll")
        XCTAssertEqual(try allThree("so i", hostAddsCapitals: false), "i")
    }

    // MARK: - The switch

    /// In a Debug build, the only one where the switch acts since 2026-11-30 (`alwaysOnInRelease`;
    /// Release is `DebugOnlySwitchesTests`).
    func testTheSwitchIsOnByDefaultAndActsOnEveryBuild() throws {
        let suite = "EnglishContextChoiceTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(SharedKeys.keyboardEnglishContractions, "dictus.keyboard.englishContractions")
        XCTAssertTrue(KeyboardFeatureSettings.Defaults.englishContractions)
        let testBuild = KeyboardFeatureSettings(store: defaults, channel: .testBuild, configuration: .debug)
        XCTAssertTrue(testBuild.englishContractions)
        XCTAssertTrue(testBuild.isEnglishContractionsEffective)
        testBuild.englishContractions = false
        XCTAssertFalse(KeyboardFeatureSettings(store: defaults, channel: .testBuild, configuration: .debug)
            .isEnglishContractionsEffective)
        XCTAssertFalse(KeyboardFeatureSettings(store: defaults, channel: .appStore, configuration: .debug)
            .isEnglishContractionsEffective,
                       "switched off, off in the App Store build too")
    }
}
