// DictusCore/Tests/DictusCoreTests/DictationLanguageDetectorTests.swift
// The language measured on a dictation's text, for the stats (#728).

import XCTest
@testable import DictusCore

final class DictationLanguageDetectorTests: XCTestCase {

    private let french = "Bonjour à tous, la réunion de demain est décalée à quinze heures, pensez à apporter vos notes."
    private let english = "Thanks for the update, I will review the draft tonight and send my comments tomorrow morning."

    // MARK: - Detector

    func testAFrenchSentenceIsFrench() {
        XCTAssertEqual(DictationLanguageDetector.measure(french), "fr")
    }

    func testAnEnglishSentenceIsEnglish() {
        XCTAssertEqual(DictationLanguageDetector.measure(english), "en")
    }

    func testALanguageOutsideDictusFourIsKept() {
        XCTAssertEqual(DictationLanguageDetector.measure("Buongiorno a tutti, la riunione di domani è spostata alle tre del pomeriggio."),
                       "it")
    }

    func testUnderThreeWordsIsUndetermined() {
        XCTAssertEqual(DictationLanguageDetector.measure("Oui merci"), DictationLanguageDetector.undetermined)
        XCTAssertEqual(DictationLanguageDetector.measure("OK"), DictationLanguageDetector.undetermined)
        XCTAssertEqual(DictationLanguageDetector.measure(""), DictationLanguageDetector.undetermined)
    }

    func testAnAmbiguousTextIsUndetermined() {
        // Names and digits only: three words, no language to read.
        XCTAssertEqual(DictationLanguageDetector.measure("12 34 56 78"), DictationLanguageDetector.undetermined)
    }

    // MARK: - Old records

    func testARecordWithoutTheFieldIsMeasuredFromItsText() {
        let old = TranscriptionRecord(text: french, language: "en", durationSeconds: 6, sttProvider: "PK")
        XCTAssertNil(old.measuredLanguage)
        XCTAssertEqual(DictationLanguageCache().language(of: old), "fr",
                       "the text, not the language setting")
    }

    func testAStoredMeasureWins() {
        let record = TranscriptionRecord(text: french, language: "fr", durationSeconds: 6, sttProvider: "PK")
            .withMeasuredLanguage("en")
        XCTAssertEqual(DictationLanguageCache().language(of: record), "en")
    }

    func testAutoIsNeverShownAsALanguage() {
        let records = [
            TranscriptionRecord(text: french, language: TranscriptionRecord.autoDetectedCode,
                                durationSeconds: 6, sttProvider: "PK"),
            TranscriptionRecord(text: english, language: TranscriptionRecord.autoDetectedCode,
                                durationSeconds: 6, sttProvider: "PK"),
            TranscriptionRecord(text: "Oui merci", language: TranscriptionRecord.autoDetectedCode,
                                durationSeconds: 1, sttProvider: "PK")
        ]
        let breakdown = DictationLanguageCache().breakdown(of: records)

        XCTAssertEqual(Set(breakdown.shares.map(\.code)), ["fr", "en"])
        XCTAssertFalse(breakdown.shares.contains { $0.code == TranscriptionRecord.autoDetectedCode })
        XCTAssertEqual(breakdown.unclassifiedDictations, 1)
    }

    // MARK: - JSON

    func testAnOldRecordDecodesWithoutTheField() throws {
        let json = """
        [{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"Bonjour","language":"fr",
          "durationSeconds":3,"createdAt":700000000,"sttProvider":"PK"}]
        """
        let records = try JSONDecoder().decode([TranscriptionRecord].self, from: Data(json.utf8))
        XCTAssertEqual(records.count, 1)
        XCTAssertNil(records.first?.measuredLanguage)
    }

    func testANewRecordRoundTripsItsMeasure() throws {
        let record = TranscriptionRecord(text: english, language: "fr", durationSeconds: 6, sttProvider: "PK")
            .withMeasuredLanguage("en")
        let data = try JSONEncoder().encode(record)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("\"measuredLanguage\":\"en\""))
        XCTAssertEqual(try JSONDecoder().decode(TranscriptionRecord.self, from: data).measuredLanguage, "en")
    }

    func testAnUnmeasuredRecordWritesNoKey() throws {
        let record = TranscriptionRecord(text: english, language: "en", durationSeconds: 6, sttProvider: "PK")
        let data = try JSONEncoder().encode(record)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("measuredLanguage"),
                       "a record nobody measured stays byte-for-byte what it was")
    }

    // MARK: - Store

    @MainActor
    func testTheStoreRecordsTheMeasureOnceWithoutTouchingOtherFields() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("measured-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = TranscriptionHistoryStore(fileURL: url, isEntitled: { true })
        let saved = try XCTUnwrap(store.append(
            TranscriptionRecord(text: french, language: "en", durationSeconds: 6, sttProvider: "PK")))

        store.storeMeasuredLanguage("fr", id: saved.id)
        store.storeMeasuredLanguage("en", id: saved.id)

        let reread = TranscriptionHistoryStore(fileURL: url, isEntitled: { true })
        XCTAssertEqual(reread.records.first?.measuredLanguage, "fr", "measured once, never overwritten")
        XCTAssertEqual(reread.records.first?.language, "en")
        XCTAssertEqual(reread.records.first?.text, french)
    }
}
