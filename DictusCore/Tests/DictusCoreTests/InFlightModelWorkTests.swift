// DictusCore/Tests/DictusCoreTests/InFlightModelWorkTests.swift
// What the next launch says about a speech model's work that never finished (#1247).
import XCTest
@testable import DictusCore

final class InFlightModelWorkTests: XCTestCase {

    private let nano = CohereNanoModelRepository.catalogueIdentifier
    private var directory: URL!
    private var lines: [String] = []
    private var logAccepts = true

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
            return self?.logAccepts ?? true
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

    /// A cancelled decode still running while the model loads again: the load's end must not
    /// hide the decode.
    func testEndingOneWorkKeepsTheOthersMarker() {
        let app = launch()
        _ = app.begin(model: nano, stage: .decode)
        app.end(app.begin(model: nano, stage: .coldLoad))
        app.reportInterrupted()
        XCTAssertEqual(lines, [], "its own running work is not interrupted")

        launch().reportInterrupted()
        XCTAssertEqual(lines.count, 1)
        XCTAssertTrue(lines.last?.contains("stage=decode") == true, "\(lines)")
    }

    /// Killed while the line is being written, the marker must still be there to retry.
    func testTheMarkerIsRemovedOnlyOnceItsLineIsLogged() {
        let file = directory.appendingPathComponent("marker.json")
        _ = launch().begin(model: nano, stage: .decode)
        var markerWasThere = false
        InFlightModelWork(fileURL: file) { _ in
            markerWasThere = FileManager.default.fileExists(atPath: file.path)
            return true
        }.reportInterrupted()
        XCTAssertTrue(markerWasThere)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    /// The log refused the line: the marker stays, alongside new work, until a launch writes it.
    func testARefusedLineIsReportedAgainAtTheNextLaunch() {
        _ = launch().begin(model: nano, stage: .coldLoad)

        logAccepts = false
        let refused = launch()
        refused.reportInterrupted()
        refused.end(refused.begin(model: nano, stage: .decode))
        XCTAssertEqual(lines.count, 1, "tried once per process: \(lines)")

        logAccepts = true
        launch().reportInterrupted()
        XCTAssertEqual(lines.count, 2)
        XCTAssertTrue(lines.last?.contains("stage=coldLoad cause=unknown") == true, "\(lines)")

        launch().reportInterrupted()
        XCTAssertEqual(lines.count, 2, "written, so not reported again")
    }

    /// `flush` says whether the file took every line, held ones included.
    func testFlushReportsARefusedAppend() throws {
        PersistentLog.fileURLOverrideForTesting = directory.appendingPathComponent("log.txt")
        defer { PersistentLog.fileURLOverrideForTesting = nil }
        PersistentLog.log(.diagnosticProbe(component: "Test", instanceID: "1", action: "refused", details: ""))
        XCTAssertFalse(PersistentLog.flush(), "its directory does not exist yet")

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        PersistentLog.log(.diagnosticProbe(component: "Test", instanceID: "2", action: "accepted", details: ""))
        XCTAssertTrue(PersistentLog.flush())
        XCTAssertTrue(PersistentLog.read().contains("refused"), "written with the next line")
    }

    /// The default log has the line on disk when it returns, not queued.
    func testTheDefaultLogIsOnDiskWhenItReturns() throws {
        let logFile = directory.appendingPathComponent("log.txt")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        PersistentLog.fileURLOverrideForTesting = logFile
        defer { PersistentLog.fileURLOverrideForTesting = nil }
        InFlightModelWork(fileURL: nil).memoryWarningReceived()
        XCTAssertTrue(try String(contentsOf: logFile, encoding: .utf8).contains("memoryWarning"))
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
