# #985 re-check on develop after #1311 (native iPad windows)

Proof-only branch, never merged. No code change came out of this check.

## Setup

- Build: `develop` at `33391904` (merge of #1325), Debug, Xcode 27.3, signed ad hoc, launched with `verify-dictus-ios` `launch.sh --skip-onboarding`.
- Device: iPad Pro 13-inch (M5) simulator, iOS 26.5 runtime, created for the run, slimmed with simslim, deleted after. iPadOS windowed-apps mode (the default on this runtime). Neighbour app: Réglages.
- Driving: `axe` through the menu bar (swipe down from the top edge, then « Fenêtre › Déplacer et redimensionner › Droite et gauche » and « Fenêtre › Slide Over › Passer à la fenêtre Slide Over de droite »), divider drags with `axe swipe`, rotation through a throwaway UI-test bundle setting `XCUIDevice.shared.orientation`, terminate and relaunch with `simctl`.
- Frames: read from the accessibility tree (`axe describe-ui`), in points. Screen: 1032 × 1376 portrait, 1376 × 1032 landscape.

## Result: #985 does not reproduce

Since #1311 the app is universal, so iPadOS no longer puts it in the iPhone compatibility window that #1121 identified as the cause. In every tile the window is exactly the tile, the content lays itself out at that width (tab bar at the bottom in narrow tiles, at the top in wide ones), and the window controls stay on screen.

| Situation | Dictus frame (pt) | Capture |
| --- | --- | --- |
| 1/2, portrait | 511 × 1376 | `01` |
| 1/2, rotated to landscape | 683 × 1032 | `02` |
| 1/2, back to portrait | 511 × 1376 | `03` |
| 1/2, after terminate and relaunch | tile restored, whole | `04` |
| ~1/3, portrait (divider snap) | 394 × 1376 | `05` |
| ~1/3, landscape | 508 × 1032 | `06` |
| ~1/3, landscape rotated to portrait | 394 × 1376 | `07` |
| ~1/3, back to landscape | 508 × 1032 | `08` |
| ~2/3, landscape | 870 × 1032 | `09` |
| ~2/3 landscape rotated to portrait | 394 × 1376 (iPadOS restores the portrait ratio last used) | `10` |
| ~2/3, back to landscape | 870 × 1032 | `11` |
| ~2/3, after terminate and relaunch | 870 × 1032 | `12` |
| ~2/3, portrait | 645 × 1376 | `13` |
| Slide Over, portrait | 375 × 1312 | `14` |
| Slide Over, rotated to landscape | whole, controls reachable | `15` |
| Slide Over, back to portrait | 375 × 1312 | `16` |
| Slide Over, terminate and relaunch, no other window | whole, content drawn | `17` |

iPadOS keeps one tile ratio per orientation: rotating a tile set in the other orientation brings back the ratio last used there (`10`). That is the system's tiling, not the app.

## Residual, not ours: black Slide Over window after a relaunch

With another window behind it (Réglages), terminating the app while it is in Slide Over and relaunching it with `simctl launch` leaves the Slide Over window black: frame and window controls in place, no content (`18`, 3 out of 3 first relaunches). Launching again brings the app back full screen and drawn (`19`). With no window behind, the relaunch draws normally (`17`, and 5 out of 5 in a loop).

A 5-line SwiftUI app with no scene code at all (`WindowGroup { Color.orange }`, universal) does exactly the same (`20`, `21`), and so does a second control with the same app-delegate scene configuration as Dictus (`22`, `23`), with `UIApplicationSupportsMultipleScenes` true or false. Réglages in Slide Over relaunches drawn (`24`, `25`) but was alone on screen. So this is iPadOS or the simulator's relaunch path, not Dictus's scene handling. Not checked on a physical iPad, where a user reopens the app by tapping it, not through `simctl launch`.

## Not tested

- A physical iPad (persistent tiling and relaunch across a real app kill).
- Stage Manager, the iPad mini, iOS 27 runtimes.
