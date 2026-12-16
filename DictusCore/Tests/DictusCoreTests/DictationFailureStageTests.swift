// DictusCore/Tests/DictusCoreTests/DictationFailureStageTests.swift
// The model a dictation's failure line names (#1247).
import XCTest
@testable import DictusCore

final class DictationFailureStageTests: XCTestCase {

    private let parakeet = "parakeet-tdt-0.6b-v3"
    private let nano = CohereNanoModelRepository.catalogueIdentifier

    /// Parakeet stays loaded until Nano is ready, so a failed switch must name Nano.
    func testAFailedLoadNamesTheModelBeingLoaded() {
        XCTAssertEqual(DictationFailureStage.modelLabel(loading: nano, loaded: parakeet, active: nano), nano)
    }

    /// Nothing loading: the engine in use, even if another model was picked meanwhile.
    func testWithNothingLoadingTheLoadedModelIsNamed() {
        XCTAssertEqual(DictationFailureStage.modelLabel(loading: nil, loaded: parakeet, active: nano), parakeet)
    }

    func testWithNothingLoadedTheActiveModelIsNamed() {
        XCTAssertEqual(DictationFailureStage.modelLabel(loading: nil, loaded: nil, active: nano), nano)
        XCTAssertEqual(DictationFailureStage.modelLabel(loading: nil, loaded: nil, active: nil), "unknown")
    }
}
