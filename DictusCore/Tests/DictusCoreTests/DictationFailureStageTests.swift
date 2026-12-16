// DictusCore/Tests/DictusCoreTests/DictationFailureStageTests.swift
// The model a dictation's failure line names (#1247).
import XCTest
@testable import DictusCore

final class DictationFailureStageTests: XCTestCase {

    private let parakeet = "parakeet-tdt-0.6b-v3"
    private let nano = CohereNanoModelRepository.catalogueIdentifier

    /// Parakeet stays loaded until Nano is ready, so a failed switch must name Nano.
    func testAFailedLoadNamesTheModelBeingLoaded() {
        XCTAssertEqual(DictationFailureStage.modelLabel(requested: nano, loaded: parakeet, active: nano), nano)
    }

    /// Cancelled before its load: the engine in use.
    func testWithNothingRequestedTheLoadedModelIsNamed() {
        XCTAssertEqual(DictationFailureStage.modelLabel(requested: nil, loaded: parakeet, active: nano), parakeet)
    }

    func testWithNothingLoadedTheActiveModelIsNamed() {
        XCTAssertEqual(DictationFailureStage.modelLabel(requested: nil, loaded: nil, active: nano), nano)
        XCTAssertEqual(DictationFailureStage.modelLabel(requested: nil, loaded: nil, active: nil), "unknown")
    }
}
