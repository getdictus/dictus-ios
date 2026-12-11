# #1219 after #1214 — the trail stays grey under a Pro accent

Re-checked on 2026-12-11 after merging `origin/develop` (`9bbfd304`, #1214: the keyboard follows the accent colour live) into the PR, head `79431444` (the sha the keyboard's `DictusBuildInfo.plist` printed). Same device and method as the parent folder: a new iPhone 17 simulator, iOS 27.2, slimmed, Debug build.

The accent was chosen in the app: Pro forced (`dictus.debugProEntitlementForced`, Debug only) and « Couleurs d'accent Pro » on (`dictus.accent.proPaletteEnabled`) written into the App Group, then Settings → Appearance → **Orchid** tapped (`app-appearance-orchid.png`; the group then holds `dictus.accent.palette = orchid`). The keyboard follows it: its mic pill is orchid in both modes (`sheet-orchid.png`).

The trail does not. Same strokes, same fit as `../tools/classes.py`:

| Mode | Background → trail | Solved | Same pixels as `../dictus-after-*`? |
|---|---|---|---|
| Light | (255,255,255) → (216,218,221); (226,227,232) → (199,201,208); (0,0,0) → (63,65,68) | (157.8, 162.3, 170.7) at 0.40 | yes |
| Dark | (61,61,61) → (110,111,116); (55,55,55) → (107,108,113); (255,255,255) → (207,208,213) | (159, 161, 171) at 0.50 | yes |

So the captures and tables of the parent folder still hold after #1214.
