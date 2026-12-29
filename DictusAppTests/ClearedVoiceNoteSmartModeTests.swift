// DictusAppTests/ClearedVoiceNoteSmartModeTests.swift
// "Clear history" while a voice note's Smart Mode runs (#1448).
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test: the line a run leaves in the diagnostic journal is numbered by
/// `PolishMetricsRing`, which lives in DictusApp.
@MainActor
final class ClearedVoiceNoteSmartModeTests: XCTestCase {

    private let transcript = String(repeating: "On se retrouve demain midi devant la gare avec les billets. ", count: 6)
    private var savedMode: Any?

    override func setUp() async throws {
        savedMode = AppGroup.defaults.object(forKey: SharedKeys.voiceNoteMode)
        AppGroup.defaults.removeObject(forKey: SharedKeys.voiceNoteMode)
        PolishEventStore.clear()
    }

    override func tearDown() async throws {
        AppGroup.defaults.set(savedMode, forKey: SharedKeys.voiceNoteMode)
        PolishEventStore.clear()
    }

    private func run() async {
        _ = await VoiceNoteProcessor.shared.runSmartMode(
            noteID: UUID(),
            source: .init(transcript: transcript, language: "fr", engine: .parakeet, durationSeconds: 30),
            trigger: .open)
    }

    private func journal() -> [PolishDebugEntry] {
        PolishEventStore.readAll(applyingRetention: false)
    }

    /// The premise: a run writes its transcript in the journal, whatever the engine answers.
    func testARunWritesTheTranscriptInTheJournal() async throws {
        await run()
        XCTAssertEqual(journal().map(\.raw), [transcript])
    }

    func testARunThatEndsAfterTheClearLeavesNothingInTheJournal() async throws {
        let running = Task { await run() }
        await Task.yield()
        XCTAssertTrue(journal().isEmpty, "the run has not ended yet")

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        await running.value

        XCTAssertEqual(journal().map(\.raw), [], "the transcript is back for seven days")
    }
}
