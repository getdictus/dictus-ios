// DictusCore/Sources/DictusCore/DarwinNotifications.swift
import Foundation

/// Darwin notification names for cross-process signaling.
/// Darwin notifications carry no payload — they are ping-only.
/// After receiving a notification, read the actual data from AppGroup.defaults.
public enum DarwinNotificationName {
    /// Posted by DictusApp when transcription result is written to App Group.
    public static let transcriptionReady = "com.pivi.dictus.transcriptionReady" as CFString

    /// Posted by DictusApp when dictation status changes.
    public static let statusChanged = "com.pivi.dictus.statusChanged" as CFString

    /// Posted by keyboard extension to request DictusApp stop recording (keyboard -> app).
    public static let stopRecording = "com.pivi.dictus.stopRecording" as CFString

    /// Posted by keyboard extension to request DictusApp cancel recording (keyboard -> app).
    public static let cancelRecording = "com.pivi.dictus.cancelRecording" as CFString

    /// Posted by DictusApp when waveform energy data is written to App Group (app -> keyboard).
    public static let waveformUpdate = "com.pivi.dictus.waveformUpdate" as CFString

    /// Posted by keyboard extension to request DictusApp start recording (keyboard -> app).
    /// Used when the app is already running in background — avoids opening the app via URL.
    /// Fallback: if app doesn't respond within 500ms, keyboard opens dictus://dictate URL.
    public static let startRecording = "com.pivi.dictus.startRecording" as CFString

    /// Posted by DictusApp when AVAudioSession is interrupted (phone call, Siri, etc.)
    /// or when media services were reset by the OS. Consumers tear down dependent
    /// state — Live Activity ends, in-flight transcription is cancelled, the keyboard
    /// can show a "session interrupted" indicator if desired (issue #106).
    public static let audioSessionInterrupted = "com.pivi.dictus.audioSessionInterrupted" as CFString

    /// Posted by the keyboard extension when a polish engine is about to run
    /// (keyboard -> app, issue #361).
    ///
    /// The keyboard sets its own `.processing` stage locally — it draws the overlay,
    /// so there is nothing to ask for. What it cannot reach is the Live Activity,
    /// which is app-owned, and this is the whole payload: move the Dynamic Island to
    /// the LLM stage. It fires only once a model is really about to run, for the
    /// reason #267 established — the pass-through paths return in about a
    /// millisecond and a stage announced for them is a flicker.
    public static let polishWillRun = "com.pivi.dictus.polishWillRun" as CFString

    /// Posted by the keyboard extension when the tail of a dictation is finished —
    /// polished or not, inserted or refused (keyboard -> app, issue #361).
    ///
    /// DictusApp defers `endWithResult` until this arrives, so the Live Activity
    /// ends on the real end of the dictation rather than on the App Group write that
    /// hands it over. A 10 s watchdog covers the keyboard never getting here.
    public static let polishDidFinish = "com.pivi.dictus.polishDidFinish" as CFString

    /// Posted by the keyboard when it leaves for a document this dictation can no
    /// longer reach, while the generation is still running (keyboard -> app, #532).
    ///
    /// Not `polishDidFinish`: the dictation is not over. Until #532 the keyboard sent
    /// `polishDidFinish` here, the app read "nothing produced", forgot the hand-off,
    /// flashed "Done", and the real ending — almost always a refusal, with the
    /// polished text — arrived to a session nobody was waiting on. The card kept the
    /// raw and the user was told nothing. Same token as `polishDidFinish`
    /// (`SharedKeys.lastPolishedHandoffToken`), written before the post.
    ///
    /// The app parks the Live Activity on standby and keeps waiting. It shows no
    /// ending yet: the document can come back before the insertion gate runs, so only
    /// the final `polishDidFinish` knows whether the text was typed.
    public static let polishDisplayConcluded = "com.pivi.dictus.polishDisplayConcluded" as CFString

    /// Posted by DictusApp when the warm-state engine is released after the idle
    /// timeout (issue #106 Phase B). Consumers should treat the next dictation
    /// request as a cold start. Used to dismiss the Dynamic Island standby indicator
    /// so the UI no longer suggests "ready to dictate" when the engine is asleep.
    public static let warmStateReleased = "com.pivi.dictus.warmStateReleased" as CFString

    /// Share extension -> DictusApp: a voice note was dropped in the App Group inbox
    /// (#620). Only a live app receives it, which is the point — see `VoiceNoteHandoff`.
    public static let voiceNoteQueued = "com.pivi.dictus.voiceNoteQueued" as CFString

    /// DictusApp -> share extension: the queued note was taken, and transcription
    /// starts in the background (#620's warm path).
    public static let voiceNoteAccepted = "com.pivi.dictus.voiceNoteAccepted" as CFString

    /// DictusApp -> keyboard: a voice note transcript was written to the keyboard
    /// delivery directory (#637). Payload-free and best-effort: a suspended keyboard
    /// misses it, so the keyboard rereads the directory on every appearance anyway.
    /// The post only shortens the wait for a keyboard that is already on screen.
    /// Never `transcriptionReady`: that one means "insert this dictation now".
    public static let voiceNoteResultReady = "com.pivi.dictus.voiceNoteResultReady" as CFString

    /// Keyboard -> DictusApp: the keyboard just wrote a voice note receipt — a note
    /// shown in the reader, or inserted (#639). A live DictusApp reconciles at once,
    /// so its cards and the island stop counting a note the user has already read in
    /// the keyboard, without waiting for the app's next foreground. Payload-free and
    /// best-effort like every Darwin signal: a suspended app misses it, and every
    /// app entry point reconciles anyway.
    public static let voiceNoteKeyboardReceipt = "com.pivi.dictus.voiceNoteKeyboardReceipt" as CFString

    /// DictusApp -> keyboard: the accent colour's App Group keys changed (#1186). A
    /// keyboard on screen rereads them and repaints at once (`AccentRefresh`).
    /// Payload-free and best-effort: a suspended keyboard misses it, so the keyboard
    /// rereads on every appearance anyway.
    public static let accentChanged = "com.pivi.dictus.accentChanged" as CFString
}

/// Global callback registry for Darwin notifications.
/// Must be at module level because CFNotificationCenter callbacks are C function pointers
/// that cannot capture Swift context. The registry is thread-safe via NSLock.
private let _darwinCallbackLock = NSLock()
private var _darwinCallbacks: [String: () -> Void] = [:]

/// C-compatible callback dispatched by CFNotificationCenter.
/// No context captured — looks up handler in the global registry by notification name.
private let _darwinCallback: CFNotificationCallback = { _, _, cfName, _, _ in
    guard let cfName = cfName else { return }
    let key = cfName.rawValue as String
    _darwinCallbackLock.lock()
    let cb = _darwinCallbacks[key]
    _darwinCallbackLock.unlock()
    cb?()
}

/// Helper to post and observe Darwin notifications.
/// Thread safety: `_darwinCallbacks` is protected by `_darwinCallbackLock`.
public enum DarwinNotificationCenter {

    public static func post(_ name: CFString) {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(name),
            nil, nil, true
        )
    }

    public static func addObserver(
        for name: CFString,
        callback: @escaping () -> Void
    ) {
        _darwinCallbackLock.lock()
        _darwinCallbacks[name as String] = callback
        _darwinCallbackLock.unlock()

        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            _darwinCallback,
            name,
            nil,
            .deliverImmediately
        )
    }

    /// Remove a specific observer by notification name.
    /// Prefer this over removeAllObservers() for safer cleanup.
    public static func removeObserver(for name: CFString) {
        CFNotificationCenterRemoveObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            CFNotificationName(name),
            nil
        )
        _darwinCallbackLock.lock()
        _darwinCallbacks.removeValue(forKey: name as String)
        _darwinCallbackLock.unlock()
    }

    /// Remove all registered observers.
    public static func removeAllObservers() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        _darwinCallbackLock.lock()
        let names = Array(_darwinCallbacks.keys)
        _darwinCallbacks.removeAll()
        _darwinCallbackLock.unlock()

        for name in names {
            CFNotificationCenterRemoveObserver(
                center,
                nil,
                CFNotificationName(name as CFString),
                nil
            )
        }
    }
}
