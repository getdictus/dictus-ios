# Evidence for #1260 (#532): a refused insertion on the Live Activity

Not for merge. This branch is the PR head plus this folder.

## Setup

- Simulator « Dictus 532 »: iPhone 17 Pro, iOS 27.2, Xcode 27.2. Slimmed with `simslim on <udid> --keep com.apple.remindd --except widgets,store`, then shut down once the captures were done.
- Build: `DictusApp` Debug, ad-hoc signed (no CI signing flags), from PR head `90d26b84`.
- Driver: [`Proof532Tests.swift`](Proof532Tests.swift), a temporary hosted test that was never committed to the PR. It drives the real `LiveActivityManager` through `startStandbyActivity → transitionToRecording → transitionToTranscribing → transitionToProcessing → endWithResult(preview:ending:)`. It holds a background task while [`drive.sh`](drive.sh) brings Settings to the front with `simctl launch`, because the island only shows while Dictus is in the background.
- `simctl io screenshot` never draws the Dynamic Island. `simctl io recordVideo` does. The PNGs are contact sheets of the top of the screen, cut from the videos by [`strip.swift`](strip.swift). The red label on each row is its time in the video.

## Refused ending: `LiveActivityReadyEnding(handoff: .refused(...))`

![refused, compact](refused-compact.png)

A grey tray and « Non inséré » for about 4 s, then « Actif ». Video: [refused.mp4](refused.mp4).

Expanded island. The test pushed one extra update carrying an alert to make the system expand it, because there is no touch injection on this machine for a long press. The content is the same `ContentState.ready(..., ending: .keptInDictus, ...)`.

![refused, expanded](refused-expanded.png)

Video: [refused-expanded.mp4](refused-expanded.mp4).

## Inserted ending: `LiveActivityReadyEnding(handoff: .inserted(...))`, unchanged

![inserted, compact](inserted-compact.png)

A green « Prêt » for about 1 s, then « Actif ». Video: [inserted.mp4](inserted.mp4).

## Dwell, from the app's own log

[`live-activity-transitions.log`](live-activity-transitions.log), lifted from the App Group's `dictus_debug.log`:

| Run | `processing → ready` | `ready → standby` | Dwell |
| --- | --- | --- | --- |
| refused | 21:02:51 | 21:02:55 | 4 s |
| inserted | 21:04:28 | 21:04:29 | 1 s |
| refused (expanded) | 21:11:30 | 21:11:34 | 4 s |

## Tests

- [`app-tests.txt`](app-tests.txt): `RefusedInsertionLiveActivityTests` (6) and `SmartModeFailureCleanupTests` (1), with CI's timeouts. 7 passed.
- DictusCore: `swift test`, 4,988 tests, 0 failures (`LiveActivityReadyEndingTests`, 7, included).

## Not shown here

- The Lock Screen banner. There is no lock or touch injection on this machine.
- A real refusal from a real dictation: polish running, keyboard dismissed during it. That is Pierre's device test, in the PR's « Pierre's test ».
