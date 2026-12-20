// DictusCore/Tests/DictusCoreTests/LogCoverageTests.swift
// Tests that every Subsystem has at least one LogEvent case (LOG-05).
import XCTest
@testable import DictusCore

final class LogCoverageTests: XCTestCase {

    /// All possible LogEvent instances -- must cover every subsystem.
    private var allEvents: [LogEvent] {
        [
            .dictationStarted(fromURL: true, appState: "active", engineRunning: true),
            .dictationCompleted(durationMs: 3000),
            .dictationFailed(error: "timeout"),
            .dictationDeferred(reason: "engineNotReady"),
            .audioEngineStarted,
            .audioEngineStopped,
            .audioSessionConfigured(category: "playAndRecord", purpose: "dictation", microphone: "bluetooth",
                                    requestedInput: "BluetoothHFP", route: "BluetoothHFP"),
            .audioSessionFailed(error: "configError"),
            .audioSessionActivationFailed(step: "setActive", domain: "NSOSStatusErrorDomain", code: 560557684,
                                          status: "560557684 '!int'", errorDescription: "Session activation failed",
                                          context: "mediaServicesLost=false route=none"),
            .transcriptionStarted(modelName: "base"),
            .transcriptionCompleted(durationMs: 2500, wordCount: 42, confidence: 0.916),
            .transcriptionCompleted(durationMs: 3400, wordCount: 214, confidence: 0.916,
                                    retry: DriftRetryStats(spans: 3, wins: 2, durationMs: 2210)),
            .transcriptionFailed(error: "modelNotLoaded"),
            .vocabularyApplied(enabled: true, entries: 3, replacements: 1, chars: 58),
            .modelDownloadStarted(name: "large-v3", sizeMB: 1500),
            .modelDownloadCompleted(name: "large-v3"),
            .modelDownloadFailed(name: "large-v3", error: "networkTimeout"),
            .modelSelected(name: "base"),
            .modelCompilationStarted(name: "base"),
            .modelCompilationCompleted(name: "base", durationMs: 5000),
            .keyboardDidAppear,
            .keyboardDidDisappear,
            .keyboardMicTapped,
            .keyboardTextInserted,
            .coldStartURLReceived(isColdStart: true, isEngineDead: false, hasBeenActive: false),
            .coldStartFlagSet(active: true, context: "handleIncomingURL"),
            .coldStartRetry(keyboardStatus: "requested"),
            .coldStartDarwinFallback(elapsedMs: 510, status: "requested"),
            .coldStartStranded(keyboardStatus: "requested", action: "retry"),
            .coldStartRetryAfterMediaServicesReset(waitedMs: 1800, failedAttempts: 3),
            .logExportCompleted(durationMs: 150, sizeBytes: 50000),
            .subscriptionError(action: "purchase", error: "productNotFound"),
            .appLaunched(version: "1.2"),
            .appDidBecomeActive,
            .appWillResignActive,
            .appDidEnterBackground,
            .appWhisperKitLoaded(modelName: "base"),
            .reviewPromptRequested(version: "2.2.0"),
        ]
    }

    func testEverySubsystemHasAtLeastOneEvent() {
        let coveredSubsystems = Set(allEvents.map { $0.subsystem })
        for subsystem in Subsystem.allCases {
            XCTAssertTrue(
                coveredSubsystems.contains(subsystem),
                "Subsystem '\(subsystem.rawValue)' has no LogEvent cases"
            )
        }
    }

    func testAllSubsystemsCovered() {
        // Redundant check: the number of unique subsystems from events
        // must equal the total number of Subsystem cases
        let coveredSubsystems = Set(allEvents.map { $0.subsystem })
        XCTAssertEqual(coveredSubsystems.count, Subsystem.allCases.count)
    }
}
