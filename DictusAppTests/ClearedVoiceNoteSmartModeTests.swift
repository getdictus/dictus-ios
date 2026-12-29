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
    private var savedNumber: Any?

    override func setUp() async throws {
        savedMode = AppGroup.defaults.object(forKey: SharedKeys.voiceNoteMode)
        AppGroup.defaults.removeObject(forKey: SharedKeys.voiceNoteMode)
        savedNumber = AppGroup.defaults.object(forKey: SharedKeys.clearNumber)
        PolishEventStore.clear()
    }

    override func tearDown() async throws {
        AppGroup.defaults.set(savedMode, forKey: SharedKeys.voiceNoteMode)
        AppGroup.defaults.set(savedNumber, forKey: SharedKeys.clearNumber)
        PolishEventStore.clear()
    }

    private func source() -> VoiceNoteProcessor.SmartModeSource {
        .init(transcript: transcript, language: "fr", engine: .parakeet, durationSeconds: 30)
    }

    private func run(_ source: VoiceNoteProcessor.SmartModeSource? = nil,
                     _ trigger: VoiceNoteSmartModeTrigger = .open) async {
        _ = await VoiceNoteProcessor.shared.runSmartMode(noteID: UUID(), source: source ?? self.source(), trigger: trigger)
    }

    /// What is on disk, before any reader filters it.
    private func journalFile() -> String? {
        PolishEventStore.fileURL.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    private func journal() -> [PolishDebugEntry] {
        PolishEventStore.readAll(applyingRetention: false)
    }

    /// Without a clear since, the line is the one written before #1448: the transcript, under
    /// the current number, which is absent when nothing was ever cleared.
    func testARunWritesTheTranscriptUnderTheCurrentNumber() async throws {
        for number in [nil, 3] {
            AppGroup.defaults.set(number, forKey: SharedKeys.clearNumber)
            for trigger in [VoiceNoteSmartModeTrigger.open, .background] {
                PolishEventStore.clear()
                await run(nil, trigger)
                XCTAssertEqual(journal().map(\.raw), [transcript])
                XCTAssertEqual(journal().map(\.clearNumber), [number])
            }
        }
    }

    /// From the card and from the queue, right after the transcription.
    func testARunThatEndsAfterTheClearLeavesNothingInTheJournal() async throws {
        for trigger in [VoiceNoteSmartModeTrigger.open, .background] {
            let running = Task { await run(nil, trigger) }
            await Task.yield()
            XCTAssertTrue(journal().isEmpty, "the run has not ended yet")

            XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
            await running.value

            XCTAssertEqual(journalFile(), "", "the transcript is back for seven days")
        }
    }

    /// The card runs the mode a second time when Apple refused the first: same transcript, read
    /// before the clear.
    func testASecondRunOnATranscriptReadBeforeTheClearLeavesNothingEither() async throws {
        let read = source()
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        await run(read)
        XCTAssertEqual(journalFile(), "")
    }

    /// The line a note too short for its mode leaves holds its transcript too.
    func testASkippedModeLeavesNothingAfterTheClear() async throws {
        let mode = try XCTUnwrap(VoiceNoteSettings.load().mode.smartMode)
        let number = ClearHistory.currentNumber() ?? 0
        await PolishCoordinator.shared.recordSkippedForLength(mode, raw: "Oui", clearNumber: number)
        XCTAssertEqual(journal().map(\.raw), ["Oui"])

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        await PolishCoordinator.shared.recordSkippedForLength(mode, raw: "Oui", clearNumber: number)
        XCTAssertEqual(journalFile(), "")
    }
}
