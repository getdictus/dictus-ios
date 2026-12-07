# Proof for PR #1153 (issue #1152)

Simulator iPhone 17, iOS 26.5, Debug build, `-DictusDebugInjectDictationFailure slowTranscription`
(15 s of `transcribing` with the audio engine stopped, then the keyboard hand-off), Dictus keyboard in Safari.

- **before**: fix removed (develop's keyboard, stage heartbeat not armed), injection kept.
  `watchdogReset staleState=transcribing heartbeatAgeMs=5057` 5 s into the stage, "Enregistrement interrompu. Réessayez." shown 11 s before the text.
- **after**: branch head `935ce09e`. 15 s in `transcribing`, no `watchdogReset`, no message, `keyboardTextInserted`.

Proof-only branch: never merge.
