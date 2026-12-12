# #1235 part 3: two accent picker mock-ups

Settings › Appearance, two candidate pickers next to today's (#1186 / #1214). Same six presets (Blue, Violet, Orchid, Teal, Gold, Graphite), no new colour. Mock-ups only: no PR. The code lives on the local branch `mockup/1235-picker` (never pushed); the chosen version will be rewritten from it.

Simulator: iPhone 17, iOS 26.5, French, Debug build of `a1c8eb6f` (develop) plus the mock-up, Pro forced (`dictus.debugProEntitlementForced`), « Couleurs d'accent Pro » on. Each screen at rest (Blue) and after tapping Violet, in light and dark. Captured 2026-12-12.

## Today (reference)

| | Blue | Violet |
| --- | --- | --- |
| Light | ![](today-light-blue.png) | ![](today-light-violet.png) |
| Dark | ![](today-dark-blue.png) | ![](today-dark-violet.png) |

## Version A: large tiles and a live preview

- The preview shows the three places the colour lands outside Settings: the Dictus logo (centre bar), the keyboard's mic pill, and the Dynamic Island while recording. Today it shows an abstract mic, switch and waveform.
- The six colours become large gradient tiles in a 3 × 2 grid, easier to hit and to compare; the chosen tile is outlined and ticked.

| | Blue | Violet |
| --- | --- | --- |
| Light | ![](A-light-blue.png) | ![](A-light-violet.png) |
| Dark | ![](A-dark-blue.png) | ![](A-dark-violet.png) |

## Version B: light and dark side by side, one compact row

- One large card shows the chosen colour in light AND dark at once (each preset has its own value per mode, e.g. Gold is much darker in light mode), so the user sees both without switching the phone's appearance.
- The six colours fit in a single row inside a glass capsule, with the colour's name and a one-line description under the card; the screen holds no list.

| | Blue | Violet |
| --- | --- | --- |
| Light | ![](B-light-blue.png) | ![](B-light-violet.png) |
| Dark | ![](B-dark-blue.png) | ![](B-dark-violet.png) |

## Not in these mock-ups

- The logo and the Dynamic Island in the previews follow the accent as part 1 of #1235 will make them; today the real ones stay blue.
- The « Icône assortie » toggle (part 2) is not drawn: it waits for Pierre's decision on the icon.
- The copy is written in French directly, not localized.
