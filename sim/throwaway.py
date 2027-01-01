# Applied to the tree under proof only. A dictation "made in Dictus" without microphone, speech model or Apple
# Intelligence: the samples and the Stop are the app's own path, the transcript and the Smart Mode are fixed.
def ed(p,pairs):
    t=open(p).read()
    for a,b in pairs:
        assert t.count(a)==1,(p,a[:60],t.count(a)); t=t.replace(a,b)
    open(p,'w').write(t)
ed('DictusApp/DictationCoordinator.swift',[
 ('try await waitingForNeuralEngine { try await self.ensureEngineReady() }','if TEMPProof.mode == nil { try await waitingForNeuralEngine { try await self.ensureEngineReady() } }'),
 ('try await transcriptionService.transcribe(audioSamples: samples, languagePolicy: languagePolicy)\n                )\n                run.stage = .afterTranscription',
  'TEMPProof.mode != nil ? try await TEMPProof.transcript()\n                        : try await transcriptionService.transcribe(audioSamples: samples, languagePolicy: languagePolicy)\n                )\n                run.stage = .afterTranscription')])
# A start without microphone: everything before it, « Dictée en cours » and the return included, is the app's own.
ed('DictusApp/DictationCoordinator.swift',[
 ('guard DictationReadiness.canDictate(defaults: defaults) else {\n            PersistentLog.log(.dictationFailed(error: "No model downloaded"))','guard TEMPProof.mode != nil || DictationReadiness.canDictate(defaults: defaults) else {\n            PersistentLog.log(.dictationFailed(error: "No model downloaded"))'),
 ('defer { self.endColdStartAssertion(reason: "task-exit") }\n                defer { finishMicrophonePreparation(session) }\n                do {\n','defer { self.endColdStartAssertion(reason: "task-exit") }\n                defer { finishMicrophonePreparation(session) }\n                do {\n                    if TEMPProof.mode != nil { TEMPProof.record(self); return }\n')])
ed('DictusApp/DictationCoordinator.swift',[('    private(set) var dictationOrigin','    var dictationOrigin')])
ed('DictusApp/DictusApp.swift',[('        ModelHub.offlineMode = true\n','        ModelHub.offlineMode = true\n        TEMPProof.start()\n')])
p='DictusApp/Polish/PolishCoordinator.swift'
ed(p,[('import DictusCore\n','@testable import DictusCore\n')])
open(p,'a').write('''
// THROWAWAY: simulator proof only
@MainActor
enum TEMPProof {
    /// "tap": the Smart Mode takes 36 s. "fail": its first call fails.
    static let mode = UserDefaults.standard.string(forKey: "TEMPProof")

    final class Engine: PolishEngineProtocol, @unchecked Sendable {
        let identifier = "temp"
        var calls = 0
        func polish(raw: String, targetLanguage: SupportedLanguage, task: PolishTask) async throws -> String {
            calls += 1
            if await TEMPProof.mode == "fail", calls == 1 {
                try await Task.sleep(for: .seconds(1))
                throw NSError(domain: "TEMPProof", code: 1)
            }
            try await Task.sleep(for: .seconds(await TEMPProof.mode == "tap" ? 36 : 1))
            return "Meet tomorrow at ten in front of the station."
        }
    }
    /// "kbd": a dictation asked for by the keyboard, whose transcription takes 36 s.
    static func transcript() async throws -> String {
        if mode == "kbd" { try await Task.sleep(for: .seconds(36)) }
        return "Rendez-vous demain à dix heures devant la gare."
    }
    static func record(_ coordinator: DictationCoordinator) {
        _ = UIApplication.shared.beginBackgroundTask()
        coordinator.audioEngine.audioSamples = [Float](repeating: 0.1, count: 16_000 * 4)
        coordinator.audioEngine.isRecording = true
        beat()
        coordinator.updateStatus(.recording)
    }
    /// The sign of life the audio thread writes every second while it records.
    static func beat() {
        guard DictationCoordinator.shared.audioEngine.isRecording else { return }
        AppGroup.defaults.set(Date().timeIntervalSince1970, forKey: SharedKeys.recordingHeartbeat)
        AppGroup.defaults.synchronize()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { beat() }
    }
    struct Sink: PolishEventSink { func record(_ entry: PolishDebugEntry) async {} }

    static func start() {
        guard mode != nil else { return }
        AppGroup.defaults.set(true, forKey: SharedKeys.debugAppleIntelligenceForced)
        AppGroup.defaults.set(true, forKey: SharedKeys.debugProEntitlementForced)
        AppGroup.defaults.set(true, forKey: SharedKeys.modelReady)
        // "give": A1, a dictation the keyboard asked for, is recording and goes on (#1457).
        if mode == "give" {
            SmartModeStore.disarm()
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: "A1")
                DictationCoordinator.shared.dictationOrigin = .keyboard
                DictationCoordinator.shared.recordKeyboardRequest(for: .keyboard)
                record(DictationCoordinator.shared)
            }
            return
        }
        // "cold": Dictus opened by the keyboard's own tap, no dictation of ours.
        if mode == "cold" { SmartModeStore.disarm(); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            PolishCoordinator.shared.service = PolishService(sink: Sink(), engine: Engine(), now: Date.init)
            if mode == "kbd" { SmartModeStore.disarm() } else { SmartModeStore.arm(SmartModeCatalogue.translate(to: .english)) }
            // The simulator ends a suspended app within seconds without it.
            _ = UIApplication.shared.beginBackgroundTask()
            let coordinator = DictationCoordinator.shared
            if mode == "kbd" {
                KeyboardDictationRequest.markRequested(in: AppGroup.defaults, requestID: "A1")
                coordinator.dictationOrigin = .keyboard
                coordinator.recordKeyboardRequest(for: .keyboard)
            }
            coordinator.audioEngine.audioSamples = [Float](repeating: 0.1, count: 16_000 * 4)
            coordinator.audioEngine.isRecording = true
            coordinator.updateStatus(.recording)
            coordinator.stopDictation(playsStopSound: false)
        }
    }
}
''')
