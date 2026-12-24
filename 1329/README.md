# Proof for PR #1329 (issues #1327 and #1380)

Simulator: iPhone 17, iOS 26.5, Debug build. The files not named here belong to the earlier version of the PR (background Bluetooth switch), dropped after the device test of 2026-12-24.

## The setting and the pop-up

Left to right: fresh install on Automatic, the menu with the subtitle, the pop-up, the row after the answer (Continue in French, Stay on Automatic in English).

![French](setting-menu-popup-fr.png)
![English](setting-menu-popup-en.png)

`popup-choices.txt`: what is stored at each step. Nothing is stored while the pop-up is up.

## The microphone in use

![Keyboard and app](microphone-in-use-keyboard-and-app.png)

Left, the keyboard under « En écoute... ». Right, the app under the timer.

## The first frame of the swipe-back screen (#1380)

Cold start from the keyboard, filmed and read frame by frame. The screen fades in, so the light tones are stretched to make the first frames readable.

Before, on this branch without its last commit: the first frame is a square with no Dynamic Island.

![Before](cold-start-first-frames-before.png)

After: rounded, with the Dynamic Island, from the first visible frame.

![After](cold-start-first-frames-after.png)

## A long headset name

iPhone SE (3rd generation), iOS 26.5, 375 pt wide: the narrowest iPhone the simulator offers here. A simulator has no headset, so a local patch, not in the PR, supplied the name « AirPods Pro de Jean-Christophe-Alexandre, salon ».

App, largest standard text size (xxxLarge). Before, the line is 457 pt wide and runs off both edges. After, it is cut on one line inside 24 pt margins.

![App, largest text, before and after](long-name-app-largest-text-before-after.png)

App, default text size, before and after: this name just fits, so nothing changes.

![App, default text, before and after](long-name-app-default-text-before-after.png)

Keyboard, before and after: the same. Its line was already limited to one line inside 12 pt margins, with a fixed font and height, so its code is unchanged.

![Keyboard, before and after](long-name-keyboard-before-after.png)

With a still longer name (« ..., salon et bureau du premier étage »), after, default text size: both are cut with an ellipsis.

![App and keyboard, longer name](longer-name-app-and-keyboard-after.png)

## The caption on its own row

iPhone SE (3rd generation), iOS 26.5, same local patch for the name. Before is d0c44036.

Largest accessibility text size (AX5). Before, the caption (from 280.5 pt) covers the timer (down to 314 pt). After, the timer ends at 268.5 pt and the caption starts at 281.8 pt. The button does not move.

![Largest accessibility text, before and after](caption-row-largest-accessibility-text-before-after.png)

Default text size: the timer and the button are at the same place, the caption is one pixel (about 0.3 pt) lower.

![Default text, before and after](caption-row-default-text-before-after.png)

## A route change without audio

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

## Tests

On 38d5578a, the head of the PR: `new-tests-38d5578a.txt`, the two tests its last code commit adds, each run alone, pass (`DictusCore` on the Mac, `DictusAppTests` on iOS 26.5). The full suites on this commit are left to the iOS CI job.

On cd7954e6, before that commit:

- `swift-test.txt`: `DictusCore`, 5,373 tests, 9 skipped, 0 failures (microphone, first-sample, audio flow, call-site and outline tests listed).
- `app-tests.txt`: `DictusAppTests`, 131 tests, 0 failures (iOS 27.2). `app-tests-without-fix.txt`: the two new microphone-name tests failing without the last commit's fix.
- `smoke-test.txt`: `scripts/simulator-smoke-test.sh`, pass.

## Device only

AirPods, a wired or USB microphone, CarPlay, and how long the drawing stays on its first frame during a real Bluetooth start.
