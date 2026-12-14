# #1248 item d: a dark theme in the chosen colour (mock-ups, not implemented)

**Status: waiting for Pierre's OK. No code for d is in PR #1249.** These captures come from a throwaway local build on top of PR #1249's head (`f583b1ed4`), never pushed. Simulator: iPhone 17 / iOS 26.5, Debug, French, Pro forced, « Couleurs d'accent Pro » on.

## The proposed rule

Each colour gets one **deep tone family**, a very dark version of its own hue, that replaces every navy/blue neutral of the app. With blue chosen, the family *is* today's navy, so nothing changes; with any other colour, no blue is left.

| Role | Today (blue, everywhere) | Pastel (OKLCH, same hue as the pastel) | Lavender | Charcoal (neutral, chroma 0) |
| --- | --- | --- | --- | --- |
| Dark background (`dictusBackground`) | #0A1628 | L 0.17, C 0.035 | #120C1C | #111214 |
| Dark cards (`dictusSurface`) | #161C2C | L 0.225, C 0.04 | #1F172C | #1D1E21 |
| "Deep blue" gradient (icon tile, hub hero tile, swipe-back screen) | #0D2040 → #071020 | L 0.27 → 0.19 | #2A2139 → #161021 | #2A2D33 → #16181C |
| Live Activity banner background | #0A1628 | = dark background | #120C1C | #111214 |
| Ink on the pastel fill, and light-mode text tone (today navy) | #0A1628 | L 0.21, C 0.05 | #1C122C | #16171A (dark mode ink on the light gray) |

- The **pastel itself does not change** (PR #1249): same fill in light and dark. Only the neutrals around it take its hue.
- Light mode keeps its white / #F2F2F7 backgrounds; only the ink and text tone turn from navy to the colour's deep tone.
- The ink keeps ≥ 4.5:1 on every pastel: the deep ink is at about the same lightness as navy (L 0.21 vs 0.19).
- The **keyboard** keeps iOS's own key and backdrop greys (not navy today, so nothing blue to remove); its mic pill and glyph follow the rule.
- The app icon is the one of PR #1249 (dark tile of the hue, pastel bar). A **charcoal icon** is added in this mock-up (dark gray tile, light gray bar) so "no colour" has an icon too.

## The captures

Three colours × two appearances × four places. File name: `<colour>-<light|dark>-<n>-<place>.png`.

| # | Place | What to look at |
| --- | --- | --- |
| 1 | `home` | Dictus Home. Dark: background and cards in the deep tone (dark lavender, near-black gray for charcoal, navy for blue). Light: the logo bar, « Dictus Pro » title and icons in the deep tone instead of navy |
| 2 | `keyboard` | The Dictus keyboard in Safari: mic pill in the pastel (charcoal: dark gray in light, light gray in dark), glyph in the deep ink |
| 3 | `lockscreen-live-activity` | A Live Activity (« Traitement… », started by a mock-up-only launch argument): banner background in the deep tone, mini logo in the colour |
| 4 | `home-screen-icon` | The Home Screen icon for that colour (blue: the primary icon; lavender; charcoal, new) |

| Colour | Light | Dark |
| --- | --- | --- |
| Blue (reference, unchanged) | `blue-light-1..4` | `blue-dark-1..4` |
| Lavender | `lavender-light-1..4` | `lavender-dark-1..4` |
| Charcoal | `charcoal-light-1..4` | `charcoal-dark-1..4` |

## Not shown

- **Dynamic Island**: the simulator's screenshots draw the island as an empty black pill; the compact and expanded Live Activity views never appeared in a capture. The island is black on every iPhone, so only the mini logo's colour changes there (already the accent since #1236). Device check.
- Lock screen « Toujours autoriser » prompt: the first lavender captures show iOS asking for Live Activity consent over the banner; later ones are after consent.
- Every other dark screen (onboarding, paywall, model preparation, voice notes) would follow from the same tokens; a few hard-coded `#0A1628` remain (onboarding stand-by scene, `BrandWaveform` previews, language setup keys) and would move to the token in the real PR.

## If approved

One PR: the deep family as `AccentSwatch` fields derived from the hue (like the pastel), the tokens above reading it, the hard-coded navy call sites moved to the tokens, the charcoal icon set (needs `project.pbxproj`, after #1124 / #1225 land), contrast tests for the deep ink on every pastel and for the text on every deep background.
