# #1237 — matching app icon (#1235, part 2)

Captured 2026-12-12 on a simulator created for this run: iPhone 17, iOS 26.5, French, slimmed with `simslim --except widgets` (the Home Screen « Personnaliser » panel needs the widgets daemons). Build: `12387a3e` (PR head), Debug, « Force Pro entitlement » and « Couleurs d'accent Pro » on. Status bar overridden to 09:41.

Light = Home Screen style « Par défaut » with the system in light mode; dark = style « Sombre », system in dark mode; tinted = style « Teinté » (default blue tint), system in dark mode.

## Overview (Dictus icon cropped from each capture, left to right: Violet, Orchidée, Sarcelle, Or, Graphite, Bleu)

| Mode | |
| --- | --- |
| Light | ![](overview-light.png) |
| Dark | ![](overview-dark.png) |
| Tinted | ![](overview-tinted.png) |

Tinted is the same for every colour: iOS draws the tinted icon from the silhouette's luminance in its own tint, so the colour cannot show there.

## Home Screen, each preset and the return to blue

| Preset | Light | Dark | Tinted |
| --- | --- | --- | --- |
| Violet | [light](home/home-light-violet.png) | [dark](home/home-dark-violet.png) | [tinted](home/home-tinted-violet.png) |
| Orchidée | [light](home/home-light-orchid.png) | [dark](home/home-dark-orchid.png) | [tinted](home/home-tinted-orchid.png) |
| Sarcelle | [light](home/home-light-teal.png) | [dark](home/home-dark-teal.png) | [tinted](home/home-tinted-teal.png) |
| Or | [light](home/home-light-gold.png) | [dark](home/home-dark-gold.png) | [tinted](home/home-tinted-gold.png) |
| Graphite | [light](home/home-light-graphite.png) | [dark](home/home-dark-graphite.png) | [tinted](home/home-tinted-graphite.png) |
| Bleu (back to the brand icon) | [light](home/home-light-blue.png) | [dark](home/home-dark-blue.png) | [tinted](home/home-tinted-blue.png) |

Each change was reached by picking the swatch in Réglages › Apparence with « Icône assortie » on, then OK on the iOS alert. The app's log has one `setAlternateIconName … ok` line per change.

## The two other ways back to blue

| Step | Capture |
| --- | --- |
| « Icône assortie » turned off (Violet chosen): iOS alert, brand icon in it | [alert-toggle-off](screens/alert-toggle-off.png) |
| Home Screen after it | [home-light-toggle-off-blue](home/home-light-toggle-off-blue.png) |
| Toggle off, Graphite picked (then Or before it): no alert, no `setAlternateIconName` call (log count unchanged, 34 → 34) | [accent-screen-toggle-off-graphite](screens/accent-screen-toggle-off-graphite.png) |
| Toggle back on, Graphite icon on the Home Screen | [home-light-graphite-before-pro-off](home/home-light-graphite-before-pro-off.png) |
| Expériences, « Couleurs d'accent Pro » on | [experiments-pro-switch-on](screens/experiments-pro-switch-on.png) |
| Switched off: iOS alert, brand icon in it | [alert-pro-switch-off](screens/alert-pro-switch-off.png) |
| Home Screen after it | [home-light-pro-switch-off-blue](home/home-light-pro-switch-off-blue.png) |

## Accent screen

| State | Capture |
| --- | --- |
| « Icône assortie » off (default), Bleu | [accent-screen-toggle-off-light](screens/accent-screen-toggle-off-light.png) |
| On, Violet | [accent-screen-toggle-on-light](screens/accent-screen-toggle-on-light.png) |
| The alert on turning it on with Violet | [alert-violet](screens/alert-violet.png) |

## Not shown here

- A physical iPhone: the icon at real size, Spotlight, Settings and the App Library rendering.
- iOS 27 (taps from `axe` do not land on the iOS 27.2 runtime here) and iOS 17.
- Pro lapsing while a matching icon is shown (see the PR, « Known limits »).

## Smoke test

`scripts/simulator-smoke-test.sh` on `12387a3e` (own device « Dictus Smoke 1235-icon »): `SMOKE PASS commit=12387a3e`.
