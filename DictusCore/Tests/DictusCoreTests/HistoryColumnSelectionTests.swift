// DictusCore/Tests/DictusCoreTests/HistoryColumnSelectionTests.swift
// The record the iPad History column shows beside its list (#1179).
import XCTest
@testable import DictusCore

final class HistoryColumnSelectionTests: XCTestCase {

    private let newest = TranscriptionRecord(text: "newest", language: "fr", durationSeconds: 3, sttProvider: "whisperkit")
    private let older = TranscriptionRecord(text: "older", language: "fr", durationSeconds: 5, sttProvider: "whisperkit")

    private var records: [TranscriptionRecord] { [newest, older] }

    func testItOpensOnTheNewestRecord() {
        let shown = HistoryColumnSelection.shown(chosen: nil, records: records, isAvailable: true)
        XCTAssertEqual(shown?.id, newest.id)
    }

    func testItShowsTheChosenRecord() {
        let shown = HistoryColumnSelection.shown(chosen: older.id, records: records, isAvailable: true)
        XCTAssertEqual(shown?.id, older.id)
    }

    /// A delete, from the list or from Settings, must not leave the deleted text on screen.
    func testADeletedChoiceFallsBackToTheNewestRecord() {
        let shown = HistoryColumnSelection.shown(chosen: older.id, records: [newest], isAvailable: true)
        XCTAssertEqual(shown?.id, newest.id)
    }

    func testAnEmptyHistoryShowsNothing() {
        XCTAssertNil(HistoryColumnSelection.shown(chosen: nil, records: [], isAvailable: true))
        XCTAssertNil(HistoryColumnSelection.shown(chosen: older.id, records: [], isAvailable: true))
    }

    /// A locked or switched-off history is shown in the list, never opened (#216).
    func testALockedHistoryShowsNothingEvenWithAChoice() {
        XCTAssertNil(HistoryColumnSelection.shown(chosen: older.id, records: records, isAvailable: false))
        XCTAssertNil(HistoryColumnSelection.shown(chosen: nil, records: records, isAvailable: false))
    }
}
