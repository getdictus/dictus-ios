# Dictation from the keyboard

- **ID:** `dictation.keyboard`
- **Tier:** Gratuit (Free)
- **Targets:** DictusKeyboard + DictusApp + DictusCore
- **Screens:** `kbd.keys`, `kbd.no-full-access`, `kbd.recording`, `kbd.transcribing`, `kbd.dictation-undo`, `kbd.dictation-error`, `kbd.recovered-transcription` — see [screens.md](screens.md), which also maps the top bar's states

## Sub-features

- `dictation.start`: Tap the mic in the keyboard toolbar to start a dictation.
- `dictation.stop`: Stop with ✓: the transcript is inserted at the cursor.
- `dictation.cancel`: Cancel with ✕: nothing is inserted.
- `dictation.status`: Recording overlay states: starting, listening, transcribing, processing.
- `dictation.undo-insert`: « ↶ Annuler » in the bar for eight seconds after an insertion removes the inserted text; a keystroke or a caret move withdraws it (`kbd.dictation-undo`).
- `dictation.handoff`: The keyboard hands the recording to the app (warm through a notification, cold through the `dictus://dictate` URL after 500 ms), because the extension's memory limit keeps audio out of it.
- `dictation.requires-full-access`: Without Full Access the mic is disabled and the bar reads « Accès complet requis ».
- `dictation.device-gating`: On a pre-A14 iPhone or iPad the keyboard dictates only when Parakeet v3 is the active model (#963). With any other model active (a user who had Base before the update) the mic is greyed with « Choose Parakeet to dictate » (fr « Choisissez Parakeet pour dicter »). Log: `<KBD> … dictationSupportChanged supported=… activeModel=…`, `micTapRejectedUnsupportedDevice`.
- `dictation.recovered-banner`: When a dictation's text was produced but not inserted (the user left the field, typically during a call, `polishInsertionRefused`), the bar shows « Dictée interrompue. Votre texte est dans l'app Dictus. » until it is tapped or the next dictation starts, in any app (#860). The tap opens Dictus on Accueil with the text in « Dernière transcription », even after a relaunch: the text waits in the App Group key `dictus.recoveredTranscription`. Log: `<KBD> … openDictusApp details=intent=transcription`, `<APP> … component=recoveredTranscription … action=opened … chars=N`, `<KBD> … recoveredTranscriptionCleared details=reason=new-dictation`.
- `dictation.onboarding-gate`: Before onboarding is finished (#827), the mic (and the long-press mode rows) in another app only opens Dictus on onboarding: no recording, no error, no return to the host. Long-press → Dictus Pro opens onboarding, not the paywall. Inside Dictus (the onboarding practice field) dictation is allowed. Log: `<KBD> … micTapOpensOnboarding` / `micTapAllowedBeforeOnboarding reason=…`.

## How to get to it (user POV)

1. Install Dictus, add the keyboard in Réglages → Général → Clavier → Claviers, turn on Accès complet.
2. In any text field, long-press the globe and choose Dictus.
3. Tap the blue mic pill at the top right of the keyboard, speak, tap ✓.

## Driving it with axe + Argent

This is the recipe the skill was proven on (no model installed, so the chain must end in the expected failure). It needs onboarding finished — `launch.sh --skip-onboarding` — or, since #827, the mic only opens onboarding:

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh full-access
.claude/skills/verify-dictus-ios/scripts/drive.sh select-keyboard
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<KBD> .*fullAccess=true' 15
xcrun simctl terminate <udid> com.pivi.dictus   # force the cold-start path
M=$(.claude/skills/verify-dictus-ios/scripts/drive.sh log-mark)
.claude/skills/verify-dictus-ios/scripts/drive.sh kbd mic
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<KBD> keyboardMicTapped' 15 "$M"
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<APP> coldStartURLReceived isColdStart=true' 20 "$M"
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<APP> dictationFailed error=No model downloaded' 20 "$M"
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<KBD> statusChanged from=requested to=failed' 15 "$M"
```

The mic is not in the accessibility tree: `kbd mic` taps `inputView`'s trailing edge, 28 pt below its top. The four log lines are the proof, in that order (except the last, which may be written before `dictationFailed`: two processes, two write queues). `scripts/simulator-smoke-test.sh` runs the same chain as a pass/fail test.

**With a model, end to end** (run on 2026-10-20 for the screen map; only when the task asks for a recording, since it records the room). Install a model first (`models.transcription`), grant the simulator's microphone with `xcrun simctl privacy <udid> grant microphone com.pivi.dictus`, then `full-access` and `select-keyboard`. Warm the app with one take first: the first mic tap after Full Access is a cold start that brings DictusApp forward on « Dictée en cours »; tap the « ◀ Safari » breadcrumb at (35, 39) pt to go back, then ✕ to cancel that take.

```bash
M=$(.claude/skills/verify-dictus-ios/scripts/drive.sh log-mark)
.claude/skills/verify-dictus-ios/scripts/drive.sh kbd mic
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<KBD> statusChanged .*to=recording' 20 "$M"
say -v Eddy -r 150 "Bonjour, ceci est un test de dictée sur le simulateur."   # the Mac's speakers, heard by its mic
axe tap -x 357 -y 559 --udid <udid>     # ✓: the overlay's right pill, same place as the mic (inputView at y=531)
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<KBD> keyboardTextInserted' 30 "$M"
xcrun simctl io <udid> screenshot <run>/undo.png    # at once: « Annuler » lasts 8 s
```

The proof is the sequence `<KBD> statusChanged … to=recording`, `<APP> transcriptionStarted`, `<APP> transcriptionCompleted … words=N`, `<KBD> keyboardTextInserted`, `<APP> polishHandoff step=finished outcome=inserted chars=N`. The log never prints the text; `dictus.lastPolishedTranscription` in the App Group plist holds it (`plutil -p "$GROUP_DIR/Library/Preferences/group.solutions.pivi.dictus.plist"`). Screenshot `kbd.transcribing` with `simctl io … screenshot` in a loop right after ✓: `evidence.sh` is too slow for a state that lasts a few seconds.

This recipe proves the insertion and captures the undo **state** only: it does not tap « Annuler », so `dictation.undo-insert` itself (the inserted text removed) is not verified by it. « Annuler » sits in the bar's left slot, where ☰ is (`kbd menu` taps that spot); a run that wants the proof taps it within the 8 s and checks the field is back to what it held before the dictation.

**Recovered-text banner** (`dictation.recovered-banner`, run on 2026-10-29). The interruption itself needs a call, so the state is seeded the way the keyboard leaves it, with onboarding finished and DictusApp terminated (which makes the tap a cold launch, the relaunch case):

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.recoveredTranscription -string "Rappelle-moi d'appeler Camille demain matin."
.claude/skills/verify-dictus-ios/scripts/drive.sh select-keyboard     # the bar shows the banner
axe tap -x 164 -y 559 --udid <udid>                                  # the banner, centre-left of the bar
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log 'component=recoveredTranscription .*action=opened' 15
```

Accueil then shows the text in « Dernière transcription » (on a fresh install the trial announcement sheet covers it first; swipe it down) and the key is gone from the App Group plist. Seed again and `kbd mic` instead to see the banner dropped by a new dictation.

## Gotchas

- **A simulator lets a backgrounded app use the GPU and runs every Whisper stage on the CPU**, so the failure of #931 never happens there by itself. `drive.sh relaunch -DictusDebugRefuseBackgroundGPU YES` (Debug only) throws Core ML's error when a Whisper transcription runs in the background and the device's policy leaves a stage on the GPU: an iPad Pro M4 device inserts the text (`mel=cpuOnly`), an iPhone 17 fails (`mel=default`), although a real one works. It proves the policy, not the device. Pass it again after `full-access`, which kills DictusApp.
- **The banner's real trigger is device-only.** The seeded key proves the banner, the tap and the card; that a call during a dictation actually ends in `polishInsertionRefused` and the banner is a physical iPhone check (#860's acceptance).

- **The `kbd.recording` capture is stale (#1442).** `docs/agents/screens/kbd.recording.png` dates from 2026-10-20: it still shows the shadow around ✕ and ✓ that #1442 removes, cut by the keyboard's edge, and no green ring around ✓. #1442 carries no image, so the current look is on its proofs branch: [`kbd.recording-after.png`](https://github.com/getdictus/dictus-ios/blob/proofs/1442/kbd.recording-after.png) (recording state seeded through the App Group, no microphone).

- **A recording is the room.** A simulator records the Mac's microphone: what `say` plays through the speakers, and whatever else is said nearby, which ends up in the transcript. Do not start one unless the task asks, keep takes short, and never publish a transcript without reading it. Transcript quality is not a measurement: through speakers and a built-in mic, Small (quantifié) heard « Bonjour, si c'est un test de tes aiselles, c'est mieux le teur. » for the sentence above, after a sentence picked up from the room, and « *MUSIQUE*. » at the Mac's default input volume (34). Transcription timing is Mac silicon (~10 s for 9 s of audio here).
- **The input is muted at rest (#430).** Between dictations the engine stays warm for the 10-minute window, so a keyboard press with DictusApp in background still starts at once (#106), but its input is muted with `AVAudioApplication.shared.setInputMuted(true)`: iOS shows the orange microphone dot during a dictation only. Muted at the end of every dictation (stop, cancel, idle-invariant teardown) and after every warm-up (launch preload, foreground re-warm, warm-up on a running engine); unmuted first thing in `startRecording()`, and by the two full teardowns (the 10-minute release, standby power-off). An interruption's `.began` and a media-services reset leave the flag alone (the engine is stopped). When an interruption ends with the warm window still open, the engine restarts at rest and is muted again; a resume whose input stays open counts as failed, and abandoning it stops the engine and unmutes. The log only shows real changes (`setInputMuted` is skipped when the flag already has the wanted value):
  - `<APP> audioInputMuted context=<site> muted=true|false` (info). Sites: `collectSamples`, `warmUp`/`warmUp-alreadyRunning` and `interruptionResume` (`muted=true`); `startRecording`, `releaseWarmState-<reason>` (e.g. `releaseWarmState-idleTimeout`), `deactivateSession` and `interruptionResume-abandon` (`muted=false`). Every dictation logs `context=startRecording muted=false` before it records, unless the flag was already unmuted (e.g. after a release).
  - `<APP> audioInputMuteFailed context=<site> muted=… error=…` (warning). On `startRecording` the dictation fails instead of recording silence; it should never appear.
- **The simulator cannot show the orange dot.** A run here proves the call sites through the log at most, never the indicator: that is an iPhone check ([Physical test shortlist](../SKILL.md#physical-test-shortlist)). On the phone: after one dictation, the dot is gone at 0 s (within about a second), 30 s and 5 min; after opening DictusApp without dictating and going back to the host app, no dot; after the 10-minute window, no dot and `warmStateReleased` then `audioInputMuted context=releaseWarmState-idleTimeout muted=false`.
- **Not drivable:** the warm hand-off as a deterministic test (it depends on iOS keeping the app alive), auto-return to the host app, the keyboard's memory ceiling and the declared-height constraint (#166). Physical iPhone only.
- The pre-A14 gate renders on a device created as `iPhone-11` or `iPad-Pro--11-inch-` (identifier-based); write `dictus.activeModel` in the App Group plist to switch between the refused (Base) and the open (Parakeet) state. Anything gated on RAM never fires (the simulator reports the Mac's RAM), and the CPU-only Parakeet speed is not measurable there (Mac silicon).
- `simctl openurl dictus://dictate…` raises an « Ouvrir dans « Dictus » ? » alert that needs a tap.
- Granting Full Access kills DictusApp (`domain:tcc(11)`); Doctor then warns "DictusApp not running", which is expected.
- **Each keyboard instance reads its own Full Access (#1301).** The « Accès complet requis » bar and the paste offer read the `hasFullAccess` of the controller that built the view (`KeyboardFullAccess`), never `KeyboardState.controller`, which every instance overwrites. Each toolbar logs its decision when it first appears and each time Full Access changes for it, not on every appearance: `<KBD> diagnosticProbe component=ToolbarView instanceID=<id> action=fullAccessBanner details=hasFullAccess=true banner=false controllerID=<id>`. A cached controller that comes back with its toolbar still mounted and the same value writes no new line, which is expected. Switching apps with the keyboard up overlaps instances (`viewDidLoad … live=3`, then the previous one's `deinit … live=2`); each new controller logs `hasFullAccess=true banner=false` once. The line is at debug level: read it in `dictus_debug.log` or with `log stream --level debug` (`log show` does not keep it). The timing that broke build 77 is an iPhone check ([Physical test shortlist](../SKILL.md#physical-test-shortlist)).
