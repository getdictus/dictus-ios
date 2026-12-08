# #1174 iPad sidebar behind the « Disposition iPad » experiment: captures

Proof-only branch, never merged. PR: #1175 (refs #783, plan row 3).

- Builds: Debug, Xcode 27.2, iOS 27.2 runtime. `before` = `develop` `f2716582`; `after` = `feature/783-ipad-sidebar` `5bcfc7d3`. Each bundle's `DictusBuildInfo.plist` printed its sha.
- Devices: simulators created for the run, slimmed with simslim, deleted after: iPhone 17, iPad Pro 13-inch (M5), iPad mini (A20 Pro). French device language.
- Seed (App Group plist, app stopped): `dictus.hasCompletedOnboarding`, `dictus.debugProEntitlementForced = YES`, `dictus.experiments.iPadLayout` = the switch (`off`/`on` in file names). Onboarding captures seed `dictus.onboardingStep = keyboardSetup` (a static page reached without a tap). The 14-day trial was started from its announcement.
- Driving: the Mac was locked, so `axe` taps did not land; taps and rotations went through a local XCUITest runner (built in `/tmp`, removed after). Screenshots are `XCUIScreen` captures.

## iPhone 17 (`iphone/`): the five root screens, before and after, switch off and on

`before-*`, `after-off-*`, `after-on-*` for `onboarding`, `home`, `settings`, `pro-hub`, `models`; `after-off-experiments` / `after-on-experiments` show the new switch.

Pixel diff, full resolution (1206 × 2622), `magick compare -metric AE`, in `iphone/pixdiff.txt`:

- Réglages, Pro hub, Modèles: **0 px**, before vs after-off and before vs after-on.
- Accueil and onboarding: **0 px outside two animated boxes** (the mic's arrows, 416 × 377 px at 395,1893; the keyboard-setup demo switch, 153 × 93 px at 855,1491). Inside them, two captures of the same `develop` build differ too (3131 px and 22 px), so the boxes are animation, not layout.

## iPad, with the iPad flip applied locally (`ipad-flip/`)

DictusApp only, `TARGETED_DEVICE_FAMILY = "1,2"` (Debug and Release lines of `Dictus.xcodeproj/project.pbxproj`), built into a separate derived-data folder and reverted right after the build: never committed, never pushed. Extensions stayed iPhone-only.

- `pro13-*`, `mini-*`: `off` = switch off, today's `TabView` (iPadOS draws it as its top tab bar); `on` = the sidebar. `portrait`/`landscape`, `home`/`settings`. Window zoomed to full screen from the window controls.
- `pro13-on-landscape-half-home`: window controls › « Gauche », a 683 pt half tile. iPadOS reports a **regular** width there, so the sidebar layout stays, its sidebar collapsed behind the toggle button. It does **not** fall back to the tab bar.
- `pro13-on-landscape-third-home`: « Organiser en tiers », 452 pt, compact width: the tab bar is back.
- Landscape captures are rotated upright from the framebuffer. All images are downscaled to half resolution.

## Today's iPad build, no flip (`ipad-today/`)

iPad Pro 13, switch **on**: `before-switch-on-home` (develop) and `after-switch-on-home` (this branch). The app still runs as an iPhone app in a compatibility window with its tab bar: 264 px differ, all in the 43 × 15 px box of the animated « Balayez pour l'historique » chevron.
