// DictusApp/DictationCoordinator+InjectedAudio.swift
// Debug only: a recording replaced by an audio file, for simulator proofs of what follows
// the transcription (#1068).
import Foundation
import DictusCore

#if DEBUG
extension DictationCoordinator {

    /// `-DictusDebugInjectAudio <path>` on the launch line replaces every recording of an
    /// in-app or keyboard dictation by the file at `path`, read as the corpus format of
    /// dictus-test-voices (44-byte header, PCM s16le, 16 kHz, mono):
    /// `xcrun simctl launch <udid> com.pivi.dictus -DictusDebugInjectAudio /tmp/clip.wav`.
    ///
    /// WHY: a simulator records the Mac's microphone, so a dictation there transcribes the
    /// room. With the file in its place, the transcript, the custom vocabulary, the
    /// spoken-number pass and the hand-off run on known speech. The recording still starts
    /// and stops as usual; its samples are dropped here, before anything reads them.
    ///
    /// The path must be readable by the app: on a simulator, the Mac's `/tmp` is.
    /// Debug only: nothing of it is compiled into a TestFlight or App Store build.
    static func injectedAudio(replacing recorded: [Float]) -> [Float] {
        let argument = "DictusDebugInjectAudio"
        guard let path = UserDefaults.standard.string(forKey: argument) else { return recorded }
        guard let data = FileManager.default.contents(atPath: path), data.count > 44 else {
            PersistentLog.log(.diagnosticProbe(
                component: "InjectedAudio", instanceID: "dictation", action: "unreadable",
                details: "kept the recording"
            ))
            return recorded
        }
        let samples = data.dropFirst(44).withUnsafeBytes { raw in
            raw.bindMemory(to: Int16.self).map { Float(Int16(littleEndian: $0)) / 32_768 }
        }
        PersistentLog.log(.diagnosticProbe(
            component: "InjectedAudio", instanceID: "dictation", action: "replaced",
            details: "recordedSamples=\(recorded.count) injectedSamples=\(samples.count)"
        ))
        return samples
    }

    /// Failures `-DictusDebugFailTranscriptions <count>` still owes this launch.
    private static var failuresLeft = UserDefaults.standard.integer(forKey: "DictusDebugFailTranscriptions")

    /// `-DictusDebugFailTranscriptions <count>` on the launch line makes the first `count`
    /// transcriptions of this launch throw what Whisper Turbo throws on the iPad Pro M4
    /// (#931), after a real recording and in place of the engine call. The next ones run.
    ///
    /// Unlike `-DictusDebugInjectDictationFailure`, which plays the ending alone, this one
    /// goes through the recording and the whole of `stopDictation` (#933).
    static func throwInjectedTranscriptionFailure() throws {
        guard failuresLeft > 0 else { return }
        failuresLeft -= 1
        PersistentLog.log(.dictationFailed(error: "injected transcription failure (left=\(failuresLeft))"))
        throw NSError(domain: "com.apple.CoreML", code: 0, userInfo: [
            NSLocalizedDescriptionKey: "Unable to compute the asynchronous prediction using ML Program"
        ])
    }
}
#endif
