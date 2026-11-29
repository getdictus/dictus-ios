# #985 captures: Dictus in an iPadOS 26 split, before and after a rotation

iPad audit #783, item 4: in a split, the Dictus window is wider than its tile, and after a rotation it stays partly off screen. These captures reproduce it on `develop` at `f586e76a` and show where it comes from: the iPadOS compatibility window that every iPhone-only app gets, not Dictus code.

## What was measured

- **Dictus is iPhone-only** (`TARGETED_DEVICE_FAMILY = 1`), so on an iPad it runs in a compatibility window: a 390×844 pt iPhone canvas (375×667 on the iPad mini), scaled up as one block. The window keeps that aspect ratio. In a tile it is scaled to the tile's height, so it comes out wider than the tile. iPadOS aligns its right edge with the tile and pushes the left edge off screen, or lets it overlap the neighbour.
- **A 10-line iPhone-only SwiftUI app does exactly the same** (`control-*.png`: an orange `WindowGroup`, no scene code, built outside the repository). Same tile, same off-screen left edge, same result after rotation. Dictus' scene handling (`DictusSceneDelegate` only reads the launch URL) plays no part.
- **`UIRequiresFullScreen` is ignored.** Added to the built Dictus app's `Info.plist`, then compiled into a second control app: both still open as resizable windows, offer the tile menu, and clip in a split (`control-requires-full-screen-half.png`).
- **Rotation changes nothing.** The canvas stays a portrait iPhone in landscape and floats over the other window; back in portrait, the window returns to the same clipped tile.
- **The clipped frame outlives the app.** Terminate, relaunch, even uninstall and reinstall: iPadOS restores the same off-screen frame (`pro13-relaunch-still-offscreen.png`). The frame belongs to the app's identity, not to its install.
- **The user can get the window back.** Swipe down from the top edge to show the menu bar, then « Fenêtre › Au centre » (or `^ fn C` on a hardware keyboard) brings the whole window back on screen (`pro13-recovery-*.png`). Dragging the window's top edge also works (audit #783).

The only app-side fix is to stop being an iPhone app on the iPad: a universal build that lays itself out at iPad sizes. That is #125 (2.2), not a bug fix.

## Captures

| Case | iPad Pro 13" (M5) | iPad mini (A17 Pro) |
| --- | --- | --- |
| 1/2, portrait | `before-pro13-half.png` | `before-mini-half.png` |
| 1/2, landscape | `before-pro13-half-landscape.png` | `before-mini-half-landscape.png` |
| 1/2, back to portrait | `before-pro13-half-after-rotation.png` | `before-mini-half-after-rotation.png` |
| 1/3, portrait | `before-pro13-third.png` | `before-mini-third.png` |
| 1/3, landscape | `before-pro13-third-landscape.png` | not kept |
| 1/3, back to portrait | `before-pro13-third-after-rotation.png` | `before-mini-third-after-rotation.png` |
| 2/3 | `pro13-two-thirds-drag-drops-neighbour.png` | `mini-two-thirds-snaps-back-to-half.png` |

2/3 could not be reached with Dictus on the larger side. On the mini the divider snaps back to 1/2. On the Pro, dragging the divider past 1/2 dropped the neighbour out of the tiling and left Dictus alone, still clipped. At 2/3 the tile would be wider than the scaled canvas, so the window should fit; that is inferred, not captured.

Other files: `pro13-relaunch-still-offscreen.png`, `pro13-recovery-window-menu.png`, `pro13-recovery-centred.png`, `control-iphone-only-app-half.png`, `control-requires-full-screen-half.png`, `control-after-rotation.png`.

## How they were taken

- 2026-11-29, Xcode 27.2, iOS 26.5 runtime, Debug build of `f586e76a`. Simulators « iPad Pro 13-inch (M5) » and « iPad mini (A17 Pro) », in « Apps en fenêtres » mode, created for the run and deleted after it. The neighbour app is Réglages.
- Tiling was driven headlessly with `axe` through the iPadOS window controls and menu bar (`docs/agents/simulator.md`, section 5). Rotation was driven by a throwaway UI-test bundle, outside the repository, that sets `XCUIDevice.shared.orientation`.
- Landscape images are rotated upright. All images are 1200 px on the long side, 256 colours.
- Not tested: iPadOS 27, Stage Manager, a physical iPad.
