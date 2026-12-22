# Proof for #1331: the whole Pro card and History row answer taps

Proof-only branch, never merged. Simulators, iOS 26.5, 1 px per point; nothing here is a physical device.

- **Before:** `develop` at `26fba91f`. **After:** `20f8c0a7`. Debug builds, sha read in `DictusBuildInfo.plist`.
- **Devices:** iPhone 17 and iPad Pro 13-inch (M5), created for this run.
- **Seed:** onboarding done, Pro forced, trial started, four made-up history records.
- The red circle marks the single tap; it was drawn on the capture afterwards. Before and after use the same point.

| | Tap | Before | After |
| --- | --- | --- | --- |
| iPhone, Pro card | (300, 588) | stays on Home | hub opens |
| iPhone, History row 1 | (330, 185) | stays on the list | transcription opens |
| iPad, Pro card | (600, 862) | stays on Home | hub opens |
| iPad, History row 1 | (650, 530) | stays on the list | transcription opens |

`before-after.png` in each folder: top row before, bottom row after. In each row: Home with the tap point, result, History with the tap point, result.

`iphone/after-5` and `after-6`: the free user's « Débloquez Dictus Pro » card, tapped at (320, 571). It already opened the paywall before the fix, thanks to its gradient background.
