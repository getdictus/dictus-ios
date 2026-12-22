// DictusCore/Tests/DictusCoreTests/LearnedWordsListTests.swift
// The « Mots appris » list when refreshes and deletes overlap (#820 review).
import XCTest
@testable import DictusCore

@MainActor
final class LearnedWordsListTests: XCTestCase {

    override func setUp() async throws {
        try await super.setUp()
        clearStore()
    }

    override func tearDown() async throws {
        clearStore()
        try await super.tearDown()
    }

    private func clearStore() {
        UserDictionary.shared.resetAll()
        AppGroup.defaults.removeObject(forKey: UserDictionary.prunedTrieDuplicatesKey)
    }

    /// The sort the screen runs, without the word lists: nothing is doubtful.
    private static let plainSort: LearnedWordsList.Sort = { learned, casings in
        LearnedWordReview.entries(learned: learned, casing: { casings[$0] }, lexicon: nil)
    }

    func testARefreshPublishesTheStoresWords() async {
        UserDictionary.shared.learn("grokbot")
        let list = LearnedWordsList()

        await list.refresh(sortedBy: Self.plainSort)

        XCTAssertEqual(list.entries?.map(\.word), ["grokbot"])
    }

    func testARefreshStartedBeforeADeleteDoesNotBringTheWordBack() async {
        UserDictionary.shared.learn("maeche")
        UserDictionary.shared.learn("grokbot")
        let list = LearnedWordsList()
        await list.refresh(sortedBy: Self.plainSort)

        // A refresh reads the store with maeche, then is held in its sort (coming back to
        // the foreground while the lists are parsed)…
        let gate = SortGate()
        let early = Task {
            await list.refresh { learned, casings in
                await gate.hold()
                return await Self.plainSort(learned, casings)
            }
        }
        await gate.untilHeld()
        // …the user deletes maeche, and the refresh after the delete publishes…
        list.delete(["maeche"])
        await list.refresh(sortedBy: Self.plainSort)
        // …then the early one ends: it must not publish what it read before the delete.
        await gate.release()
        await early.value

        XCTAssertEqual(list.entries?.map(\.word), ["grokbot"])
    }

    /// The delete alone must invalidate a refresh still sorting: no later refresh runs here,
    /// so only the delete's own step past the generation can stop the early one.
    func testADeleteAloneInvalidatesARefreshStillSorting() async {
        UserDictionary.shared.learn("maeche")
        UserDictionary.shared.learn("grokbot")
        let list = LearnedWordsList()
        await list.refresh(sortedBy: Self.plainSort)
        let gate = SortGate()
        let early = Task {
            await list.refresh { learned, casings in
                await gate.hold()
                return await Self.plainSort(learned, casings)
            }
        }
        await gate.untilHeld()
        list.delete(["maeche"])
        await gate.release()
        await early.value

        XCTAssertEqual(list.entries?.map(\.word), ["grokbot"])
    }

    func testAnEarlierRefreshEndingAfterALaterOneDoesNotPublish() async {
        UserDictionary.shared.learn("grokbot")
        let list = LearnedWordsList()
        let gate = SortGate()
        let early = Task {
            await list.refresh { learned, casings in
                await gate.hold()
                return await Self.plainSort(learned, casings)
            }
        }
        await gate.untilHeld()
        UserDictionary.shared.learn("wisprflow")
        await list.refresh(sortedBy: Self.plainSort)
        await gate.release()
        await early.value

        XCTAssertEqual(list.entries?.map(\.word), ["grokbot", "wisprflow"])
    }

    func testACancelledRefreshPublishesNothing() async {
        UserDictionary.shared.learn("grokbot")
        let list = LearnedWordsList()
        let gate = SortGate()
        let refresh = Task {
            await list.refresh { learned, casings in
                await gate.hold()
                return await Self.plainSort(learned, casings)
            }
        }
        await gate.untilHeld()
        refresh.cancel()
        await gate.release()
        await refresh.value

        XCTAssertNil(list.entries)
    }

    func testADeleteDropsTheRowAndForgetsTheWordOnly() async {
        UserDictionary.shared.learn("maeche")
        UserDictionary.shared.learn("grokbot")
        let list = LearnedWordsList()
        await list.refresh(sortedBy: Self.plainSort)

        list.delete(["maeche"])

        XCTAssertEqual(list.entries?.map(\.word), ["grokbot"])
        XCTAssertEqual(UserDictionary.shared.allLearnedWords, ["grokbot": 1])
    }
}

/// Holds a sort until the test releases it, and tells the test once it is held.
private actor SortGate {
    private var held = false
    private var heldWaiter: CheckedContinuation<Void, Never>?
    private var releaseWaiter: CheckedContinuation<Void, Never>?

    func hold() async {
        held = true
        heldWaiter?.resume()
        heldWaiter = nil
        await withCheckedContinuation { releaseWaiter = $0 }
    }

    func untilHeld() async {
        if held { return }
        await withCheckedContinuation { heldWaiter = $0 }
    }

    func release() {
        releaseWaiter?.resume()
        releaseWaiter = nil
    }
}
