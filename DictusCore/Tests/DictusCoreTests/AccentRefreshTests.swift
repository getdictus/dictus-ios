// DictusCore/Tests/DictusCoreTests/AccentRefreshTests.swift
// When the keyboard rereads the accent colour (#1186, PR 3): one Darwin observer per
// process, a reread at each appearance and on each ping, and what is logged.
import XCTest
@testable import DictusCore

final class AccentRefreshTests: XCTestCase {

    /// An `AccentRefresh` with every side effect recorded.
    private final class Harness {
        var registrations = 0
        var reloads = 0
        var nextReloadChanges = false
        var logged: [(AccentRefresh.Reason, Bool)] = []
        /// The handler the Darwin centre would call on a post.
        var ping: (() -> Void)?

        lazy var refresh = AccentRefresh(
            reload: { [unowned self] in
                reloads += 1
                defer { nextReloadChanges = false }
                return nextReloadChanges
            },
            observe: { [unowned self] handler in
                registrations += 1
                ping = handler
            },
            log: { [unowned self] reason, changed in logged.append((reason, changed)) }
        )
    }

    func testTheObserverIsRegisteredOncePerProcessWhateverTheAppearances() {
        let harness = Harness()
        for _ in 0..<5 { harness.refresh.keyboardWillAppear() }
        XCTAssertEqual(harness.registrations, 1)
        XCTAssertEqual(harness.reloads, 5, "every appearance rereads")
    }

    func testOnlyTheFirstStartRegisters() {
        let harness = Harness()
        XCTAssertTrue(harness.refresh.startObservingOnce())
        XCTAssertFalse(harness.refresh.startObservingOnce())
        XCTAssertEqual(harness.registrations, 1)
    }

    func testConcurrentStartsRegisterOnce() {
        let harness = Harness()
        let refresh = harness.refresh
        DispatchQueue.concurrentPerform(iterations: 64) { _ in refresh.startObservingOnce() }
        XCTAssertEqual(harness.registrations, 1)
    }

    func testNothingListensBeforeTheFirstAppearance() {
        let harness = Harness()
        _ = harness.refresh
        XCTAssertEqual(harness.registrations, 0)
        XCTAssertNil(harness.ping)
    }

    func testEachPingRereadsOnce() {
        let harness = Harness()
        harness.refresh.keyboardWillAppear()
        harness.refresh.keyboardWillAppear()
        let afterAppearances = harness.reloads

        harness.nextReloadChanges = true
        harness.ping?()
        XCTAssertEqual(harness.reloads, afterAppearances + 1, "one post, one reread")
        harness.ping?()
        XCTAssertEqual(harness.reloads, afterAppearances + 2)
    }

    func testEveryPingIsLoggedAndOnlyTheAppearancesThatChangedTheColour() {
        let harness = Harness()
        harness.refresh.keyboardWillAppear()            // unchanged: no line
        harness.nextReloadChanges = true
        harness.refresh.keyboardWillAppear()            // changed: a line
        harness.nextReloadChanges = true
        harness.ping?()                                 // changed: a line
        harness.ping?()                                 // unchanged, still a line

        XCTAssertEqual(harness.logged.map(\.0), [.appearance, .darwin, .darwin])
        XCTAssertEqual(harness.logged.map(\.1), [true, true, false])
    }

    func testTheLogRule() {
        XCTAssertTrue(AccentRefresh.shouldLog(.darwin, changed: false))
        XCTAssertTrue(AccentRefresh.shouldLog(.darwin, changed: true))
        XCTAssertTrue(AccentRefresh.shouldLog(.appearance, changed: true))
        XCTAssertFalse(AccentRefresh.shouldLog(.appearance, changed: false))
    }

    func testThePingIsTheAccentsOwnName() {
        let name = DarwinNotificationName.accentChanged as String
        XCTAssertEqual(name, "com.pivi.dictus.accentChanged")
        let others: [CFString] = [
            DarwinNotificationName.transcriptionReady, DarwinNotificationName.statusChanged,
            DarwinNotificationName.waveformUpdate, DarwinNotificationName.voiceNoteResultReady
        ]
        XCTAssertFalse(others.map { $0 as String }.contains(name))
    }
}
