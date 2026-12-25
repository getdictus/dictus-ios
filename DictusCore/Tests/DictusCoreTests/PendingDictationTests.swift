// DictusCore/Tests/DictusCoreTests/PendingDictationTests.swift
// Tests for the record that keeps a raw transcription durable while the keyboard
// polishes it, and for the identity rule that decides whether the result may be
// typed (#361 decision 7).

import XCTest
@testable import DictusCore

final class PendingDictationTests: XCTestCase {

    private let fieldA = "1D6E6C1C-0000-0000-0000-000000000001"
    private let fieldB = "1D6E6C1C-0000-0000-0000-000000000002"

    private let policy = TranscriptionLanguagePolicy(
        mode: .explicit(.german),
        keyboardLanguage: .french,
        engine: .parakeet,
        modelIdentifier: "parakeet-tdt-0.6b-v3"
    )

    private func pending(
        documentIdentifier: String?,
        claimedAt: TimeInterval = 1_000
    ) -> PendingDictation {
        PendingDictation(
            raw: "bonjour tout le monde",
            policy: policy,
            recordingDuration: 4.2,
            documentIdentifier: documentIdentifier,
            claimedAt: claimedAt
        )
    }

    // MARK: - May this generation be typed

    func testSameDocumentMayBeInsertedInto() {
        XCTAssertTrue(pending(documentIdentifier: fieldA).mayInsert(into: fieldA, keyboardIsAttached: true))
    }

    func testDifferentDocumentIsRefused() {
        XCTAssertFalse(pending(documentIdentifier: fieldA).mayInsert(into: fieldB, keyboardIsAttached: true))
    }

    /// The suspended-generation case from #357 Q4: the keyboard came back somewhere
    /// else, and the host will not name the field it is now editing.
    func testUnknownCurrentDocumentIsRefused() {
        XCTAssertFalse(pending(documentIdentifier: fieldA).mayInsert(into: nil, keyboardIsAttached: true))
    }

    /// And the mirror image: the host would not name the field when the dictation was
    /// claimed, so there is nothing to compare against later.
    func testUnknownClaimedDocumentIsRefused() {
        XCTAssertFalse(pending(documentIdentifier: nil).mayInsert(into: fieldA, keyboardIsAttached: true))
    }

    /// Two unknowns are not a match. "We could not tell" must never read as "yes" on
    /// the path that types into somebody's message.
    func testTwoUnknownsAreNotAMatch() {
        XCTAssertFalse(pending(documentIdentifier: nil).mayInsert(into: nil, keyboardIsAttached: true))
    }

    // MARK: - Off screen, which identity alone could not see

    /// The `fe8223c` loss: `viewDidDisappear` at :39, `deinit` at :43, and an
    /// insertion at :41 into a keyboard that had already gone. The proxy went on
    /// answering with the same identifier throughout, so identity said yes.
    func testAKeyboardThatIsNoLongerOnScreenMayNotInsert() {
        XCTAssertFalse(
            pending(documentIdentifier: fieldA).mayInsert(into: fieldA, keyboardIsAttached: false)
        )
    }

    /// Attachment does not weaken the identity rule; it is an extra condition on top.
    func testAttachmentDoesNotExcuseTheWrongDocument() {
        XCTAssertFalse(
            pending(documentIdentifier: fieldA).mayInsert(into: fieldB, keyboardIsAttached: true)
        )
    }

    func testRecoveryAlsoRequiresAnAttachedKeyboard() {
        let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
        XCTAssertFalse(record.mayRecover(into: fieldA, keyboardIsAttached: false, now: 1_001))
    }

    /// The stage rule keeps asking about identity alone, deliberately: it is decided
    /// from `viewWillAppear`, before the view is reliably in a window, and folding
    /// attachment in there would drop the overlay on every controller rebuild.
    func testIdentityIsAvailableWithoutTheAttachmentQuestion() {
        XCTAssertTrue(pending(documentIdentifier: fieldA).addressesSameDocument(as: fieldA))
        XCTAssertFalse(pending(documentIdentifier: fieldA).addressesSameDocument(as: fieldB))
    }

    // MARK: - May a stranded raw still be recovered

    func testRecoveryInsideTheWindowIsAllowed() {
        let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
        XCTAssertTrue(record.mayRecover(into: fieldA, keyboardIsAttached: true, now: 1_000 + 29))
    }

    func testRecoveryAtTheWindowBoundaryIsAllowed() {
        let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
        XCTAssertTrue(record.mayRecover(into: fieldA, keyboardIsAttached: true, now: 1_000 + PendingDictation.recoveryWindow))
    }

    func testRecoveryPastTheWindowIsRefused() {
        let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
        XCTAssertFalse(record.mayRecover(into: fieldA, keyboardIsAttached: true, now: 1_000 + 31))
    }

    /// The window does not soften the identity rule — it is an extra condition on top
    /// of it, not an alternative to it.
    func testRecoveryIntoAnotherFieldIsRefusedEvenImmediately() {
        let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
        XCTAssertFalse(record.mayRecover(into: fieldB, keyboardIsAttached: true, now: 1_001))
    }

    func testExpiryFollowsTheSameWindow() {
        let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
        XCTAssertFalse(record.isExpired(now: 1_000 + PendingDictation.recoveryWindow))
        XCTAssertTrue(record.isExpired(now: 1_000 + PendingDictation.recoveryWindow + 1))
    }

    // MARK: - One ending (#933)

    /// At thirty seconds the keyboard is still at work on a long text.
    func testALongTextDoesNotExpireBeforeItsWatchdogs() {
        let record = PendingDictation(raw: String(repeating: "a", count: 1_000), policy: policy,
                                      recordingDuration: 60, documentIdentifier: fieldA, claimedAt: 1_000)
        XCTAssertFalse(record.isExpired(now: 1_000 + PolishTimeBudget.generationCeiling(forCharacters: 1_000)))
        XCTAssertFalse(record.isExpired(now: 1_000 + PolishTimeBudget.handoffCeiling(forCharacters: 1_000)))
        XCTAssertTrue(record.isExpired(now: 1_000 + PolishTimeBudget.handoffCeiling(forCharacters: 1_000) + 1))
    }

    /// An App Group of the test's own: a defaults suite and a folder.
    private func withAppGroup(_ body: (UserDefaults, URL) throws -> Void) throws {
        let suite = "dictus.tests.pendingDictation"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let container = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: container)
        }
        try body(defaults, container)
    }

    /// What `KeyboardPolishCoordinator` does when a result comes back, then when its watchdog
    /// fires. That target has no test bundle, so its two calls are repeated here.
    private func lateResult(_ record: PendingDictation, _ defaults: UserDefaults, _ container: URL) {
        guard PendingDictationChannel.conclude(record, in: defaults, container: container) else { return }
        RecoveredTranscriptionChannel.note(.refused(record.raw), in: defaults)
    }

    private func lateWatchdog(_ record: PendingDictation, _ defaults: UserDefaults, _ container: URL) {
        guard PendingDictationChannel.conclude(record, in: defaults, container: container) else { return }
        RecoveredTranscriptionChannel.note(unfinished: record, in: defaults)
    }

    func testAfterTheSweepALateResultOrWatchdogOffersNothingAgain() throws {
        for late in [lateResult, lateWatchdog] {
            try withAppGroup { defaults, container in
                let record = pending(documentIdentifier: fieldA)
                PendingDictationChannel.store(record, in: defaults)
                XCTAssertTrue(PendingDictationChannel.conclude(record, in: defaults, container: container))
                RecoveredTranscriptionChannel.note(unfinished: record, in: defaults)
                XCTAssertNotNil(RecoveredTranscriptionChannel.take(in: defaults), "the user pastes it")

                late(record, defaults, container)

                XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults))
            }
        }
    }

    func testAfterTheSweepALateResultOrWatchdogLeavesTheUnappliedModeInPlace() throws {
        let mode = try XCTUnwrap(SmartModeCatalogue.builtIns.first)
        for late in [lateResult, lateWatchdog] {
            try withAppGroup { defaults, container in
                let record = PendingDictation(raw: "bonjour", policy: policy, smartMode: mode, recordingDuration: 4,
                                              documentIdentifier: fieldA, claimedAt: 1_000)
                PendingDictationChannel.store(record, in: defaults)
                XCTAssertTrue(PendingDictationChannel.conclude(record, in: defaults, container: container))
                RecoveredTranscriptionChannel.note(unfinished: record, in: defaults)

                late(record, defaults, container)

                XCTAssertEqual(RecoveredTranscriptionChannel.unappliedMode(in: defaults)?.identifier, mode.id)
                XCTAssertNil(RecoveredTranscriptionChannel.pasteable(in: defaults))
            }
        }
    }

    /// Everyone reads the record before anyone has removed it: still one ending.
    func testCallersAtTheSameMomentGetOneEnding() throws {
        try withAppGroup { defaults, container in
            for round in 0..<100 {
                let record = pending(documentIdentifier: fieldA, claimedAt: 1_000 + Double(round))
                PendingDictationChannel.store(record, in: defaults)
                let lock = NSLock()
                var endings = 0
                DispatchQueue.concurrentPerform(iterations: 8) { _ in
                    guard PendingDictationChannel.conclude(record, in: defaults, container: container) else { return }
                    lock.withLock { endings += 1 }
                }
                XCTAssertEqual(endings, 1)
            }
        }
    }

    /// The marker is what decides, even against a record read before its removal showed.
    func testARecordStillReadableAfterItsEndingEndsNothing() throws {
        try withAppGroup { defaults, container in
            let record = pending(documentIdentifier: fieldA)
            PendingDictationChannel.store(record, in: defaults)
            XCTAssertTrue(PendingDictationChannel.conclude(record, in: defaults, container: container))
            PendingDictationChannel.store(record, in: defaults)
            XCTAssertFalse(PendingDictationChannel.conclude(record, in: defaults, container: container))
        }
    }

    /// DictusApp killed after its marker and before the text: its next launch finishes.
    func testTheAppFinishesAnEndingItsDeathCutShort() throws {
        try withAppGroup { defaults, container in
            let record = pending(documentIdentifier: fieldA)
            PendingDictationChannel.store(record, in: defaults)
            XCTAssertTrue(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))
            // Only the marker survives, with the record its death left behind.
            RecoveredTranscriptionChannel.clear(in: defaults)
            PendingDictationChannel.store(record, in: defaults)

            XCTAssertFalse(PendingDictationChannel.conclude(record, in: defaults, container: container), "the keyboard")
            XCTAssertTrue(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))

            XCTAssertNotNil(RecoveredTranscriptionChannel.pasteable(in: defaults))
            XCTAssertNil(PendingDictationChannel.current(in: defaults))
        }
    }

    /// At no moment is the text in neither place, so no death can lose it.
    func testTheRecordGoesOnlyOnceTheTextIsOffered() throws {
        try withAppGroup { defaults, container in
            let record = pending(documentIdentifier: fieldA)
            PendingDictationChannel.store(record, in: defaults)
            var changes = 0
            var inNeither = 0
            let observer = NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: defaults, queue: nil
            ) { _ in
                changes += 1
                if PendingDictationChannel.current(in: defaults) == nil,
                   RecoveredTranscriptionChannel.current(in: defaults) == nil { inNeither += 1 }
            }
            defer { NotificationCenter.default.removeObserver(observer) }

            XCTAssertTrue(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))

            XCTAssertGreaterThan(changes, 1)
            XCTAssertEqual(inNeither, 0)
        }
    }

    /// The keyboard claims the next dictation after the app has checked the record of this one,
    /// and before the app drops it.
    func testAnEndingLeavesANewerDictationInPlace() throws {
        try withAppGroup { defaults, container in
            let record = pending(documentIdentifier: fieldA)
            let next = pending(documentIdentifier: fieldA, claimedAt: record.claimedAt + 1)
            PendingDictationChannel.store(record, in: defaults)
            var isClaimed = false
            let observer = NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: defaults, queue: nil
            ) { _ in
                guard !isClaimed, RecoveredTranscriptionChannel.current(in: defaults) != nil else { return }
                isClaimed = true
                PendingDictationChannel.store(next, in: defaults)
            }
            defer { NotificationCenter.default.removeObserver(observer) }

            XCTAssertTrue(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))

            XCTAssertTrue(isClaimed)
            XCTAssertEqual(PendingDictationChannel.current(in: defaults), next)
            XCTAssertTrue(PendingDictationChannel.conclude(next, in: defaults, container: container), "it can still be typed")
        }
    }

    /// The keyboard may have typed the text.
    func testTheAppNeverTakesOverAnEndingOfTheKeyboard() throws {
        try withAppGroup { defaults, container in
            let record = pending(documentIdentifier: fieldA)
            PendingDictationChannel.store(record, in: defaults)
            XCTAssertTrue(PendingDictationChannel.conclude(record, in: defaults, container: container))
            PendingDictationChannel.store(record, in: defaults)

            XCTAssertFalse(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))
            XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults))
        }
    }

    // MARK: - A keyboard killed between its marker and the record's removal

    /// Leaves the keyboard's marker, `age` seconds old, and the record beside it.
    private func leaveOrphan(_ record: PendingDictation, markerAge age: TimeInterval = 0,
                             _ defaults: UserDefaults, _ container: URL) throws {
        PendingDictationChannel.store(record, in: defaults)
        XCTAssertTrue(PendingDictationChannel.conclude(record, in: defaults, container: container))
        PendingDictationChannel.store(record, in: defaults)
        let folder = container.appendingPathComponent("DictationEndings")
        for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
            try FileManager.default.setAttributes(
                [.creationDate: Date().addingTimeInterval(-age)], ofItemAtPath: folder.appendingPathComponent(name).path)
        }
    }

    /// After a day too: clearing old markers must not take the one that says the keyboard may
    /// have typed this text.
    func testAnExpiredRecordTheKeyboardEndedGoesWithNoOffer() throws {
        for markerAge in [0, 90_000] as [TimeInterval] {
            for isApp in [true, false] {
                try withAppGroup { defaults, container in
                    let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
                    try leaveOrphan(record, markerAge: markerAge, defaults, container)

                    let isEnded = isApp
                        ? PendingDictationChannel.offerUnfinished(record, in: defaults, container: container)
                        : PendingDictationChannel.conclude(record, in: defaults, container: container)

                    let label = "markerAge=\(markerAge) app=\(isApp)"
                    XCTAssertFalse(isEnded, label)
                    XCTAssertNil(PendingDictationChannel.current(in: defaults), label)
                    XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults), label)
                }
            }
        }
    }

    func testARecordTheKeyboardEndedStaysUntilItExpires() throws {
        try withAppGroup { defaults, container in
            let record = pending(documentIdentifier: fieldA, claimedAt: Date().timeIntervalSince1970)
            try leaveOrphan(record, defaults, container)

            XCTAssertFalse(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))
            XCTAssertFalse(PendingDictationChannel.conclude(record, in: defaults, container: container))

            XCTAssertEqual(PendingDictationChannel.current(in: defaults), record)
            XCTAssertNil(RecoveredTranscriptionChannel.current(in: defaults))
        }
    }

    /// DictusApp's own marker, also a day old: the keyboard leaves the record, the app finishes.
    func testAnExpiredRecordTheAppEndedIsStillFinishedByTheApp() throws {
        for markerAge in [0, 90_000] as [TimeInterval] {
            try withAppGroup { defaults, container in
                let record = pending(documentIdentifier: fieldA, claimedAt: 1_000)
                PendingDictationChannel.store(record, in: defaults)
                XCTAssertTrue(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))
                RecoveredTranscriptionChannel.clear(in: defaults)
                PendingDictationChannel.store(record, in: defaults)
                let marker = container.appendingPathComponent("DictationEndings/\(String(record.claimedAt.bitPattern, radix: 16))")
                try FileManager.default.setAttributes(
                    [.creationDate: Date().addingTimeInterval(-markerAge)], ofItemAtPath: marker.path)

                XCTAssertFalse(PendingDictationChannel.conclude(record, in: defaults, container: container))
                XCTAssertEqual(PendingDictationChannel.current(in: defaults), record)
                XCTAssertTrue(PendingDictationChannel.offerUnfinished(record, in: defaults, container: container))

                XCTAssertNotNil(RecoveredTranscriptionChannel.current(in: defaults))
                XCTAssertNil(PendingDictationChannel.current(in: defaults))
            }
        }
    }

    /// DictusApp killed after the text and before the record, and the user pastes meanwhile.
    func testATextPastedBeforeTheNextLaunchIsNotOfferedAgain() throws {
        try withAppGroup { defaults, container in
            let record = pending(documentIdentifier: fieldA)
            PendingDictationChannel.store(record, in: defaults)
            RecoveredTranscriptionChannel.note(unfinished: record, in: defaults)
            XCTAssertNotNil(RecoveredTranscriptionChannel.take(in: defaults))
            XCTAssertNil(PendingDictationChannel.current(in: defaults))

            // Another dictation's record is not this text's to drop.
            RecoveredTranscriptionChannel.note(unfinished: record, in: defaults)
            let next = pending(documentIdentifier: fieldA, claimedAt: record.claimedAt + 1)
            PendingDictationChannel.store(next, in: defaults)
            RecoveredTranscriptionChannel.clear(in: defaults)
            XCTAssertEqual(PendingDictationChannel.current(in: defaults), next)
        }
    }

    /// No container, or no room for a marker: the record decides alone, and no text is lost.
    func testWithoutAMarkerTheRecordStillDecides() throws {
        try withAppGroup { defaults, container in
            try Data().write(to: container)
            for (index, place) in [nil, container].enumerated() {
                let record = pending(documentIdentifier: fieldA, claimedAt: Double(index))
                PendingDictationChannel.store(record, in: defaults)
                XCTAssertTrue(PendingDictationChannel.conclude(record, in: defaults, container: place))
                XCTAssertFalse(PendingDictationChannel.conclude(record, in: defaults, container: place))
            }
        }
    }

    // MARK: - Crossing the App Group

    func testRecordSurvivesEncodingIntact() throws {
        let original = pending(documentIdentifier: fieldA, claimedAt: 1_724_400_000)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PendingDictation.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    /// The policy is the part that must not be re-derived on the far side: the
    /// keyboard toolbar is where a mid-transcription language change comes from, and
    /// re-reading the live setting there is the #226 bug returning.
    func testPolicySurvivesTheCrossingWithItsExplicitMode() throws {
        let data = try JSONEncoder().encode(pending(documentIdentifier: fieldA))
        let decoded = try JSONDecoder().decode(PendingDictation.self, from: data)
        XCTAssertEqual(decoded.policy.mode, .explicit(.german))
        XCTAssertEqual(decoded.policy.keyboardLanguage, .french)
        XCTAssertEqual(decoded.policy.engine, .parakeet)
        XCTAssertEqual(decoded.policy.modelIdentifier, "parakeet-tdt-0.6b-v3")
    }

    func testRecordWithNoDocumentIdentifierRoundTrips() throws {
        let data = try JSONEncoder().encode(pending(documentIdentifier: nil))
        let decoded = try JSONDecoder().decode(PendingDictation.self, from: data)
        XCTAssertNil(decoded.documentIdentifier)
    }

    // MARK: - The armed Smart Mode crosses with it (#79)

    /// The whole record travels, not its identifier: the keyboard applies the mode
    /// the dictation was started under, with no lookup and no re-read.
    func testTheArmedModeSurvivesTheCrossingWithItsPromptAndItsContract() throws {
        let armed = SmartModeCatalogue.translate(to: .english)
        let record = PendingDictation(
            raw: "salut ça va",
            policy: policy,
            smartMode: armed,
            recordingDuration: 4.2,
            documentIdentifier: fieldA
        )
        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(PendingDictation.self, from: data)
        XCTAssertEqual(decoded.smartMode?.id, "translate.en")
        XCTAssertEqual(decoded.smartMode?.contract.outputLanguage, .fixed(.english))
        XCTAssertEqual(decoded.smartMode?.prompt, armed.prompt)
    }

    func testNormalIsTheAbsenceOfAMode() throws {
        let data = try JSONEncoder().encode(pending(documentIdentifier: fieldA))
        let decoded = try JSONDecoder().decode(PendingDictation.self, from: data)
        XCTAssertNil(decoded.smartMode)
    }

    /// A record written by a build that predates the field decodes with no mode, so
    /// a keyboard that upgrades mid-dictation runs the free polish — which is what
    /// that dictation was started under anyway.
    func testARecordWrittenBeforeTheFieldExistedStillDecodes() throws {
        let encodedPolicy = try JSONEncoder().encode(policy)
        let legacy: [String: Any] = [
            "raw": "bonjour tout le monde",
            "policy": try JSONSerialization.jsonObject(with: encodedPolicy),
            "recordingDuration": 4.2,
            "documentIdentifier": fieldA,
            "claimedAt": 1_000
        ]
        let data = try JSONSerialization.data(withJSONObject: legacy)
        let decoded = try JSONDecoder().decode(PendingDictation.self, from: data)
        XCTAssertNil(decoded.smartMode)
        // Same argument for the skip notice added in #423: the worst case is a lost
        // transient sentence, never a lost dictation.
        XCTAssertNil(decoded.skippedSmartMode)
        XCTAssertEqual(decoded.raw, "bonjour tout le monde")
    }

    // MARK: - The skipped mode (#423)

    /// It has to survive the round trip, because the record is what carries the fact
    /// from the claim to the moment after the insertion, when the sentence is shown.
    func testASkippedModeSurvivesTheRecordsCoding() throws {
        let record = PendingDictation(
            raw: "bonjour",
            policy: policy,
            skippedSmartMode: SmartModeSkipNotice(
                modeIdentifier: "translate.en", modeDisplayName: "\u{2192} EN", reason: .switchedOff
            ),
            recordingDuration: 1,
            documentIdentifier: fieldA
        )
        let decoded = try JSONDecoder().decode(
            PendingDictation.self, from: JSONEncoder().encode(record)
        )
        XCTAssertEqual(decoded, record)
        XCTAssertEqual(decoded.skippedSmartMode?.modeIdentifier, "translate.en")
    }

    // MARK: - What the recovery path types (#391)

    /// The third insertion site: a record carrying an armed mode is a dictation whose
    /// transformation never ran, and typing its raw would insert French under "→ EN".
    func testARecordCarryingAModeIsNotInsertedOnRecovery() {
        let armed = SmartModeCatalogue.translate(to: .english)
        let record = PendingDictation(
            raw: "salut ça va",
            policy: policy,
            smartMode: armed,
            recordingDuration: 4.2,
            documentIdentifier: fieldA
        )
        XCTAssertEqual(record.recovery, .refuse(armed))
    }

    /// Normal recovers as it always did: the raw, tailed like the other insertion sites.
    func testARecordWithNoModeIsInsertedTailedOnRecovery() {
        let record = pending(documentIdentifier: fieldA)
        XCTAssertEqual(record.recovery, .insert(DictationTail.apply(record.raw, policy: policy)))
        XCTAssertEqual(record.recovery, .insert("bonjour tout le monde. "))
    }
}
