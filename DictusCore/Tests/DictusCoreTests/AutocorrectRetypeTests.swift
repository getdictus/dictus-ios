// DictusCore/Tests/DictusCoreTests/AutocorrectRetypeTests.swift
// The word typed after a refused autocorrection (#1264), one section per rule:
// 1. the word that was corrected is kept, and counted toward learning;
// 2. another word is corrected, never toward a refused correction;
// 3. another word teaches nothing.

import XCTest
@testable import DictusCore

final class AutocorrectRetypeTests: XCTestCase {

    private typealias Decision = AutocorrectRejectionMemory.Decision

    private var memory: AutocorrectRejectionMemory!

    override func setUp() {
        super.setUp()
        memory = AutocorrectRejectionMemory()
        memory.enter(document: "doc-A")
    }

    /// `typed` was corrected into `correction` after `prefix`, then erased letter by letter.
    private func refuseByBackspace(_ prefix: String, _ typed: String, _ correction: String) {
        memory.correctionApplied(prefix: Substring(prefix), typed: typed, corrected: correction)
        var text = prefix + correction + " "
        while text.count > prefix.count {
            let before = text
            text.removeLast()
            memory.textDeleted(before: before, after: text)
        }
        XCTAssertTrue(memory.isRejected(prefix: Substring(prefix)))
    }

    /// What the space bar does with `word` after `prefix` when the corrector answers
    /// `proposal`: the decision, and the word then in the text. The same calls as the
    /// bridge's `autocorrectBeforeCursor`.
    private func space(
        _ prefix: String, _ word: String, _ proposal: CorrectionProposal?
    ) -> (decision: Decision, written: String) {
        let checked = memory.withoutRefusals(proposal, prefix: Substring(prefix), word: word)
        let correction = checked?.autocorrection?.correction
        let decision = memory.commit(
            prefix: Substring(prefix), word: word, proposedCorrection: correction,
            offersCorrections: checked?.suggestionRow(typedWord: word) != nil
        )
        guard decision == .correct, let correction else { return (decision, word) }
        memory.correctionApplied(prefix: Substring(prefix), typed: word, corrected: correction)
        return (decision, correction)
    }

    // MARK: - Rule 1: the same word is kept

    func testTheSameWordIsKeptAndCounted() {
        refuseByBackspace("Avec ", "Dictus", "Rictus")
        let result = space("Avec ", "Dictus", .autocorrect("Rictus", alternatives: []))
        XCTAssertEqual(result.decision, .keepInsisted(countUsage: true))
        XCTAssertEqual(result.written, "Dictus")
    }

    func testTheSameWordIsKeptWhateverItsCase() {
        refuseByBackspace("Avec ", "Dictus", "Rictus")
        XCTAssertEqual(space("Avec ", "dictus", .autocorrect("rictus", alternatives: [])).written, "dictus")
    }

    func testTheSameWordIsKeptEvenWhenAnotherCorrectionIsProposed() {
        // The user means the word: the corrector's second reading is refused with the first.
        refuseByBackspace("Avec ", "Dictus", "Rictus")
        XCTAssertEqual(space("Avec ", "Dictus", .autocorrect("Diction", alternatives: [])).decision,
                       .keepInsisted(countUsage: true))
    }

    func testOnePlaceCountsOnce() {
        // Committed by a space, then, the space erased, by a full stop: one statement, so
        // `repetitionThreshold` (2) is not reached on one refusal.
        refuseByBackspace("Avec ", "Dictus", "Rictus")
        let proposal = CorrectionProposal.autocorrect("Rictus", alternatives: [])
        XCTAssertEqual(space("Avec ", "Dictus", proposal).decision, .keepInsisted(countUsage: true))
        XCTAssertEqual(space("Avec ", "Dictus", proposal).decision, .keepInsisted(countUsage: false))
        refuseByBackspace("Avec Dictus et ", "Dictus", "Rictus")
        XCTAssertEqual(space("Avec Dictus et ", "Dictus", proposal).decision, .keepInsisted(countUsage: true))
    }

    func testAWordCommittedInBetweenDoesNotMakeOnePlaceCountTwice() {
        refuseByBackspace("Avec ", "Dictus", "Rictus")
        let proposal = CorrectionProposal.autocorrect("Rictus", alternatives: [])
        XCTAssertEqual(space("Avec ", "Dictus", proposal).decision, .keepInsisted(countUsage: true))
        XCTAssertEqual(space("Avec Dictus ", "est", nil).decision, .keep(countUsage: true))
        // Back after `Dictus`, a full stop: the same insistence.
        XCTAssertEqual(space("Avec ", "Dictus", proposal).decision, .keepInsisted(countUsage: false))
    }

    func testTheSameWordCountsWhenTheBarOnlyOffersCorrections() {
        // The second entry's taps can turn the correction into a mere offer (#993).
        refuseByBackspace("Avec ", "Dictus", "Rictus")
        let offer = CorrectionProposal.suggest(["Rictus"])
        XCTAssertEqual(space("Avec ", "Dictus", offer).decision, .keep(countUsage: true))
        XCTAssertEqual(space("Avec ", "Dictus", offer).decision, .keep(countUsage: false))
        XCTAssertEqual(space("Sans ", "Dictus", offer).decision, .keep(countUsage: false), "nothing refused there")
    }

    func testEveryWordRefusedAtOnePlaceIsKept() {
        refuseByBackspace("Je ", "trouce", "trouvé")
        XCTAssertEqual(space("Je ", "troce", .autocorrect("trouve", alternatives: [])).written, "trouve")
        refuseByBackspace("Je ", "troce", "trouve")

        XCTAssertEqual(space("Je ", "trouce", .autocorrect("trouvé", alternatives: [])).written, "trouce")
        XCTAssertEqual(space("Je ", "troce", .autocorrect("trouve", alternatives: [])).written, "troce")
    }

    func testTheSameWordIsLearnedAtTheRepetitionThreshold() {
        let dictionary = UserDictionary.shared
        dictionary.resetAll()
        defer { dictionary.resetAll() }
        let proposal = CorrectionProposal.autocorrect("Rictus", alternatives: [])

        refuseByBackspace("Avec ", "Dictus", "Rictus")
        dictionary.noteInsistence(on: "Dictus", space("Avec ", "Dictus", proposal).decision)
        XCTAssertFalse(dictionary.isLearned("Dictus"), "one insistence is below the threshold")
        // The space erased and typed again is not a second insistence.
        dictionary.noteInsistence(on: "Dictus", space("Avec ", "Dictus", proposal).decision)
        XCTAssertFalse(dictionary.isLearned("Dictus"))

        refuseByBackspace("Avec Dictus et ", "Dictus", "Rictus")
        dictionary.noteInsistence(on: "Dictus", space("Avec Dictus et ", "Dictus", proposal).decision)
        XCTAssertTrue(dictionary.isLearned("Dictus"))
    }

    func testTheUndoButtonStillLearnsAtOnce() {
        let dictionary = UserDictionary.shared
        dictionary.resetAll()
        defer { dictionary.resetAll() }
        memory.correctionApplied(prefix: "Avec ", typed: "Dictus", corrected: "Rictus")
        memory.correctionUndone(prefix: "Avec ", original: "Dictus")

        let result = space("Avec ", "Dictus", .autocorrect("Rictus", alternatives: []))
        XCTAssertEqual(result.decision, .keepAndLearn)
        dictionary.noteInsistence(on: "Dictus", result.decision)
        XCTAssertTrue(dictionary.isLearned("Dictus"))
    }

    // MARK: - Rule 2: another word is corrected, without the refused correction

    func testAnotherWordIsCorrected() {
        // Log #208, words 160 and 161: `lqeche` → marché, erased, `maeche` was kept.
        refuseByBackspace("Que ", "lqeche", "marché")
        let result = space("Que ", "maeche", .autocorrect("marche", alternatives: ["mâche"]))
        XCTAssertEqual(result.decision, .correct)
        XCTAssertEqual(result.written, "marche")
    }

    func testAWordWithNothingInCommonIsCorrected() {
        // Log #208, words 152 and 153: `vc` → de, erased, `ca` was kept.
        refuseByBackspace("Des fois ", "vc", "de")
        XCTAssertEqual(space("Des fois ", "ca", .autocorrect("ça", alternatives: [])).written, "ça")
    }

    func testTheRefusedCorrectionGivesWayToTheNextReading() {
        // Log #208, words 200 and 202: never `trouvé` again, `trouve` if the corrector has it.
        refuseByBackspace("Je ", "trouce", "trouvé")
        let result = space("Je ", "troce", .autocorrect("trouvé", alternatives: ["trouve", "force"]))
        XCTAssertEqual(result.decision, .correct)
        XCTAssertEqual(result.written, "trouve")
    }

    func testEveryCorrectionRefusedHereIsLeftOut() {
        refuseByBackspace("Je ", "trouce", "trouvé")
        refuseByBackspace("Je ", "troce", "trouve")
        let retype = memory.retype(prefix: "Je ", word: "trouxe")
        XCTAssertEqual(retype, AutocorrectRetype(isIdentical: false, excluded: ["trouvé", "trouve"]))
        XCTAssertEqual(space("Je ", "trouxe", .autocorrect("Trouvé", alternatives: ["trouve"])).written, "trouxe")
    }

    func testAFartherReadingIsOfferedNotWritten() {
        // `maison` refused: `maisom` is one letter from it and two from `maisons`.
        refuseByBackspace("La ", "maisob", "maison")
        let retype = AutocorrectRetype(isIdentical: false, excluded: ["maison"])
        XCTAssertEqual(retype.applied(to: .autocorrect("maison", alternatives: ["maisons"]), typed: "maisom"),
                       .suggest(["maison", "maisons"]))
        let result = space("La ", "maisom", .autocorrect("maison", alternatives: ["maisons"]))
        XCTAssertEqual(result.decision, .keep(countUsage: false))
        XCTAssertEqual(result.written, "maisom")
    }

    func testTheBarStillOffersTheRefusedCorrectionForATap() {
        // Apple's keyboard: `marche` refused, `maeche` shows «maeche» | marche | marcher and
        // the space bar keeps `maeche`.
        let retype = AutocorrectRetype(isIdentical: false, excluded: ["marche"])
        XCTAssertEqual(retype.applied(to: .autocorrect("marche", alternatives: ["marcher"]), typed: "maeche")?
                        .suggestionRow(typedWord: "maeche"), ["maeche", "marche", "marcher"])
        XCTAssertEqual(retype.applied(to: .autocorrect("marche", alternatives: ["mâche"]), typed: "mache"),
                       .autocorrect("mâche", alternatives: ["marche"]))
        XCTAssertEqual(retype.applied(to: .suggest(["marche"]), typed: "maeche"), .suggest(["marche"]))
        XCTAssertNil(retype.applied(to: nil, typed: "maeche"))
    }

    func testAnotherPlaceIsNotARetype() {
        refuseByBackspace("Je ", "trouce", "trouvé")
        XCTAssertNil(memory.retype(context: "Je trouce. Je trouce"))
        XCTAssertNil(memory.retype(context: "Je "), "no word at the caret")
    }

    func testTheTypedWordTappedInTheBarExcludesTheCorrectionOfTheRow() {
        XCTAssertTrue(memory.typedWordKept(prefix: "La ", word: "musiqur", rowWord: "musiqur", correction: "musique"))
        XCTAssertEqual(memory.retype(prefix: "La ", word: "musiqie"),
                       AutocorrectRetype(isIdentical: false, excluded: ["musique"]))
    }

    // MARK: - Rule 3: another word teaches nothing

    func testAnotherWordKeptTeachesNothing() {
        refuseByBackspace("Le ", "soleik", "soleil")
        // The corrector only has the refused correction, then nothing, then a suggestion.
        XCTAssertEqual(space("Le ", "soleiq", .autocorrect("soleil", alternatives: [])).decision,
                       .keep(countUsage: false))
        XCTAssertEqual(space("Le ", "soleix", nil).decision, .keep(countUsage: false))
        XCTAssertEqual(space("Le ", "solein", .suggest(["soleils"])).decision, .keep(countUsage: false))
    }

    func testAnotherWordIsNeverLearnedHoweverOftenItIsTyped() {
        let dictionary = UserDictionary.shared
        dictionary.resetAll()
        defer { dictionary.resetAll() }
        for prefix in ["Le ", "Le soleiq et le ", "Le soleiq et le soleiq et le "] {
            refuseByBackspace(prefix, "soleik", "soleil")
            let result = space(prefix, "soleiq", .autocorrect("soleil", alternatives: []))
            dictionary.noteInsistence(on: "soleiq", result.decision)
            XCTAssertEqual(result.decision, .keep(countUsage: false))
        }
        XCTAssertFalse(dictionary.isLearned("soleiq"))
    }

    func testACorrectedRetypeTeachesNothing() {
        refuseByBackspace("Que ", "lqeche", "marché")
        XCTAssertEqual(space("Que ", "maeche", .autocorrect("marche", alternatives: [])).decision, .correct)
        XCTAssertNil(memory.movingOn(context: "Que marche "))
    }

    func testAnEditAfterUndoTeachesNothing() {
        memory.correctionApplied(prefix: "Je ", typed: "trouce", corrected: "trouvé")
        memory.correctionUndone(prefix: "Je ", original: "trouce")
        XCTAssertEqual(space("Je ", "troce", .autocorrect("trouvé", alternatives: ["trouve"])).written, "trouve")
        XCTAssertNil(memory.movingOn(context: "Je trouve "))
        XCTAssertNil(memory.movingOn(context: "Je trouce "), "the restored word was replaced")
    }

    // MARK: - The debug line

    #if DEBUG
    func testTheDebugLineNamesTheReason() {
        XCTAssertEqual(AutocorrectDebugLog.undoRetypeLine(identical: true, excluded: ["rictus"]),
                       "UNDO-RETYPE identical=yes excluded=\"rictus\"")
        XCTAssertEqual(AutocorrectDebugLog.undoRetypeLine(identical: false, excluded: ["trouvé", "trouve"]),
                       "UNDO-RETYPE identical=no excluded=\"trouve|trouvé\"")
    }
    #endif
}
