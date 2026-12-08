# Proofs for #1170 (refs #1068)

Simulator iPhone 17, iOS 27.2, Xcode 27.2, Debug build of `feature/1068-spoken-numbers-to-digits` (working tree identical to `d107873a`; the build info stamps `2a58b0f5`, the last commit when the build started, before the wiring was committed unchanged). Parakeet v3 copied from the Mac's FluidAudio cache, keyboard language `en`.

- `experiments-switch-off.png`: Réglages › Clavier › Expériences, « Nombres en chiffres » off by default.
- `experiments-switch-on.png`: the same switch on (App Group `dictus.dictation.spokenNumbersToDigits = 1`).
- `dictation-result.png`: an in-app dictation with the switch on. The recording was replaced by `elevenlabs/en/en-01-move-meeting.wav` of dictus-test-voices (`-DictusDebugInjectAudio`, Debug only; the clip itself is not copied here).
- `unified-log.txt`: the Debug log line with both texts: `raw=… to three thirty in the afternoon?` → `final=… to 3:30 in the afternoon?`.
- `dictus-debug-log.txt`: the persistent log of the same dictation: injected samples, language resolution (`engine=PK stt=en`), transcription, `SpokenNumbers … action=converted chars=76->68`.
