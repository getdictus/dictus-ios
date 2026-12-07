# Swipe typing settings, iOS — evidence for getdictus/dictus-android#488

Réglages › Clavier, section « Saisie par glissement », for a side-by-side with Android.

- **develop:** `c86b9b1ac5ea16b6138363bc151d9382837b2105` (origin/develop on 2026-12-07; `DictusBuildInfo.plist` reads `c86b9b1a`)
- **Build:** `DictusApp`, Release configuration, iOS Simulator, Xcode 27.2 (27B52), no code change
- **Device:** iPhone 17 simulator, iOS 27.2 (24B8117), French (`fr-FR`), slimmed with simslim, status bar overridden to 09:41
- **Captures:** 1206×2622, taken by XCUITest (`XCUIScreen.main.screenshot()`) from a throwaway runner outside the repository

| File | State | How it was set |
| --- | --- | --- |
| `swipe-typing-on.png` | « Saisie par glissement » on, « Afficher la trace » on | App Group defaults written with the app stopped: `dictus.keyboard.swipeTyping = YES`, `dictus.keyboard.swipeTrail = YES`; then Réglages › Clavier opened by taps |
| `swipe-typing-off.png` | « Saisie par glissement » off, « Afficher la trace » disabled (greyed, keeps its stored value, on) | One tap on the « Saisie par glissement » switch from the first state; the App Group then reads `dictus.keyboard.swipeTyping = 0` |

Onboarding was skipped with `dictus.hasCompletedOnboarding = YES`; the first-launch « Dictus Pro est arrivé » sheet was closed with its button before navigating.
