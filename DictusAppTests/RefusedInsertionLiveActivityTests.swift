// DictusAppTests/RefusedInsertionLiveActivityTests.swift
// A refused insertion reaches the Live Activity as its own notice (#532).
import XCTest
import DictusCore
@testable import DictusApp

/// WHY a hosted app test: `DictusLiveActivityAttributes.ContentState` is iOS-only
/// (ActivityKit), so the DictusCore suite on the Mac cannot build it. This is the
/// content `LiveActivityManager.endWithResult` sends, through the same constructor.
///
/// The mapping and the durations themselves are pinned in DictusCore
/// (`LiveActivityReadyEndingTests`); this checks they arrive in what the widget reads.
final class RefusedInsertionLiveActivityTests: XCTestCase {

    private typealias ContentState = DictusLiveActivityAttributes.ContentState

    func testARefusedHandoffProducesTheNotInsertedReadyContent() {
        let ending = LiveActivityReadyEnding(handoff: .refused("le texte poli"))
        let state = ContentState.ready(preview: "le texte poli", ending: ending, voiceNote: nil)

        XCTAssertEqual(state.phase, .ready)
        XCTAssertTrue(state.isNotInserted)
        XCTAssertEqual(state.transcriptionPreview, "le texte poli")
        XCTAssertEqual(ending.displayDuration, 4)
    }

    func testAnInsertedHandoffKeepsTheOrdinaryReadyContentAndOneSecond() {
        let ending = LiveActivityReadyEnding(handoff: .inserted("le texte poli"))
        let state = ContentState.ready(preview: "le texte poli", ending: ending, voiceNote: nil)

        XCTAssertFalse(state.isNotInserted)
        XCTAssertNil(state.notInserted)
        // Field for field what `endWithResult` sent before #532.
        XCTAssertEqual(state, ContentState(phase: .ready, transcriptionPreview: "le texte poli"))
        XCTAssertEqual(ending.displayDuration, 1)
    }

    /// The preview keeps its 100-character cap on both endings.
    func testThePreviewIsStillTruncated() {
        let long = String(repeating: "a", count: 250)
        let state = ContentState.ready(preview: long, ending: .keptInDictus, voiceNote: nil)
        XCTAssertEqual(state.transcriptionPreview?.count, 100)
    }

    /// The flag is read only in `.ready`: a stray value can never repaint another phase.
    func testTheFlagMeansNothingOutsideReady() {
        XCTAssertFalse(ContentState(phase: .standby, notInserted: true).isNotInserted)
        XCTAssertFalse(ContentState(phase: .failed, notInserted: true).isNotInserted)
    }

    /// Content written without the field (every build before #532) still decodes, as the
    /// ordinary result. An optional field is what keeps the wire format compatible.
    func testContentWithoutTheFieldDecodesAsTheOrdinaryResult() throws {
        let old = Data(#"{"phase":"ready","waveformLevels":[],"transcriptionPreview":"salut"}"#.utf8)
        let state = try JSONDecoder().decode(ContentState.self, from: old)
        XCTAssertEqual(state.phase, .ready)
        XCTAssertFalse(state.isNotInserted)
    }

    /// And the ordinary result encodes without it, so nothing new goes over the wire on
    /// the path #532 must leave alone.
    func testTheOrdinaryResultEncodesNoNewField() throws {
        let state = ContentState.ready(preview: "salut", ending: .result, voiceNote: nil)
        let json = try XCTUnwrap(String(data: JSONEncoder().encode(state), encoding: .utf8))
        XCTAssertFalse(json.contains("notInserted"), json)
    }
}
