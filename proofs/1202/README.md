# Proofs for #1202 (swipe-back screen, #1185)

Captures of the code at 9b4eb30d on iOS 27.2 simulators (iPhone 17 Pro, iPad Pro 11" M5, iPhone Duo open and closed), at 1 px per point, status bar at 09:41. `iphone-before-*` is develop at fbdbde99.

- No model is installed on the simulators, so the stage inside the drawing is at rest (mic, flat waveform). On a device the cold start is recording, and the stage shows the stop button and the live waveform.
- DictusApp is iPhone-only (`TARGETED_DEVICE_FAMILY = 1`), so on an iPad it runs in compatibility mode and the drawing is that window: `ipad-compat-after-*`. `ipad-after-*` is the same commit built with `TARGETED_DEVICE_FAMILY=1,2` on the command line, to show the native iPad window. Nothing in the PR changes the device family.
- The drawn Duo column shows the simulator's real clock; the status bar override only changes the system's.
