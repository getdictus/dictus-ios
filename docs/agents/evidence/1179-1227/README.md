# #1179 Models grid behind « iPad layout »: evidence for #1227

Proof-only branch, never merged. PR head `841b8ecb`; iPhone « before » = develop `17294009`. Both bundles' `DictusBuildInfo.plist` (app and keyboard) printed the sha.

- Build: Debug, Xcode 27, iOS 27.2 runtime. Simulators created for the run, slimmed with simslim, deleted after: iPad Pro 13-inch (M5), iPhone 17. French, dark, status bar at 09:41.
- iPad flip (01–13): DictusApp only, `TARGETED_DEVICE_FAMILY = "1,2"` on its two lines of `project.pbxproj`, built into a separate derived-data folder and reverted right after: never committed. Built `Info.plist`: `UIDeviceFamily = [1, 2]`.
- Seed (App Group plist, app stopped): onboarding done, `dictus.downloadedModels` (cards only), `dictus.activeModel`, `dictus.experiments.iPadLayout` = the switch. Trial started from its announcement.
- Driving: `axe` with `--tap-style physical` (taps and the window grabber); rotation and window tiling through a local XCUITest runner, removed after. iPad captures at half resolution, iPhone at full.

| # | What |
|---|---|
| 01 | iPad, switch on, portrait: sidebar + grid, 2 columns |
| 02 | iPad, switch on, landscape: 3 columns |
| 03 | iPad, switch on, Split View half beside Réglages (« Commandes de fenêtre » › Gauche / Droite): still regular, sidebar layout, grid at one column |
| 04 | iPad, switch on, window resized compact: tab bar and today's list |
| 05 | iPad, switch off, landscape: tab bar and today's list at the readable width |
| 06–08 | Grid: « … » › Supprimer le modèle → confirmation → Turbo moved to Disponibles |
| 09 | Grid: ⓘ → languages sheet (Medium) |
| 10 | Grid: tap on Parakeet v3 → active (`dictus.activeModel = parakeet-tdt-0.6b-v3`) |
| 11–12 | Grid: tap on Turbo → preparation screen, download running → « Annuler le téléchargement » → back in Disponibles |
| 13 | Switch off, list: swipe left on Turbo → Supprimer (confirmed, removed from `downloadedModels`) |
| 14–16 | iPhone 17 Models: before (develop), after with switch off, after with switch on |

## iPhone pixel diff (`magick compare -metric AE`)

- after-off vs after-on: 0 px.
- before vs after-on: 6 px; a second capture of the **same** before build differs from the first by the same 6 px, at the same spot (1045, 2282), the glass tab bar's edge. before (2nd capture) vs after-on: **0 px**. Capture noise, not a change.

Not reproduced: delete partial download (a killed download resumes on relaunch instead of failing).
