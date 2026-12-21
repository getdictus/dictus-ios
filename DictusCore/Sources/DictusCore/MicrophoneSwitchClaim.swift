// DictusCore/Sources/DictusCore/MicrophoneSwitchClaim.swift
// How DictusApp tells the keyboard that a slow microphone switch is under way (#1327).
import Foundation

/// A keyboard tap is answered in well under 500 ms by a warm engine, and after 500 ms without
/// an answer the keyboard opens DictusApp. Moving the warm engine to a Bluetooth microphone
/// takes longer than that, so DictusApp claims the request first and the keyboard waits.
///
/// The claim names the request it answers: one left behind by a killed process never makes a
/// later tap wait.
public enum MicrophoneSwitchClaim {

    /// How often the keyboard asks again while it waits.
    public static let pollSeconds: TimeInterval = 0.25

    /// The longest the keyboard waits, from the tap. The slowest switch in the 2026-12-21
    /// device log took 3.3 s, app opening included. Below the 5 s after which the keyboard's
    /// watchdog drops a request nobody answered.
    public static let maximumWaitSeconds: TimeInterval = 4

    /// How long the release mark outlives the release: the queued tap still has to reach its
    /// own claim, and the keyboard must not look in between.
    public static let releaseSettleSeconds: TimeInterval = 0.5

    public enum KeyboardStep: Equatable, Sendable {
        /// DictusApp is switching: ask again in `pollSeconds`.
        case wait
        /// Nobody is answering, or the switch failed: open DictusApp.
        case openApp
    }

    public static func claim(in defaults: UserDefaults) {
        defaults.set(KeyboardDictationRequest.latestRequestID(in: defaults), forKey: SharedKeys.microphoneSwitchRequestID)
        defaults.synchronize()
    }

    public static func end(in defaults: UserDefaults) {
        defaults.removeObject(forKey: SharedKeys.microphoneSwitchRequestID)
        defaults.synchronize()
    }

    /// Run `release`, the return to the built-in microphone after a dictation, while telling
    /// the keyboard that a tap landing during it will be answered.
    ///
    /// WHY: the release holds DictusApp's main thread, so a tap made meanwhile cannot be
    /// claimed yet. In the 2026-12-21 log a tap came within a second of the hand-off.
    /// The mark expires by itself, in case the process is killed in between.
    public static func whileReleasing<Result>(
        in defaults: UserDefaults, now: () -> Date = Date.init, _ release: () throws -> Result
    ) rethrows -> Result {
        defaults.set(now().timeIntervalSince1970 + maximumWaitSeconds, forKey: SharedKeys.microphoneReleaseUntil)
        defaults.synchronize()
        defer {
            defaults.set(now().timeIntervalSince1970 + releaseSettleSeconds, forKey: SharedKeys.microphoneReleaseUntil)
            defaults.synchronize()
        }
        return try release()
    }

    /// What the keyboard does with a request still unanswered `elapsed` seconds after its tap.
    public static func keyboardStep(
        in defaults: UserDefaults, elapsed: TimeInterval, now: Date = Date()
    ) -> KeyboardStep {
        guard elapsed < maximumWaitSeconds else { return .openApp }
        if now.timeIntervalSince1970 < defaults.double(forKey: SharedKeys.microphoneReleaseUntil) { return .wait }
        guard let claimed = defaults.string(forKey: SharedKeys.microphoneSwitchRequestID),
              claimed == KeyboardDictationRequest.latestRequestID(in: defaults) else { return .openApp }
        return .wait
    }
}
