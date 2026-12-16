// DictusCore/Tests/DictusCoreTests/InFlightModelWorkTests.swift
// What the next launch says about a speech model's work that never finished (#1247).
import XCTest
@testable import DictusCore

final class InFlightModelWorkTests: XCTestCase {

    private let nano = CohereNanoModelRepository.catalogueIdentifier
    private var directory: URL!
    private var lines: [String] = []

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("InFlightModelWork-\(UUID().uuidString)")
        lines = []
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    /// A new instance is a new process: its `process` value differs.
    private func launch() -> InFlightModelWork {
        InFlightModelWork(fileURL: directory.appendingPathComponent("marker.json")) { [weak self] in
            self?.lines.append($0.payload())
        }
    }

    func testAnAttemptKilledWithoutAWarningIsInterruptedWithAnUnknownCause() {
        _ = launch().begin(model: nano, stage: .coldLoad)

        launch().reportInterrupted()

        XCTAssertEqual(lines.count, 1)
        XCTAssertTrue(lines[0].contains(nano), lines[0])
        XCTAssertTrue(lines[0].contains("interrupted"), lines[0])
        XCTAssertTrue(lines[0].contains("stage=coldLoad cause=unknown"), lines[0])
    }

    func testAnAttemptKilledAfterAWarningIsMemoryPressure() {
        let killed = launch()
        _ = killed.begin(model: nano, stage: .decode)
        killed.memoryWarningReceived()
        XCTAssertTrue(lines[0].contains(nano) && lines[0].contains("memoryWarning"), lines[0])
        XCTAssertTrue(lines[0].contains("stage=decode"), lines[0])

        launch().reportInterrupted()

        XCTAssertEqual(lines.count, 2)
        XCTAssertTrue(lines[1].contains("stage=decode cause=memoryPressure"), lines[1])
    }

    /// The warning of one attempt says nothing about the next one.
    func testAWarningDuringAnEarlierAttemptIsNotCarriedOver() {
        let killed = launch()
        let load = killed.begin(model: nano, stage: .coldLoad)
        killed.memoryWarningReceived()
        killed.end(load)
        _ = killed.begin(model: nano, stage: .decode)

        launch().reportInterrupted()

        XCTAssertTrue(lines.last?.contains("stage=decode cause=unknown") == true, "\(lines)")
    }

    func testFinishedWorkAndASecondLaunchReportNothing() {
        let finished = launch()
        finished.end(finished.begin(model: nano, stage: .decode))
        launch().reportInterrupted()
        XCTAssertEqual(lines, [])

        _ = launch().begin(model: nano, stage: .decode)
        launch().reportInterrupted()
        launch().reportInterrupted()
        XCTAssertEqual(lines.count, 1, "reported once")
    }

    func testOnlyTheOwnerRemovesTheMarker() {
        let app = launch()
        let cancelled = app.begin(model: nano, stage: .decode)
        _ = app.begin(model: nano, stage: .coldLoad)
        app.end(cancelled)
        app.reportInterrupted()
        XCTAssertEqual(lines, [], "its own running work is not interrupted")

        launch().reportInterrupted()
        XCTAssertTrue(lines.last?.contains("stage=coldLoad") == true, "\(lines)")
    }

    /// A launch before the first unlock cannot read the marker: the next work must not lose it.
    func testStartingNewWorkReportsTheOldMarkerFirst() {
        _ = launch().begin(model: nano, stage: .coldLoad)
        _ = launch().begin(model: nano, stage: .decode)
        XCTAssertEqual(lines.count, 1)
        XCTAssertTrue(lines[0].contains("stage=coldLoad"), lines[0])
    }

    func testAWarningWithNothingRunningNamesNoModel() {
        launch().memoryWarningReceived()
        XCTAssertTrue(lines[0].contains("stage=none"), lines[0])
    }
}
