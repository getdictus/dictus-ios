// DictusAppTests/ClearedDictationHandoffTests.swift
// "Clear history" while the keyboard has a dictation, seen from DictusApp (#1441).
import XCTest
@testable import DictusCore
@testable import DictusApp

/// WHY a hosted app test: what a launch, the hand-off's timer and the keyboard's report do is
/// decided by `DictationCoordinator`. The keyboard's half is played by the same App Group
/// calls it makes: its target has no test bundle.
@MainActor
final class ClearedDictationHandoffTests: XCTestCase {

    private let coordinator = DictationCoordinator.shared
    private let defaults = AppGroup.defaults
    private var pastes: Any?
    private let policy = TranscriptionLanguagePolicy(
        mode: .followKeyboard, keyboardLanguage: .french, engine: .parakeet, modelIdentifier: "parakeet-tdt-0.6b-v3")

    override func setUp() async throws {
        pastes = defaults.object(forKey: SharedKeys.keyboardPasteTranscription)
        defaults.set(true, forKey: SharedKeys.keyboardPasteTranscription)
        reset()
    }

    override func tearDown() async throws {
        reset()
        coordinator.resetStatus()
        defaults.set(pastes, forKey: SharedKeys.keyboardPasteTranscription)
    }

    private func reset() {
        coordinator.endPolishHandoff(abandonedAs: nil)
        UnclaimedHandoff.withdraw(in: defaults)
        PendingDictationChannel.clear()
        RecoveredTranscriptionChannel.clear()
        PolishedTextChannel.clear()
        coordinator.lastResult = nil
        for key in [SharedKeys.clearNumber, SharedKeys.historyClearedAt, SharedKeys.lastTranscription,
                    SharedKeys.lastTranscriptionTimestamp, SharedKeys.lastTranscriptionUptime,
                    SharedKeys.lastTranscriptionClearNumber, SharedKeys.lastPolishedHandoffToken] {
            defaults.removeObject(forKey: key)
        }
    }

    // MARK: - The two processes

    /// - Parameter age: how long ago, on both clocks.
    private func handOff(_ text: String, age: TimeInterval = 0) {
        coordinator.handOffToKeyboard(
            transcript: DictationTranscript(engine: text, corrected: text), languagePolicy: policy,
            smartMode: SmartModeResolution(mode: nil), audioDuration: 3, session: coordinator.dictationGeneration)
        defaults.set(SharedInstant.now.date - age, forKey: SharedKeys.lastTranscriptionTimestamp)
        defaults.set(SharedInstant.now.uptime - age, forKey: SharedKeys.lastTranscriptionUptime)
    }

    /// The keyboard takes the hand-off, `age` seconds ago.
    private func claim(age: TimeInterval = 0) throws -> PendingDictation {
        let raw = try XCTUnwrap(UnclaimedHandoff.waitingRaw())
        let pending = PendingDictation(
            raw: raw, policy: policy, recordingDuration: 3, documentIdentifier: "field",
            claimedAt: SharedInstant.now.date - age, claimedUptime: SharedInstant.now.uptime - age,
            clearNumber: defaults.object(forKey: SharedKeys.lastTranscriptionClearNumber) as? Int)
        defaults.removeObject(forKey: SharedKeys.lastTranscription)
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionPolicy)
        PendingDictationChannel.store(pending)
        return pending
    }

    /// The keyboard ends it, as its `finish` does.
    private func end(_ ending: PolishedTextChannel.Ending, of pending: PendingDictation, token: String?) {
        XCTAssertTrue(PendingDictationChannel.conclude(pending), "the keyboard keeps the right to end it")
        PolishedTextChannel.record(ending, clearNumber: pending.clearNumber)
        RecoveredTranscriptionChannel.note(ending, clearNumber: pending.clearNumber)
        defaults.set(token, forKey: SharedKeys.lastPolishedHandoffToken)
    }

    private func sharedTexts() -> [String] {
        [SharedKeys.lastTranscription, SharedKeys.lastTranscriptionEngineRaw, SharedKeys.lastPolishedTranscription]
            .filter { defaults.string(forKey: $0) != nil }
    }

    /// What `DictationCoordinator.init` does with what is left in the App Group.
    private func relaunch() {
        coordinator.endPolishHandoff(abandonedAs: nil)
        coordinator.lastResult = nil
        coordinator.sweepExpiredPendingDictation()
        coordinator.showWaitingTranscriptionAtLaunch()
    }

    private func assertNothingLeft(_ name: String, line: UInt = #line) {
        XCTAssertEqual(sharedTexts(), [], name, line: line)
        XCTAssertNil(coordinator.lastResult, "Home: \(name)", line: line)
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(pastes: true), .none, "pill: \(name)", line: line)
        XCTAssertEqual(RecoveredTranscriptionChannel.offer(pastes: false), .none, "banner: \(name)", line: line)
    }

    private func clearHistory() {
        XCTAssertNil(VoiceNoteProcessor.shared.clearHistory())
    }

    // MARK: - DictusApp dies

    /// The keyboard finishes while DictusApp is dead. Its next launch deletes the text before
    /// Home, the banner or the pill can show it.
    func testTheNextLaunchDeletesWhatTheKeyboardFinishedAlone() throws {
        for ending in [PolishedTextChannel.Ending.inserted("Bonjour."), .refused("Bonjour.")] {
            reset()
            handOff("Bonjour.")
            let pending = try claim()
            clearHistory()
            coordinator.endPolishHandoff(abandonedAs: nil)
            end(ending, of: pending, token: nil)

            relaunch()

            assertNothingLeft(ending.logOutcome)
        }
    }

    /// PR #1369, J-5m2. No keyboard took it, and DictusApp died before its timer fired.
    func testARelaunchDeletesAHandOffNoKeyboardTook() async throws {
        for age in [2.0, 10] {
            reset()
            handOff("Bonjour.")
            clearHistory()
            defaults.set(SharedInstant.now.date - age, forKey: SharedKeys.lastTranscriptionTimestamp)
            defaults.set(SharedInstant.now.uptime - age, forKey: SharedKeys.lastTranscriptionUptime)

            relaunch()

            if age < UnclaimedHandoff.autoTypeWindow {
                XCTAssertEqual(UnclaimedHandoff.waitingRaw(), "Bonjour.", "a keyboard may still type it")
                for _ in 0..<800 where !sharedTexts().isEmpty { try await Task.sleep(for: .milliseconds(10)) }
            }
            assertNothingLeft("relaunched after \(age) s")
        }
    }

    // MARK: - DictusApp's timer

    /// J-5mz. The keyboard took the text late: DictusApp's timer runs out first, and the claim
    /// is still good. The clear left it to the keyboard, which types it.
    func testTheTimerLeavesAClaimThatIsStillGood() throws {
        handOff("Bonjour.")
        let pending = try claim(age: 1)
        clearHistory()

        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertEqual(PendingDictationChannel.current, pending)
        end(.inserted("Bonjour."), of: pending, token: nil)
        coordinator.polishHandoffFinished()
        assertNothingLeft("typed after the timer")
    }

    /// The same claim, once expired: it goes, and is not offered.
    func testTheTimerDeletesAnExpiredClaim() throws {
        handOff("Bonjour.")
        _ = try claim(age: 1)
        clearHistory()
        PendingDictationChannel.clear()
        handOff("Bonjour.")
        defaults.removeObject(forKey: SharedKeys.lastTranscriptionClearNumber)
        _ = try claim(age: 60)

        coordinator.polishHandoffTimedOut(armedFor: coordinator.dictationGeneration)

        XCTAssertNil(PendingDictationChannel.current)
        XCTAssertNil(RecoveredTranscriptionChannel.current())
    }

    // MARK: - The next dictation

    /// Handed over before the keyboard ends the one from before the clear.
    func testTheNextDictationSurvivesTheEndOfTheOldOne() throws {
        handOff("Ancienne.")
        let oldToken = defaults.string(forKey: SharedKeys.handoffToken)
        let old = try claim()
        clearHistory()
        coordinator.endPolishHandoff(abandonedAs: "new-dictation")

        handOff("Nouvelle.")
        end(.inserted("Ancienne."), of: old, token: oldToken)
        coordinator.polishHandoffFinished()

        XCTAssertEqual(PolishedTextChannel.read(), .nothing, "the old text")
        XCTAssertEqual(UnclaimedHandoff.waitingRaw(), "Nouvelle.")
        XCTAssertEqual(coordinator.lastResult, "Nouvelle.")

        let new = try claim()
        end(.refused("Nouvelle !"), of: new, token: coordinator.polishHandoffToken)
        coordinator.polishHandoffFinished()
        XCTAssertEqual(coordinator.lastResult, "Nouvelle !")
        XCTAssertEqual(RecoveredTranscriptionChannel.current(), "Nouvelle !")
    }
}
