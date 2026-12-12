# #1241 — Pro ending brings the primary app icon back (#1239)

Head tested: `18750f99` (Debug, simulator iPhone 17, iOS 26.5, slimmed with simslim).

Setup, written to the App Group plist while the device was shut down: `dictus.accent.proPaletteEnabled = true` (the « Couleurs d'accent Pro » switch), `dictus.appIcon = lagoon`, onboarding done. Pro is simulated with the DEBUG override `dictus.debugProEntitlementForced`; with it off the device has no subscription and no trial, and StoreKit's scan answers `active=false`.

| Step | Pro | Launch result | Capture |
|---|---|---|---|
| 1 | on | iOS alert with the Lagoon icon | `captures/1-pro-active-alert-lagoon.png` |
| 2 | on | Home Screen: Lagoon | `captures/2-home-lagoon.png` |
| 3 | **off** (expiry) | iOS alert with the Dictus blue icon | `captures/3-expired-alert.png` |
| 4 | off | Home Screen: Dictus blue | `captures/4-home-blue.png` |
| 5 | off, relaunch | no icon call, no icon alert (the sheet is the trial offer, unrelated) | `captures/5-relaunch-no-alert.png` |
| 6 | **back on** | iOS alert with the Lagoon icon | `captures/6-pro-back-alert.png` |
| 7 | on | Home Screen: Lagoon restored | `captures/7-home-lagoon-restored.png` |

App log (`dictus_debug.log`, every `AppIconSwitcher` line of the run, `applog.txt`): three calls, steps 1, 3 and 6. Step 5 made none.

Not shown by the simulator: a real subscription expiring in StoreKit (the debug override stands in for it; both go through `ProStatusManager.refreshFromAppGroup`, which publishes `isProActive`).
