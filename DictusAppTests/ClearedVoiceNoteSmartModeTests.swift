// DictusAppTests/ClearedVoiceNoteSmartModeTests.swift
// "Clear history" while a voice note's Smart Mode runs (#1448).
import SwiftUI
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

    /// Unsigned builds, such as CI's, have no App Group container: no journal, no history file and
    /// no voice note folder, so nothing here to check.
    private func requireContainer() throws {
        guard AppGroup.containerURL != nil else { throw XCTSkip("no App Group container") }
    }

    private func source() -> VoiceNoteProcessor.SmartModeSource {
        .init(transcript: transcript, language: "fr", engine: .parakeet, durationSeconds: 30,
              clearNumber: ClearHistory.currentNumber() ?? 0)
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
        try requireContainer()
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
        try requireContainer()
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
        try requireContainer()
        let read = source()
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        await run(read)
        XCTAssertEqual(journalFile(), "")
    }

    /// The clear comes between the check of `PolishMetricsRing` and its write, which waits its
    /// turn on the file.
    func testAClearBetweenTheCheckAndTheWriteLeavesNoLine() async throws {
        try requireContainer()
        let ring = PolishMetricsRing()
        let journalURL = try XCTUnwrap(PolishEventStore.fileURL)
        // Its first read is done, or the line would wait there, before the check.
        let before = await ring.storedCount()
        XCTAssertEqual(before, 0)
        let line = PolishDebugEntry(raw: transcript, polished: nil, metrics: PolishMetrics(
            engine: "apple-fm", mode: "natural", targetLanguage: .french, detectedLanguage: "fr",
            rawCharCount: 1, polishedCharCount: 0, latencyMs: 1, outcome: .engineFailed))
        let number = ClearHistory.currentNumber() ?? 0
        var writing: Task<Void, Never>?
        NSFileCoordinator().coordinate(writingItemAt: journalURL, options: .forMerging, error: nil) { _ in
            writing = Task.detached {
                await AppendOnlyPolishEventSink.$clearNumber.withValue(number) { await ring.record(line) }
            }
            Thread.sleep(forTimeInterval: 0.5)
            ClearHistory.deleteDictatedText()
        }
        await writing?.value

        XCTAssertEqual(journalFile(), "")
        let onScreen = await ring.snapshot()
        let exported = await ring.allEntries()
        XCTAssertEqual(onScreen.map(\.raw), [])
        XCTAssertEqual(exported.map(\.raw), [])
    }

    /// A reader open on a note the keyboard no longer holds hears of the clear too, once the
    /// number has moved.
    func testEveryClearIsSignalledToTheKeyboard() async throws {
        try requireContainer()
        XCTAssertEqual(VoiceNoteKeyboardDeliveryStore.appGroup?.allDeliveries(), [])
        let before = ClearHistory.currentNumber() ?? 0
        let signalled = expectation(description: "voiceNoteResultReady")
        signalled.assertForOverFulfill = false
        DarwinNotificationCenter.addObserver(for: DarwinNotificationName.voiceNoteResultReady) {
            XCTAssertEqual(ClearHistory.currentNumber(), before + 1)
            signalled.fulfill()
        }
        defer { DarwinNotificationCenter.addObserver(for: DarwinNotificationName.voiceNoteResultReady) {} }

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())

        await fulfillment(of: [signalled], timeout: 3)
    }

    /// The line a note too short for its mode leaves holds its transcript too.
    func testASkippedModeLeavesNothingAfterTheClear() async throws {
        try requireContainer()
        let mode = try XCTUnwrap(VoiceNoteSettings.load().mode.smartMode)
        let number = ClearHistory.currentNumber() ?? 0
        await PolishCoordinator.shared.recordSkippedForLength(mode, raw: "Oui", clearNumber: number)
        XCTAssertEqual(journal().map(\.raw), ["Oui"])

        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
        await PolishCoordinator.shared.recordSkippedForLength(mode, raw: "Oui", clearNumber: number)
        XCTAssertEqual(journalFile(), "")
    }

    // MARK: - The result

    /// Clears the history while it writes the summary, or does not.
    private final class ClearingEngine: PolishEngineProtocol, @unchecked Sendable {
        let identifier = "clearing"
        let clear: @MainActor () -> Void
        init(clear: @escaping @MainActor () -> Void) { self.clear = clear }
        func polish(raw: String, targetLanguage: SupportedLanguage, task: PolishTask) async throws -> String {
            await clear()
            return "On se retrouve demain midi devant la gare avec les billets."
        }
    }

    /// The history file could not be written during the clear, so the note is still there when
    /// its Smart Mode ends.
    func testARunThatEndsAfterAPartialClearStoresNoResult() async throws {
        try requireContainer()
        turnHistoryAndProOn()
        let file = try XCTUnwrap(TranscriptionHistoryStore.defaultFileURL)
        func setReadable(_ readable: Bool) {
            try? FileManager.default.setAttributes([.posixPermissions: readable ? 0o600 : 0], ofItemAtPath: file.path)
        }
        let service = PolishCoordinator.shared.voiceNoteService
        defer {
            setReadable(true)
            PolishCoordinator.shared.voiceNoteService = service
        }
        for clears in [false, true] {
            let noteID = saveNote(transcript)
            PolishCoordinator.shared.voiceNoteService = PolishService(sink: PolishMetricsRing(), engine: ClearingEngine {
                guard clears else { return }
                setReadable(false)
                XCTAssertEqual(VoiceNoteProcessor.shared.clearHistory(), .someLeft)
                setReadable(true)
            }, now: Date.init)

            let ended = await VoiceNoteProcessor.shared.runSmartMode(noteID: noteID, source: source(), trigger: .open)

            XCTAssertEqual(ended?.attempt.action, .success)
            let record = try XCTUnwrap(TranscriptionHistoryStore.shared.record(id: noteID), "the note is still there")
            XCTAssertEqual(record.summary != nil, !clears)
        }
    }

    // MARK: - The card

    private func turnHistoryAndProOn() {
        let forced = PremiumFlags.debugProEntitlementForced
        let switches = ProFeatureSwitches.shared
        let (historyWasOn, notesWereOn) = (switches.isOn(.history), switches.isOn(.voiceNotes))
        addTeardownBlock { @MainActor in
            _ = VoiceNoteProcessor.shared.clearHistory()
            switches.set(.history, isOn: historyWasOn)
            switches.set(.voiceNotes, isOn: notesWereOn)
            PremiumFlags.debugProEntitlementForced = forced
        }
        PremiumFlags.debugProEntitlementForced = true
        switches.set(.history, isOn: true)
        switches.set(.voiceNotes, isOn: true)
    }

    private func card(of noteID: UUID) -> VoiceNoteCardView {
        VoiceNoteCardView(noteID: noteID, isActive: true, engineState: { .available })
    }

    private func saveNote(_ transcript: String) -> UUID {
        let record = TranscriptionRecord(id: UUID(), text: transcript, language: "fr", durationSeconds: 30,
                                         sttProvider: SpeechEngine.parakeet.rawValue, source: .sharedFile)
        XCTAssertNotNil(TranscriptionHistoryStore.shared.saveToFile(record))
        return record.id
    }

    /// What the card draws and hands to its button.
    private func content(of noteID: UUID) throws -> VoiceNoteCardView.Content {
        let resolution = VoiceNoteCardView.resolution(
            of: noteID, history: .shared, queue: VoiceNoteQueueStore.shared.queue)
        var content: VoiceNoteCardView.Content?
        if case .result(let result) = resolution { content = result }
        return try XCTUnwrap(content)
    }

    /// "Try again" is touched, and the history cleared before its task has had a turn. The
    /// function is the one the button calls; the touch itself is not played.
    func testTryAgainTouchedJustBeforeTheClearLeavesNothingInTheJournal() async throws {
        try requireContainer()
        turnHistoryAndProOn()
        // The second is under the floor of its mode, whose skip leaves the transcript too.
        for text in [transcript, "Bonjour à tous, nous commençons demain matin avec toute l'équipe."] {
            for clears in [false, true] {
                let noteID = saveNote(text)
                let content = try content(of: noteID)
                let number = ClearHistory.currentNumber()

                let retry = card(of: noteID).tryAgain(content)
                XCTAssertTrue(journal().isEmpty, "the retry has not started yet")
                if clears { XCTAssertNil(VoiceNoteProcessor.shared.clearHistory()) }
                await retry.value

                if clears {
                    XCTAssertEqual(journalFile(), "", "the transcript is back after the clear")
                } else {
                    XCTAssertEqual(Set(journal().map(\.raw)), [text])
                    XCTAssertEqual(Set(journal().map(\.clearNumber)), [number])
                }
                PolishEventStore.clear()
            }
        }
    }

    /// The card skips the mode of a short note itself, on a transcript read before the clear.
    func testAModeTheCardSkipsLeavesNothingAfterTheClear() async throws {
        try requireContainer()
        turnHistoryAndProOn()
        for clears in [false, true] {
            let noteID = saveNote("Oui")
            let shortNote = card(of: noteID)
            let content = try content(of: noteID)
            if clears { XCTAssertNil(VoiceNoteProcessor.shared.clearHistory()) }
            await shortNote.summariseIfNeeded(content)
            if clears {
                XCTAssertEqual(journalFile(), "", "the transcript is back after the clear")
            } else {
                XCTAssertEqual(journal().map(\.raw), ["Oui"])
            }
        }
    }

    /// The same skip by a card on screen, when nothing is cleared.
    func testACardOnScreenThatSkipsItsModeWritesUnderTheCurrentNumber() async throws {
        try requireContainer()
        turnHistoryAndProOn()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        for number in [nil, 3] {
            AppGroup.defaults.set(number, forKey: SharedKeys.clearNumber)
            PolishEventStore.clear()
            window.rootViewController = UIHostingController(rootView: card(of: saveNote("Oui"))
                .environmentObject(TranscriptionHistoryStore.shared))
            window.isHidden = false
            try await ScreenWait().until("the skip is in the journal") { !journal().isEmpty }
            XCTAssertEqual(journal().map(\.raw), ["Oui"])
            XCTAssertEqual(journal().map(\.clearNumber), [number])
        }
    }
}
