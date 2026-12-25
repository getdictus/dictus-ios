// DictusAppTests/HistoryColumnDetailTests.swift
import XCTest
import SwiftUI
@testable import DictusCore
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

    // MARK: - The day the headings count from

    /// The list is not on screen while History is empty, so midnight passes without it.
    func testTheFirstDictationAfterMidnightIsUnderToday() throws {
        let column = try column()
        XCTAssertEqual(try column.headings(), [])
        column.clock.date = try day(1)
        column.history.append(dictation(at: try day(1)))
        XCTAssertEqual(try column.headings(), [try heading(at: now)])
    }

    /// Suspended at midnight, the app was not there to hear the day change.
    func testComingBackTheNextDayMovesTodayToYesterday() throws {
        let column = try column()
        column.history.append(dictation(at: now))
        XCTAssertEqual(try column.headings(), [try heading(at: now)])
        column.clock.date = try day(1)
        column.show(.background)
        column.show(.active)
        XCTAssertEqual(try column.headings(), [try heading(at: try day(-1))])
    }

    func testMidnightMovesTodayToYesterdayOnScreen() throws {
        let column = try column()
        column.history.append(dictation(at: now))
        XCTAssertEqual(try column.headings(), [try heading(at: now)])
        column.clock.date = try day(1)
        NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
        XCTAssertEqual(try column.headings(), [try heading(at: try day(-1))])
    }

    /// The one moment a test counts from, for its records and its clock alike.
    private let now = Date()

    /// By the calendar: a day is not 24 hours when the clocks change.
    private func day(_ offset: Int) throws -> Date {
        try XCTUnwrap(Calendar.current.date(byAdding: .day, value: offset, to: now))
    }

    private func heading(at date: Date) throws -> String {
        try XCTUnwrap(HistoryDay.days(of: [dictation(at: date)]).first).title(now: now)
    }

    private func dictation(at date: Date) -> TranscriptionRecord {
        TranscriptionRecord(text: "Acheter du pain.", language: "fr", durationSeconds: 4, createdAt: date, sttProvider: "PK")
    }

    /// The iPad's list on screen, with an empty history of its own and a clock to move.
    private func column() throws -> HostedColumn {
        let forced = PremiumFlags.debugProEntitlementForced
        PremiumFlags.debugProEntitlementForced = true
        addTeardownBlock { @MainActor in PremiumFlags.debugProEntitlementForced = forced }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let column = HostedColumn(scene: scene, now: now)
        addTeardownBlock { @MainActor in column.close() }
        return column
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

/// `HistoryView` as the iPad's column draws it, in a window.
@MainActor
private final class HostedColumn {
    final class Clock {
        var date: Date
        init(_ date: Date) { self.date = date }
    }

    let clock: Clock
    let history: TranscriptionHistoryStore

    private let file = FileManager.default.temporaryDirectory
        .appendingPathComponent("HistoryColumn-\(UUID().uuidString).json")
    private let proStatus = ProStatusManager()
    private let host = UIHostingController(rootView: AnyView(EmptyView()))
    private let window: UIWindow

    init(scene: UIWindowScene, now: Date) {
        clock = Clock(now)
        history = TranscriptionHistoryStore(fileURL: file, isEntitled: { true })
        window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        show(.active)
    }

    func show(_ phase: ScenePhase) {
        let clock = clock
        host.rootView = AnyView(
            HistoryView(columnSelection: .constant(nil), now: { clock.date })
                .environmentObject(history)
                .environmentObject(proStatus)
                .environment(\.scenePhase, phase)
                .environment(\.accessibilityEnabled, true)
        )
        settle()
    }

    /// The day headings on screen, from the top.
    func headings() throws -> [String] {
        settle()
        return Self.nodes(in: host.view)
            .filter { $0.accessibilityTraits.contains(.header) }
            .compactMap(\.accessibilityLabel)
    }

    func close() {
        window.isHidden = true
        try? FileManager.default.removeItem(at: file)
    }

    private func settle() {
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    /// A list keeps its rows in cells, each with accessibility elements of its own.
    private static func nodes(in view: UIView) -> [NSObject] {
        (view.accessibilityElements as? [NSObject] ?? []).filter { !($0 is UIView) }
            + view.subviews.flatMap(nodes)
    }
}
