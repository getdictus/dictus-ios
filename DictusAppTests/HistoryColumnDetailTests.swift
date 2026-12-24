// DictusAppTests/HistoryColumnDetailTests.swift
import XCTest
import SwiftUI
import DictusCore
@testable import DictusApp

/// The detail of the iPad's History column (#1347): what its toolbar copies and shares, and
/// the size of its text.
@MainActor
final class HistoryColumnDetailTests: XCTestCase {

    func testADictationHasOneText() throws {
        let texts = HistoryDetailText.texts(of: try record(#""text":"Acheter du pain.""#))
        XCTAssertEqual(texts.map(\.id), [.transcript])
        XCTAssertEqual(texts.map(\.text), ["Acheter du pain."])
    }

    func testAVoiceNoteWithoutAResultHasItsTranscriptOnly() throws {
        let texts = HistoryDetailText.texts(of: try record(#""text":"Bonjour.","source":"sharedFile""#))
        XCTAssertEqual(texts.map(\.id), [.transcript])
    }

    /// In the order of the screen: the Smart Mode's result above the transcript.
    func testAVoiceNoteWithAResultHasBothTexts() throws {
        let texts = HistoryDetailText.texts(of: try record(
            #""text":"Bonjour, je serai en retard.","source":"sharedFile","summary":"En retard.""#
        ))
        XCTAssertEqual(texts.map(\.id), [.summary, .transcript])
        XCTAssertEqual(texts.map(\.text), ["En retard.", "Bonjour, je serai en retard."])
        XCTAssertNotEqual(texts[0].title, texts[1].title)
    }

    func testTheColumnsTextIsLargerThanThePushedDetails() {
        XCTAssertGreaterThan(height(.title3), height(.body))
    }

    private func height(_ style: UIFont.TextStyle) -> CGFloat {
        let text = TranscriptTextView(text: "Acheter du pain.", textStyle: style) { _ in }
        return UIHostingController(rootView: text)
            .sizeThatFits(in: CGSize(width: 600, height: CGFloat.greatestFiniteMagnitude)).height
    }

    /// Read from JSON, as the app reads its history: only DictusCore can set a summary.
    private func record(_ fields: String) throws -> TranscriptionRecord {
        let json = """
        {"id":"6F1B2C3D-0000-4000-8000-000000001347","language":"fr","durationSeconds":4,
         "createdAt":"2026-12-21T09:10:00Z","sttProvider":"PK",\(fields)}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(TranscriptionRecord.self, from: Data(json.utf8))
    }
}
