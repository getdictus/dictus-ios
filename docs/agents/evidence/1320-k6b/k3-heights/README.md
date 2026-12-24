# Docked iPad recording panel with K3's heights (#1320, PR #1321)

Build `ea3c8c684` (develop `c48991c1` merged), 2026-12-24. Dictation state seeded through the App Group: no microphone, no Full Access.

iPad Air 11" (M4) simulator, iOS 27.2, in points:

| Pose | Keyboard height at rest / recording / transcribing / at rest again | ✕ left edge to ✓ right edge | Waveform | Timer centre |
|---|---|---|---|---|
| Portrait, 820 wide | 411.5 / 411.5 / 411.5 / 411.5 | 8.5 to 811.5 | 9 to 811 | 410.2 (screen centre 410) |
| Landscape, 1180 wide | 495.5 / 495.5 / 495.5 / 495.5 | 14.5 to 1165.5 | 15 to 1165 | 590.2 (screen centre 590) |

The measured heights include iPadOS's 75 pt of chrome. The same values came back 2 s after each rotation and after each move between floating and docked. The keyboard extension kept the same process throughout, with no crash report.

iPhone 17 simulator, iOS 26.5, portrait, against a build of develop `c48991c1`: 0 differing pixels in the keyboard at rest and while recording. While transcribing, only the rows of the animated waveform differ.
