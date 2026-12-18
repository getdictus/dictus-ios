// DictusCore/Tests/DictusCoreTests/Polish/SmartModeMessageTenseTests.swift
// Message keeps the verb tenses and moods of the dictation (#1288).
import XCTest
@testable import DictusCore

/// Rule 4 of the Message prompt, held in every language it is sent in.
///
/// These pin the wording only. Whether the model obeys it is measured by the harness
/// (`docs/research/1288-message-tense/`) and on a device.
final class SmartModeMessageTenseTests: XCTestCase {

    /// The fallback prompt, and one per language with its own examples.
    private var rule4ByPrompt: [String: String] {
        var prompts = SmartModeMessagePrompt.localizedInstructions()
        prompts["fallback"] = SmartModeMessagePrompt.instructions()
        return prompts.compactMapValues { prompt in
            prompt.components(separatedBy: "\n").first { $0.hasPrefix("4. ") }
        }
    }

    func testEveryLanguageKeepsTensesAndMoods() {
        let rules = rule4ByPrompt
        XCTAssertEqual(rules.count, SmartModeMessageExamples.byLanguage.count + 1)
        for (name, rule) in rules {
            for clause in ["verb tenses and moods", "a past stays past", "a future stays future",
                           "a conditional stays conditional"] {
                XCTAssertTrue(rule.contains(clause), "\(name) lost \"\(clause)\"")
            }
        }
    }

    /// The tense clause joined the rule; it replaced nothing the rule already kept.
    func testRule4StillKeepsPersonIntentAndFacts() {
        for (name, rule) in rule4ByPrompt {
            for clause in ["grammatical person", "a question stays a question", "a request stays a request",
                           "Keep every fact, number, date and name as spoken"] {
                XCTAssertTrue(rule.contains(clause), "\(name) lost \"\(clause)\"")
            }
        }
    }

    /// Without this opening the same clause left more stutters in the output (#1288).
    func testTheTenseClauseIsBoundedByTheCuts() {
        for (name, rule) in rule4ByPrompt {
            XCTAssertTrue(rule.hasPrefix("4. In what is left after the cuts, "), name)
        }
    }

    /// #414: the model copies what it is shown, so the rule quotes no wrong verb.
    func testRule4QuotesNoExample() {
        for (name, rule) in rule4ByPrompt {
            XCTAssertFalse(rule.contains("\""), "\(name) quotes an example in rule 4")
        }
    }
}
