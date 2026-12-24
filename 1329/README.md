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

## Tests

- `swift-test.txt`: `DictusCore`, 5,367 tests, 9 skipped, 0 failures (microphone and outline tests listed).
- `app-tests.txt`: `DictusAppTests`, 121 tests, 0 failures (iOS 27.2). Run before the menu's last layout change and the first-frame fix, both app views these tests do not cover; CI runs them on the head.
- `smoke-test.txt`: `scripts/simulator-smoke-test.sh` on the final code.

## Device only

AirPods, a wired or USB microphone, CarPlay, and how long the drawing stays on its first frame during a real Bluetooth start.
