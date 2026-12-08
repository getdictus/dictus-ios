# #1176 Settings in two columns behind the « Disposition iPad » experiment: captures

Proof-only branch, never merged. PR: #1177 (refs #783, plan row 4).

- Builds: Debug, Xcode 27.2, iOS 27.2 runtime. `before` = `feature/783-ipad-sidebar` `5bcfc7d3` (PR #1175, this PR's base); `after` = `feature/783-ipad-settings-columns` `5c07a2e3`. Both bundles' `DictusBuildInfo.plist` (app and keyboard) printed the sha.
- Devices: simulators created for the run, slimmed with simslim, deleted after: iPhone 17, iPad Pro 13-inch (M5), iPad mini (A20 Pro). French device language.
- Seed (App Group plist, app stopped): `dictus.hasCompletedOnboarding`, `dictus.debugProEntitlementForced = YES`, `dictus.experiments.iPadLayout` = the switch (`off`/`on` in file names). The 14-day trial was started from its announcement.
- Driving: `axe` taps did not land, so taps, rotations and window resizing went through a local XCUITest runner (built under `/tmp`, removed after). Screenshots are `XCUIScreen` captures.

## iPhone 17 (`iphone/`): before and after, switch off and on

Réglages, Clavier, Sons (pushed from Clavier) and Expériences. Full resolution (1206 × 2622), status bar overridden to 09:41. Pixel diff in [`iphone/pixdiff.txt`](iphone/pixdiff.txt), `magick compare -metric AE`:

- Réglages, Clavier, Sons: **0 px**, before vs after-off and before vs after-on.
- Expériences: **0 px** before vs after-off; after-on differs only in one 189 × 84 px box, the « Disposition iPad » switch itself, shown on.

## iPad, with the iPad flip applied locally (`ipad-flip/`)

DictusApp only, `TARGETED_DEVICE_FAMILY = "1,2"` on its Debug and Release lines of `Dictus.xcodeproj/project.pbxproj`, built into a separate derived-data folder under `/tmp` and reverted with `sed` right after each build: never committed, never pushed. Extensions stayed iPhone-only. The built `Info.plist` printed `UIDeviceFamily = [1, 2]`.

- `*-on-portrait-settings`: Settings' list beside its page (Keyboard first), the app's sidebar behind its button. On the iPad Pro 13 in portrait, the balanced style also brings the sidebar out once there is room for three columns (`pro13-on-portrait-sounds`).
- `*-on-portrait-sounds`: Sons pushed from Clavier stays in the page column; the list does not move.
- `*-on-landscape-settings`: sidebar, list and page.
- `*-off-*`: switch off, today's tab bar and single-column Settings.
- `pro13-on-landscape-third-settings`: window resized from its grabber to 521 pt (about a third of 1376 pt): compact width, so the tab bar and today's Settings are back.
- Half resolution.

## Today's iPad build, no flip (`ipad-today/`)

iPad Pro 13, switch **on**, `after` build: still an iPhone app in its 516 pt compatibility window, tab bar, single-column Settings.

## Links walked (`links-*.txt`)

Every Settings link, by its navigation bar titles after the tap, in the two columns (iPad Pro 13, iPad mini) and on the iPhone: Clavier, Clavier › Sons, Sons › Début, Clavier › Expériences, Licences (chosen with Expériences pushed: the page column starts again at Licences, no back button), Diagnostic, Debug Logs, the hidden polish debug page (five taps on Version), the Dictus Pro row (hub cover, closed again).
