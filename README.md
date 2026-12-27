# Screenshots for #1429 (issue #1421)

iPhone 17 simulator, iOS 27.2, taken inside `testTwoMicTapsAfterAFailedWarmInferenceDoNotRaiseThePreparationScreen` with a drawing step that is not in the PR. The warm inference is made to fail by the test's engine. Whisper Small is recorded as downloaded with no file on disk.

- `before-tap1.png`, `before-tap2.png`: behaviour of develop 5a7ab308. Each tap raises the preparation screen.
- `after-tap1.png`, `after-tap2.png`: 2c80e83d946f6a942cd07395c91079e3c59decbb. The tap would start a dictation, so the app stays on Home. The test stops there: nothing is recorded.

# Release build and first tap with a real model (`real-model/`)

Everything below ran on 2c80e83d946f6a942cd07395c91079e3c59decbb, 27 and 28 December 2026, Xcode 27.3.

| Proof | Result |
| --- | --- |
| Release build for the simulator | `** BUILD SUCCEEDED **` |
| First tap after a real 10-minute idle release | records on that tap, no model preparation screen |
| Same, in the iPhone's event order (1-minute timeout) | records, start not dropped, no model preparation screen |
| First tap with a stand-in Bluetooth headset, after a real 10-minute idle release | records on that tap, input `BluetoothHFP`, no model preparation screen |

## Conditions

- iPhone 17 simulator, iOS 26.5, created for this, not slimmed. Debug build of the head. Both bundles print `2c80e83d9`.
- Model: Whisper Small (`openai_whisper-small`), copied from this Mac. Onboarding, the active model and the timeout were written in the App Group. The warm record was not: the app wrote it when it loaded the model (`ModelWarmth … action=recorded`), and it was there before the taps. Here the warm inference succeeded.
- No microphone: the simulator's permission was never granted. [`synthetic-input.m`](https://github.com/getdictus/dictus-ios/blob/proofs/1329/1329/synthetic-input.m) of #1329 replaces the input with a tone, and the app's debug option gives the transcriber a spoken French file. `microphone-watch.txt`: the Mac's input never ran.
- One tap on the Dictus keyboard's mic in Safari. The tap decision itself is not logged. A refusal logs `keyboard opened Dictus for model preparation` or `keyboard prepare-only URL`: neither line appears after any tap here.
- Every dictation was then stopped, and its text was inserted in Safari.
- `tools/`: the scripts, with the local paths replaced by `<…>`.

## 1. Release build

`release-build-tail.log`: command, free disk before and after, last 60 lines, and the commit stamped in both bundles.

## 2. First tap after 10 minutes

![Tap, Dictus opens, recording](real-model/first-tap-10min-frames.png)

One dictation, then nothing for 10 minutes. `warmStateReleased idleSeconds=600 reason=idleTimeout` at 22:16:47Z, tap at 22:16:54Z, recording at 22:16:55Z. Log: `first-tap-10min.log`. The « 14 jours de Dictus Pro » sheet was left open in Dictus since its first launch. It is not part of the tap.

### In the iPhone's order

Method of [#1343](https://github.com/getdictus/dictus-ios/tree/proofs/1343): DictusApp frozen with `SIGSTOP`, one tap, thawed 0.8 s later, the keyboard's start notification delivered again while the app handles the URL. **The timeout is 1 minute here.**

- #1343's `post-during-url.c` posted too late on this Mac: 10 attempts out of 10 recorded, none in the iPhone's order. `tools/late-notification.m` delivers the notification from inside the app instead, during the URL.
- `iphone-1` to `iphone-4`: 4 out of 4 in the iPhone's order (`appState=1`, « start already waiting »), 4 recordings.
- In `iphone-1`, and in the earlier `inproc-1` (same library, but it posted the notification instead of delivering it), the waiting start is what records. Both have `hasBeenActive=false`.
- In `iphone-2` to `iphone-4`, the state is the iPhone's (`isEngineDead=true hasBeenActive=true`), but the tap's own notification arrived once Dictus was active and started the recording first. They show that the start is not dropped and that no preparation screen opens, not that the waiting start records by itself in that state.
- All 25 attempts recorded (`replay-results.txt`).

## 3. First tap with a Bluetooth microphone

![Tap, Dictus opens, recording](real-model/first-tap-bluetooth-idle-frames.png)

`dictus.audioInputPreference` is `bluetooth`, with #1329's stand-in headset, whose link takes 1.5 s. Dictus launched, then left 10 minutes. `idleTimeout` at 23:19:01Z, tap at 23:19:06Z, route `BluetoothHFP` and recording at 23:19:08Z. Log: `first-tap-bluetooth-idle.log`. « Préparation du micro… » is the wait for the headset, not the model preparation screen.

After a dictation with the headset, Dictus releases the engine at once (`bluetoothInput-handoff`), so no idle timeout follows. That case was run too, 15 minutes after the dictation: same result (`first-tap-bluetooth.log`, `first-tap-bluetooth-frames.png`).

## Not proven

- Anything on an iPhone: a real suspension by iOS, the real order of events, a real Bluetooth headset, a real microphone.
- The failed warm inference of #1421 with a real model. Only the unit tests make it fail.
- The Release build was compiled, not run.
