// DictusCore/Tests/DictusCoreTests/DictationStatsCallSiteTests.swift
// When Home reads the dictation stats again, and what it changes without them (#728).
//
// WHY the source and not the screen: `HomeView` is DictusApp's, and what these tests guard
// is wiring inside its body. Nothing a test can call fails when a trigger is left out, so
// the call site is read, as in `CallGuardCallSiteTests` and `AccentFillCallSiteTests`.
import XCTest
@testable import DictusCore

final class DictationStatsCallSiteTests: XCTestCase {

    private static let home = "DictusApp/Views/HomeView.swift"

    /// `lastResult` stays as it was when a Smart Mode fails, after the words were counted.
    func testHomeRefreshesTheStatsAtEveryEndOfADictation() throws {
        let trigger = try block(after: ".onChange(of: coordinator.status) { _, status in", in: Self.home)
        XCTAssertTrue(trigger.contains("!DictationSessionLivenessPolicy.isActive(status)"))
        XCTAssertTrue(trigger.contains("refreshDictationStats()"))
        for status in [DictationStatus.ready, .failed, .idle] {
            XCTAssertFalse(DictationSessionLivenessPolicy.isActive(status), "\(status) ends a dictation")
        }
    }

    func testHomeRefreshesTheStatsWhenTheDayChanges() throws {
        let trigger = try block(
            after: "publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in", in: Self.home)
        XCTAssertTrue(trigger.contains("refreshDictationStats()"))
    }

    /// The stats show on every build, the App Store one included, since their Experiments
    /// switch was removed (Pierre, 2026-12-18): the refresh reads the figures and asks no
    /// switch and no build.
    func testHomeShowsTheStatsOnEveryBuild() throws {
        let refresh = try block(after: "private func refreshDictationStats() {", in: Self.home)
        XCTAssertTrue(refresh.contains("DictationStats.current()"))
        for gate in ["KeyboardFeatureSettings", "ExperimentsMenu", "BuildChannel", "dictationStatsSwitch"] {
            XCTAssertFalse(refresh.contains(gate), gate)
        }
    }

    /// Without the stats card nothing folds and nothing fades: the branch is develop's Home.
    func testHomeIsLaidOutAsBeforeWithoutTheStatsCard() throws {
        let cards = try block(after: "ViewThatFits(in: .vertical) {", in: Self.home)
        let parts = cards.components(separatedBy: "} else {")
        XCTAssertEqual(parts.count, 2)
        let withStats = try XCTUnwrap(parts.first), without = try XCTUnwrap(parts.last)

        let gate = try XCTUnwrap(withStats.range(of: "if showsStatsCard {")?.lowerBound)
        let firstFold = try XCTUnwrap(withStats.range(of: "foldsTrialReminder: true")?.lowerBound)
        XCTAssertLessThan(gate, firstFold, "the trial reminder folds only beside the stats card")

        XCTAssertTrue(without.contains("dashboardCards(foldsTrialReminder: false, isTight: canTighten)"))
        for change in ["foldsTrialReminder: true", ".mask", ".contentMargins", ".scrollIndicatorsFlash"] {
            XCTAssertFalse(without.contains(change), "\(change) changes Home with the stats off")
        }
    }

    /// The cards close up in a wide iPad window only (#1375): an iPhone is always
    /// compact, by `HomeCardsLayout` (#1440), and has no step of its own here.
    func testHomeClosesUpOnlyInAWideIPadWindow() throws {
        let rule = try block(after: "private var canTighten: Bool {", in: Self.home)
        XCTAssertTrue(rule.contains("AdaptiveLayout.isWide(horizontalSizeClass)"))

        let cards = try block(after: "ViewThatFits(in: .vertical) {", in: Self.home)
        XCTAssertEqual(cards.components(separatedBy: "isTight: true").count, 2, "one tight step")
        let gate = try XCTUnwrap(cards.range(of: "if canTighten {")?.upperBound)
        let tight = try XCTUnwrap(cards.range(of: "isTight: true")?.lowerBound)
        XCTAssertFalse(try XCTUnwrap(cards[gate...].range(of: "}")?.lowerBound) < tight)
    }

    /// The launch arguments are applied at every activation; the seed must not be.
    func testTheDebugSeedRunsOncePerProcess() throws {
        let app = "DictusApp/DictusApp.swift"
        let activation = try block(after: "private func catchUpOnProtectedData(trigger: String) {", in: app)
        XCTAssertTrue(activation.contains("dictationStatsSeedWork.runIfAvailable()"))
        XCTAssertFalse(activation.contains("seedDictationStats()"))
        let work = try block(after: "dictationStatsSeedWork = ProtectedDataLaunchWork(", in: app, open: "(", close: ")")
        XCTAssertTrue(work.contains("seedDictationStats()"))
    }

    // MARK: - Reading the source

    /// The code between the bracket `opening` ends with and its match, comment lines left out.
    private func block(after opening: String, in path: String,
                       open: Character = "{", close: Character = "}") throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            .split(separator: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        let start = try XCTUnwrap(code.range(of: opening)?.upperBound, "\(path) no longer contains \(opening)")
        var depth = 1
        var index = start
        while index < code.endIndex {
            if code[index] == open { depth += 1 }
            if code[index] == close { depth -= 1 }
            if depth == 0 { break }
            index = code.index(after: index)
        }
        return String(code[start..<index])
    }
}
