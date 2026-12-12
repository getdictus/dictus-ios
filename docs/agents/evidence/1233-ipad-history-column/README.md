# #1179 History as a column behind « iPad layout »: evidence for #1233

Proof-only branch, never merged. PR head `8d6a7224`; iPhone « develop » = `f656cb8c`. The app and keyboard bundles' `DictusBuildInfo.plist` printed the sha of each build.

- Build: Debug, Xcode 27.2. Simulators created for the run, slimmed with simslim, deleted after: iPhone 17 (iOS 26.5), iPad mini (A20 Pro, iOS 27.2). French, status bar at 09:41.
- iPad flip: DictusApp only, `TARGETED_DEVICE_FAMILY = "1,2"` on its two lines of `project.pbxproj`, built into a separate derived-data folder and reverted right after (`git status` clean): never committed. Built `Info.plist`: `UIDeviceFamily = [1, 2]`.
- Seed (App Group, app stopped): onboarding done, `dictus.debugProEntitlementForced`, `dictus.experiments.iPadLayout` = the switch, six hand-written records in `transcription_history.json` (one a shared voice note with a summary). The 14-day trial was started from its announcement.
- Driving: `axe --tap-style physical`, rotation with `argent run rotate`, window resizing with the window's grabber. iPad captures at half resolution (points), iPhone at full.

## iPad mini, flip applied (`ipad/`)

| # | What |
|---|---|
| 00 | Switch on, portrait: sidebar with its new « Historique » row, Home |
| 01 | Home hint → History column: list, newest record shown and outlined |
| 02 | Shared voice note chosen → `VoiceNoteResultView` (Résumé + Transcription) in the detail column |
| 03 | Another record chosen → `TranscriptionDetailView` |
| 04 | Search « courses »: list filtered, detail unchanged |
| 05–06 | Swipe → Supprimer on the shown record → « Aucun résultat » in the list, the detail falls back to the newest record (`HistoryColumnSelection`) |
| 07 | Search cleared, five records left |
| 08 | Sidebar button: Historique selected, the chosen voice note still beside it |
| 11–13 | Accueil → swipe up opens the column on the voice note still chosen (12); Accueil → « Historique » row, same (13) |
| 14 | Landscape: sidebar, list and record |
| 15–16 | Window resized to 528 pt (compact): tab bar, Home (the window narrowed while History was shown); the hint opens today's sheet |
| 17 | Window widened to about 857 pt (regular): sidebar layout, History column |
| 18–19 | Switch **off**, same window: today's tab bar; the hint opens today's sheet |
| 20–21 | `dictus://voice-note?id=…` (the share extension's link) while History is shown: voice note sheet over the sidebar, sidebar back on Accueil |
| 22–23 | `dictus://open?source=keyboard&intent=transcription` while History is shown: Accueil |
| 24–25 | Dictus Pro row → hub → « Recherche dans l'historique » (pushed, `isPushed`) → a record pushed in the hub |
| 26 | History switched off in the hub: the sidebar row is gone, Home's hint is locked |
| 27 | Locked hint → the Pro hub |

Split View: iPadOS 26 tiles windows. The two widths a tile takes were driven with the window's grabber (15–19). Placing Dictus in a half through the window-controls menu was tried and not completed (the menu sent the window to Slide Over); on an iPad mini a landscape half is about 574 pt, compact, which 15–16 show.

## iPhone 17: develop vs branch (`iphone/`)

Home, History sheet (hint), a record pushed in the sheet: develop, branch with the switch off, branch with the switch on. Measured with Reduce Transparency and Reduce Motion on and the status bar cropped, because without them two captures of the **same** develop build differ (the glass's live shadows, the Dynamic Island coming and going). Full numbers in [`iphone/pixdiff.txt`](iphone/pixdiff.txt):

- Home and the pushed record: **0 px** for every pair.
- History sheet: develop differs from a second develop capture by 30 045 px; develop vs branch by 27 218 to 68 797 px, peak per-pixel difference 4.7 % (develop vs develop) and 2.7 to 6.7 % (develop vs branch), all on the cards' glass shadows. Not 0 px, and the same noise as develop against itself.
- History sheet, accessibility tree (`axe describe-ui`, every element's frame and label, 179 elements): develop and branch, switch off and on, **identical**.

Smoke test (`scripts/simulator-smoke-test.sh`, branch head): `SMOKE PASS commit=8d6a7224`.
