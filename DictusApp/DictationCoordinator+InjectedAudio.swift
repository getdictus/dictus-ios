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
}
#endif
