// DictusCore/Tests/DictusCoreTests/HostFieldPolicyTrackerTests.swift
// Tests for #1004: WhatsApp turns its field to autocorrectionType.no after an
// @ mention, and Dictus must keep the policy the field had before the mention.
// And for #1127: the same switch after an iOS paste, with no mention in the text.

import XCTest
@testable import DictusCore

final class HostFieldPolicyTrackerTests: XCTestCase {

    private let prose = HostFieldTraits()
    private let noAutocorrect = HostFieldTraits(autocorrectionDisabled: true)
    /// What WhatsApp holds right after a mention is picked (device log, build b85eeb31).
    private let mentionText = "@\u{2068}Kevin LAGE\u{2069} "
    private let document = "doc-1"
    /// A tweet pasted with iOS's own Paste, as the proxy shows it (simulator, #1127).
    private let pastedText = "Je tape Voici un tweet. Lien : https://x.com/getdictus/status/1862000000000000000 et la fin."

    // MARK: - The issue's target

    func testMentionThenAutocorrectionNoKeepsAutocorrectOn() {
        var tracker = HostFieldPolicyTracker()
        XCTAssertTrue(tracker.policy(for: prose, document: document, text: "").autocorrectAllowed)
        _ = tracker.policy(for: prose, document: document, text: mentionText)

        let policy = tracker.policy(for: noAutocorrect, document: document, text: mentionText)

        XCTAssertTrue(policy.autocorrectAllowed)
        XCTAssertTrue(policy.suggestionsAllowed)
        XCTAssertEqual(policy.reason, "default (autocorrectionType.no after a mention, ignored)")
    }

    // MARK: - #1127: a paste, then the host turns autocorrection off

    func testPasteThenAutocorrectionNoKeepsAutocorrectOn() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "Je tape ")
        _ = tracker.policy(for: prose, document: document, text: pastedText)

        let policy = tracker.policy(for: noAutocorrect, document: document, text: pastedText)

        XCTAssertTrue(policy.autocorrectAllowed)
        XCTAssertTrue(policy.suggestionsAllowed)
        XCTAssertEqual(policy.reason, "default (autocorrectionType.no mid-field, ignored)")
    }

    func testPasteThenAutocorrectionAndSpellCheckingNoKeepsAutocorrectOn() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "Je tape ")
        let both = HostFieldTraits(autocorrectionDisabled: true, spellCheckingDisabled: true)

        let policy = tracker.policy(for: both, document: document, text: pastedText)

        XCTAssertTrue(policy.autocorrectAllowed)
        XCTAssertTrue(policy.suggestionsAllowed)
    }

    func testPasteHoldLastsForTheRestOfTheMessage() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "Je tape ")
        _ = tracker.policy(for: noAutocorrect, document: document, text: pastedText)

        let later = tracker.policy(for: noAutocorrect, document: document, text: pastedText + " bonjour merci ")

        XCTAssertTrue(later.autocorrectAllowed)
    }

    func testFieldThatIsNoFromFocusStaysOffAfterAPaste() {
        var tracker = HostFieldPolicyTracker()
        XCTAssertFalse(tracker.policy(for: noAutocorrect, document: document, text: "").autocorrectAllowed)

        let policy = tracker.policy(for: noAutocorrect, document: document, text: pastedText)

        XCTAssertFalse(policy.autocorrectAllowed)
        XCTAssertFalse(policy.suggestionsAllowed)
    }

    func testSecureFieldStaysOffAfterAPaste() {
        let secureCases = [
            HostFieldTraits(autocorrectionDisabled: true, isSecureEntry: true),
            HostFieldTraits(content: .password, autocorrectionDisabled: true),
            HostFieldTraits(content: .oneTimeCode, autocorrectionDisabled: true),
            HostFieldTraits(isSecureEntry: true)
        ]
        for secure in secureCases {
            var tracker = HostFieldPolicyTracker()
            _ = tracker.policy(for: prose, document: document, text: "")

            let policy = tracker.policy(for: secure, document: document, text: pastedText)

            XCTAssertFalse(policy.autocorrectAllowed, "\(secure)")
            XCTAssertFalse(policy.suggestionsAllowed, "\(secure)")
        }
    }

    func testSwitchThatAlsoChangesTheKeyboardTypeIsHonoured() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")
        let urlField = HostFieldTraits(keyboard: .url, autocorrectionDisabled: true)

        XCTAssertFalse(tracker.policy(for: urlField, document: document, text: pastedText).autocorrectAllowed)
    }

    func testHoldSurvivesWhenTheMentionLeavesTheContextWindow() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")
        _ = tracker.policy(for: noAutocorrect, document: document, text: mentionText)

        let later = tracker.policy(for: noAutocorrect, document: document, text: "plus loin dans le message ")

        XCTAssertTrue(later.autocorrectAllowed)
    }

    func testSpellCheckingSwitchedOffWithTheMentionIsIgnoredToo() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")
        let both = HostFieldTraits(autocorrectionDisabled: true, spellCheckingDisabled: true)

        XCTAssertTrue(tracker.policy(for: both, document: document, text: mentionText).autocorrectAllowed)
    }

    func testMessageSentReleasesTheHold() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")
        _ = tracker.policy(for: noAutocorrect, document: document, text: mentionText)
        // WhatsApp empties the field on send and turns autocorrection back on.
        XCTAssertTrue(tracker.policy(for: prose, document: document, text: "").autocorrectAllowed)

        // A later mid-field `.no` is ignored again, mention or not (#1127).
        let later = tracker.policy(for: noAutocorrect, document: document, text: "abc")
        XCTAssertTrue(later.autocorrectAllowed)
        XCTAssertEqual(later.reason, "default (autocorrectionType.no mid-field, ignored)")
    }

    // MARK: - What stays off

    func testFieldThatIsNoFromTheStartStaysOff() {
        var tracker = HostFieldPolicyTracker()
        XCTAssertFalse(tracker.policy(for: noAutocorrect, document: document, text: "").autocorrectAllowed)

        let policy = tracker.policy(for: noAutocorrect, document: document, text: mentionText)

        XCTAssertFalse(policy.autocorrectAllowed)
        XCTAssertFalse(policy.suggestionsAllowed)
    }

    /// Was `testMidFieldNoWithoutAMentionIsHonoured` until #1127: Apple's keyboard keeps
    /// autocorrecting when a host turns the field to `.no` mid-field, mention or not.
    func testMidFieldNoWithoutAMentionKeepsThePolicy() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")

        XCTAssertTrue(tracker.policy(for: noAutocorrect, document: document, text: "bonjour ").autocorrectAllowed)
    }

    func testSecureFieldNeverGetsAutocorrect() {
        let secureCases = [
            HostFieldTraits(autocorrectionDisabled: true, isSecureEntry: true),
            HostFieldTraits(content: .password, autocorrectionDisabled: true),
            HostFieldTraits(content: .oneTimeCode, autocorrectionDisabled: true),
            HostFieldTraits(isSecureEntry: true)
        ]
        for secure in secureCases {
            var tracker = HostFieldPolicyTracker()
            _ = tracker.policy(for: prose, document: document, text: "")
            _ = tracker.policy(for: noAutocorrect, document: document, text: mentionText)

            let policy = tracker.policy(for: secure, document: document, text: mentionText)

            XCTAssertFalse(policy.autocorrectAllowed, "\(secure)")
            XCTAssertFalse(policy.suggestionsAllowed, "\(secure)")
        }
    }

    func testSecureFromTheStartStaysOff() {
        var tracker = HostFieldPolicyTracker()
        let secure = HostFieldTraits(isSecureEntry: true)

        XCTAssertFalse(tracker.policy(for: secure, document: document, text: mentionText).autocorrectAllowed)
    }

    func testNewDocumentDropsTheHold() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")
        _ = tracker.policy(for: noAutocorrect, document: document, text: mentionText)

        // A search field in another app, reached while the hold was on.
        XCTAssertFalse(tracker.policy(for: noAutocorrect, document: "doc-2", text: "").autocorrectAllowed)
    }

    func testKeyboardReappearingReadsTheFieldAfresh() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: nil, text: "")
        _ = tracker.policy(for: noAutocorrect, document: nil, text: mentionText)

        tracker.fieldFocused()

        XCTAssertFalse(tracker.policy(for: noAutocorrect, document: nil, text: "").autocorrectAllowed)
    }

    func testFocusPolicyWithSpellCheckingOffIsWhatTheHoldKeeps() {
        var tracker = HostFieldPolicyTracker()
        let noSpellCheck = HostFieldTraits(spellCheckingDisabled: true)
        _ = tracker.policy(for: noSpellCheck, document: document, text: "")

        let policy = tracker.policy(for: noAutocorrect, document: document, text: mentionText)

        XCTAssertFalse(policy.autocorrectAllowed)
        XCTAssertTrue(policy.suggestionsAllowed)
    }

    // MARK: - What the log is told (#1127)

    func testDecisionNamesEachReading() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")
        XCTAssertEqual(tracker.lastDecision, .focus)
        _ = tracker.policy(for: noAutocorrect, document: document, text: pastedText)
        XCTAssertEqual(tracker.lastDecision, .kept)
        _ = tracker.policy(for: prose, document: document, text: "")
        XCTAssertEqual(tracker.lastDecision, .adopted)
    }

    func testReleaseLogLineCarriesTraitsAndDecisionButNoText() {
        var tracker = HostFieldPolicyTracker()
        _ = tracker.policy(for: prose, document: document, text: "")
        let policy = tracker.policy(for: noAutocorrect, document: document, text: pastedText)

        let event = LogEvent.hostFieldPolicyChanged(
            decision: tracker.lastDecision.rawValue,
            autocorrect: policy.autocorrectAllowed,
            suggestions: policy.suggestionsAllowed,
            reason: policy.reason,
            traits: noAutocorrect.logSummary
        )

        XCTAssertEqual(event.level, .info)
        XCTAssertEqual(event.subsystem, .keyboard)
        XCTAssertEqual(event.name, "hostFieldPolicyChanged")
        XCTAssertEqual(
            event.message,
            "decision=kept autocorrect=true suggestions=true "
                + "reason=\"default (autocorrectionType.no mid-field, ignored)\" "
                + "kb=standard ct=none ac=no sc=default secure=false"
        )
        XCTAssertFalse(event.formatted().contains("getdictus"))
    }

    // MARK: - Mention detection

    func testMentionDetection() {
        XCTAssertTrue(HostMention.isPresent(in: "salut @\u{2068}Kevin\u{2069} ça va"))
        XCTAssertTrue(HostMention.isPresent(in: "\u{2068}@Kevin\u{2069}"))
        XCTAssertFalse(HostMention.isPresent(in: "écris à kevin@example.com"))
        XCTAssertFalse(HostMention.isPresent(in: "@Kevin"))
        XCTAssertFalse(HostMention.isPresent(in: "\u{2068}Kevin\u{2069}"))
        XCTAssertFalse(HostMention.isPresent(in: "@\u{2068}\u{2069}"))
        XCTAssertFalse(HostMention.isPresent(in: "@\u{2068}Kevin"))
    }
}
