# Proof for PR #1329 (issues #1327 and #1380)

**Current head: 1de34be0be809ca5755ac3ac503f74f22cd28274** (develop 0a78d550 merged, 2026-12-27). The first four sections ran on it. The sections marked "2026-12-24" ran on earlier commits of the PR. Files not named here belong to the earlier version of the PR (background Bluetooth switch), dropped after the device test of 2026-12-24.

## Checks on the current head

- `swift-test.txt`: `DictusCore`, 5,513 tests, 9 skipped, 0 failures (microphone, audio flow and panel tests listed).
- `app-tests.txt`: `DictusAppTests`, 198 tests, 2 skipped, 0 failures (iPhone 18 Pro, iOS 27.2).
- `smoke-test.txt`: `scripts/simulator-smoke-test.sh`, pass.
- `swiftlint lint --strict`: 0.

## How the two scenarios ran without the Mac's microphone

A simulator records through the Mac's microphone. So the app under test, unmodified, was launched with a throwaway library (`synthetic-input.m`, not in the PR) that replaces the audio input: a quiet tone instead of samples, and a stand-in route (the built-in microphone or a headset called « Fake headset »). The text comes from the app's own debug option that swaps the recording for an audio file. The simulator's microphone permission stayed refused.

`microphone-watch.c` watched the Mac's input device and was set to kill the app if it started. In every run shown here it never started (`microphone-watch.txt`). In a first attempt, before the library also changed the session category, the Mac's input device did run for 18 seconds (14:22:14 to 14:22:32). The app had no input attached and read no sample from it. That attempt was stopped and is not used here.

**This proves** what Dictus does with a route: the pop-up, the setting, which port it asks for, the name shown, the hand-off to the keyboard. **Not proven:** a real Bluetooth route, real speech, and real start times.

## First tap after ten minutes without a dictation

iPhone 17, iOS 26.5, Automatic. One dictation from the keyboard at 14:23, then nothing. Dictus released its audio at 14:33:37 (`warmStateReleased idleSeconds=600`). Mic tapped at 14:34:47.

![Before the tap, Dictus opens, back in Safari, text inserted, second dictation](first-tap-after-ten-minutes.png)

| Since the tap | What happens |
|---|---|
| 0 ms | The keyboard asks Dictus to start. No engine is running, so Dictus leaves it to the next step |
| 524 ms | No answer: the keyboard opens Dictus |
| 594 ms | Dictus receives the request |
| 1.08 s | Recording starts (log) |

Back in Safari, the keyboard shows « Micro : iPhone » and the text is inserted. The second dictation starts without opening Dictus. Log: `first-tap-after-ten-minutes.txt`.

**Not proven:** an iPhone suspends Dictus after those ten minutes, the simulator kept it running. An iPhone where iOS closed Dictus meanwhile was not replayed either.

## The Bluetooth choice

![The menu, the pop-up, Stay on Automatic, Continue, after a relaunch, back on Automatic](bluetooth-setting-replayed.png)

Left to right: the menu, the pop-up, « Rester sur Automatique », « Continuer », the setting kept after a relaunch with no pop-up, back on Automatic. Stored values: `popup-choices.txt`.

Dictation from the keyboard with the stand-in headset, then on Automatic:

![Preparing, recording, the headset's name in the keyboard, text inserted, Automatic](bluetooth-dictation-stand-in-headset.png)

Dictus opens at each dictation, waits for the headset to become the route (1.5 s, set by the library), records, and the keyboard shows « Micro : Fake headset ». Dictus wrote that name itself, from the route it read. Back on Automatic with the headset still offered, two dictations in a row show « Micro : iPhone » and Dictus does not open. Log: `bluetooth-dictation-stand-in-headset.txt`.

## The iPad panel keeps its height

iPad Air 11" (M4), iPadOS 26.5, upright, docked. Keys, recording with the microphone line, the same recording after the name was removed by hand, transcribing.

![Keys, with the line, without it, transcribing](ipad-panel-height.png)

The keyboard declares 336 pt in all of them. With and without the line, the waveform's centre (pixel row 1980) and the timer (rows 2221 to 2254) are at the same place. Only « En écoute... » moves up by 4 pt, to make room for the line.

Landscape, same iPad, same four states:

![Landscape: keys, with the line, without it, transcribing](ipad-panel-height-landscape.png)

420.2 pt in all of them. With and without the line, the waveform's centre (row 1176) and the timer (rows 1501 to 1534) are at the same place, and « En écoute... » moves up by the same 4 pt. This run had no audio file, only the tone, so it ended with no text. Measures: `ipad-panel-height-landscape.txt`.

iPhone 17, iOS 26.5 unless said otherwise.

## The setting and the pop-up (2026-12-24)

Left to right: fresh install on Automatic, the menu with the subtitle, the pop-up, the row after the answer (Continue in French, Stay on Automatic in English).

![French](setting-menu-popup-fr.png)
![English](setting-menu-popup-en.png)

Nothing is stored while the pop-up is up.

## The microphone in use (2026-12-24)

![Keyboard and app](microphone-in-use-keyboard-and-app.png)

Left, the keyboard under « En écoute... ». Right, the app under the timer.

## The first frame of the swipe-back screen (#1380) (2026-12-24)

Cold start from the keyboard, filmed and read frame by frame. The screen fades in, so the light tones are stretched to make the first frames readable.

Before, on this branch without its last commit: the first frame is a square with no Dynamic Island.

![Before](cold-start-first-frames-before.png)

After: rounded, with the Dynamic Island, from the first visible frame.

![After](cold-start-first-frames-after.png)

## A long headset name (2026-12-24)

iPhone SE (3rd generation), iOS 26.5, 375 pt wide: the narrowest iPhone the simulator offers here. A simulator has no headset, so a local patch, not in the PR, supplied the name « AirPods Pro de Jean-Christophe-Alexandre, salon ».

App, largest standard text size (xxxLarge). Before, the line is 457 pt wide and runs off both edges. After, it is cut on one line inside 24 pt margins.

![App, largest text, before and after](long-name-app-largest-text-before-after.png)

App, default text size, before and after: this name just fits, so nothing changes.

![App, default text, before and after](long-name-app-default-text-before-after.png)

Keyboard, before and after: the same. Its line was already limited to one line inside 12 pt margins, with a fixed font and height, so its code is unchanged.

![Keyboard, before and after](long-name-keyboard-before-after.png)

With a still longer name (« ..., salon et bureau du premier étage »), after, default text size: both are cut with an ellipsis.

![App and keyboard, longer name](longer-name-app-and-keyboard-after.png)

## The caption on its own row (2026-12-24)

iPhone SE (3rd generation), iOS 26.5, same local patch for the name. Before is d0c44036.

Largest accessibility text size (AX5). Before, the caption (from 280.5 pt) covers the timer (down to 314 pt). After, the timer ends at 268.5 pt and the caption starts at 281.8 pt. The button does not move.

![Largest accessibility text, before and after](caption-row-largest-accessibility-text-before-after.png)

Default text size: the timer and the button are at the same place, the caption is one pixel (about 0.3 pt) lower.

![Default text, before and after](caption-row-default-text-before-after.png)

## A route change without audio (2026-12-24)

Commit 38d5578a, iPhone 17, iOS 26.5, keyboard open in Safari. Question: does the keyboard keep the old microphone name when the route changes and no `waveformUpdate` follows? **No.**

A local patch, not in the PR (`route-change-without-audio-probe.diff`), puts the dictation in `recording` with no audio engine, writes the shared name through the same property as a route change, and logs when the keyboard's view reads each name. The simulator has no headset, so no real route changed.

- Two runs, 0 `waveformUpdate` received by the keyboard.
- 21 name changes measured: 1 to 357 ms from the write to the view, median 17 ms.
- Five more writes in run 1 are not counted: iOS ran the app's delayed timers together, so four were replaced within 1 ms and one was the name already shown.
- In run 2's video every one of the 13 changes is visible, in the same order and at matching times.
- When the heartbeat stops too, the overlay goes away 3.4 and 4.8 seconds after, with the new name until then.

Below, run 2: AirPods Pro, iPhone, no input, then the name after the heartbeat stopped, and the keyboard back.

![The caption with no audio](route-change-without-audio.png)

Times: `route-change-without-audio.txt`.

## Tests of the earlier commits (2026-12-24)

- `new-tests-38d5578a.txt`: the two tests of 0caac78a, each run alone on 38d5578a.
- `app-tests-without-fix.txt`: the two microphone-name tests failing without their fix.

## Device only

AirPods, a wired or USB microphone, CarPlay, how long the drawing stays on its first frame during a real Bluetooth start, and the first tap after ten minutes on an iPhone that suspended or closed Dictus.
