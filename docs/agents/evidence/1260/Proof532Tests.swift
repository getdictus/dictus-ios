// TEMPORARY — proof capture for #532, never committed.
import XCTest
import ActivityKit
import UIKit
import DictusCore
@testable import DictusApp

@MainActor
final class Proof532Tests: XCTestCase {
    private let preview = "Rendez-vous demain à 10 h au café de la gare, je t'appelle avant."

    private func mark(_ s: String) { NSLog("PROOF532 %@", s) }

    private func startAndWaitForBackground() async throws -> UIBackgroundTaskIdentifier {
        AppGroup.defaults.set(true, forKey: SharedKeys.liveActivityEnabled)
        let task = UIApplication.shared.beginBackgroundTask { }
        let outcome = LiveActivityManager.shared.startStandbyActivity()
        mark("STANDBY \(outcome)")
        try await Task.sleep(for: .seconds(1))
        mark("GO-BACKGROUND")
        for _ in 0..<60 where UIApplication.shared.applicationState != .background {
            try await Task.sleep(for: .milliseconds(250))
        }
        mark("IN-BACKGROUND \(UIApplication.shared.applicationState.rawValue)")
        try await Task.sleep(for: .seconds(1.5))
        return task
    }

    private func dictate(ending: LiveActivityReadyEnding, label: String) async throws {
        let manager = LiveActivityManager.shared
        manager.transitionToRecording()
        try await Task.sleep(for: .seconds(1.5))
        manager.transitionToTranscribing()
        try await Task.sleep(for: .seconds(1))
        manager.transitionToProcessing()
        try await Task.sleep(for: .seconds(1.5))
        mark("END \(label)")
        manager.endWithResult(preview: preview, ending: ending)
    }

    func testProofRefused() async throws {
        let task = try await startAndWaitForBackground()
        try await dictate(ending: LiveActivityReadyEnding(handoff: .refused(preview)), label: "refused")
        try await Task.sleep(for: .seconds(7))
        mark("DONE")
        UIApplication.shared.endBackgroundTask(task)
    }

    func testProofInserted() async throws {
        let task = try await startAndWaitForBackground()
        try await dictate(ending: LiveActivityReadyEnding(handoff: .inserted(preview)), label: "inserted")
        try await Task.sleep(for: .seconds(4))
        mark("DONE")
        UIApplication.shared.endBackgroundTask(task)
    }

    /// The expanded island, forced by a test-only alert on the same content: no touch
    /// injection on this machine to long-press it.
    func testProofExpanded() async throws {
        let task = try await startAndWaitForBackground()
        try await dictate(ending: .keptInDictus, label: "expanded")
        try await Task.sleep(for: .milliseconds(300))
        if let activity = Activity<DictusLiveActivityAttributes>.activities.first {
            let state = DictusLiveActivityAttributes.ContentState.ready(preview: preview, ending: .keptInDictus, voiceNote: nil)
            await activity.update(.init(state: state, staleDate: nil),
                                  alertConfiguration: AlertConfiguration(title: "Dictus", body: "proof", sound: .default))
            mark("ALERT")
        }
        try await Task.sleep(for: .seconds(6))
        mark("DONE")
        UIApplication.shared.endBackgroundTask(task)
    }
}
