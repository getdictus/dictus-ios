# #1248 item d, round 2: one colour in light and dark (mock-ups, not implemented)

**Status: waiting for Pierre's OK. Nothing here is in PR #1249.** The round 1 boards (`../README.md`, `../captures/`) were refused: lavender was dark in light mode and light in dark mode. This round keeps the chosen colour identical in both modes, as the Dictus blue is today.

Throwaway local build on top of `04588914` (the PR #1249 branch at the time, with « Anthracite » translated), never pushed. Simulator: iPhone 17 / iOS 26.5, Debug, French, Pro forced, « Couleurs d'accent Pro » on, Full Access on.

![board](board.png)

`board.png`: rows blue, lavender, charcoal; columns as in round 1 (Home, keyboard, Live Activity, Home Screen icon, each light and dark), plus a close-up column, logo + mic + return key, light next to dark.

## The rule, round 2

1. **The colour is one value in both modes.** Logo bar, mic pill, return key, chips and tiles draw the same hex in light and dark. Measured on the captures (pixel picked at the same spot in the light and dark capture):

   | Pixel | Blue light / dark | Lavender light / dark | Charcoal (slate) light / dark |
   | --- | --- | --- | --- |
   | Logo bar, top | #619AFC / #619AFC | #D2BCFB / #D2BCFB | #6F737A / #6F737A |
   | Logo bar, bottom | #2968EC / #2968EC | #B29BDE / #B29BDE | #61656C / #61656C |
   | Mic pill | #3D7EFF / #3D7EFF | #C7AFF5 / #C7AFF5 | #70757C / #70757C |
   | Return key | #3D7EFF / #3D7EFF | #C7AFF5 / #C7AFF5 | #70757C / #70757C |

2. **A pastel is a fill, never text.** Lavender #C7AFF5 as text on white is 1.9:1 (1.7:1 on #F2F2F7), so it is used only as a surface, with the colour's deep ink on it:
   - « Dictus Pro » title: label-coloured text (black in light, white in dark) with a pastel underline under the baseline. A marker behind the letters was tried first and dropped: white letters over the pastel in dark mode fall to about 2:1.
   - « Pro · 14 jours restants »: pastel capsule, ink text.
   - Download card: pastel disc, ink arrow. Pro card: crown in ink on a pastel tile.
   - Mic pill and return key (→): pastel fill, ink glyph. The return key drew `UIColor.systemBlue` until now; it now takes the chosen colour, blue included (#3D7EFF instead of the system blue).
   - Ink on the pastel: lavender #1C122C, 9.3:1 on #C7AFF5 (7.0:1 on the gradient's dark end #AE96DA).
3. **Blue stays as it ships** (gradient title, blue glyphs, navy dark mode). Only its return key changes.
4. **Dark mode: the colour's very dark family replaces navy**, Live Activity banner included (unchanged from round 1).

## Hex codes, light and dark

| Role | Blue (light = dark) | Lavender (light = dark) | Charcoal → slate (light = dark) |
| --- | --- | --- | --- |
| Fill (mic, return key, chips, underline) | #3D7EFF | #C7AFF5 | #70757C |
| Logo bar gradient | #6BA3FF → #2563EB | #D6C1FF → #AE96DA | #70757C → #5F636A |
| Ink on the fill | #FFFFFF | #1C122C | #FFFFFF |
| Dark background / cards (dark mode only) | #0A1628 / #161C2C | #120C1C / #1F172C | #111214 / #1D1E21 |
| Deep gradient (hub tile, swipe-back screen) | #0D2040 → #071020 | #292237 → #161021 | #2A2D33 → #16181C |
| Live Activity banner | #0A1628 | #120C1C | #111214 |

Lavender's values come from PR #1249's derivation (hue 300°, OKLCH L 0.80, C 0.10); the deep family is OKLCH L 0.17 / 0.225 / 0.27→0.19 at the same hue, the ink L 0.21 C 0.05.

## Charcoal: why it cannot stay anthracite, and the proposal

Anthracite #2E3238 cannot be one value in both modes. Any gray dark enough to read as anthracite on white is 1.4 to 1.6:1 on the dark backgrounds (#111214, the keyboard's #171717, black), so the mic pill and the return key disappear in dark mode. That is what round 1 showed.

**Proposal: one slate gray, #70757C, in both modes**, with white ink on it (4.6:1). As a fill it reads on every background: 4.2:1 on #F2F2F7, 3.5:1 on the light keyboard (#DDDFE3), 4.0:1 on the dark background #111214. Both sides clear the 3:1 asked of a filled control. The cost: it reads as a mid gray, not as anthracite, and the name « Anthracite » would have to change (« Ardoise »?).

Two weak spots, visible on the board:
- **Dark keyboard:** the slate return key is close to the dark keys' own gray, so it stands out less than the pastels do.
- **Logo and icon:** the slate centre bar is darker than the white side bars (45 % and 65 %) on a dark tile or background, so the logo reads inverted. The icon here (`charcoal-*-4-home-screen-icon`) is the PR #1249 icon recipe with the slate bar. If that is not acceptable, the icon would need a white centre bar, which means the icon would not be the colour.

The alternative was anthracite with a light outline in dark mode. It keeps the hex, but the outline has to be added at every call site, and the colour no longer looks the same.

## Places that cannot keep the pastel

- **Tab bar, selected item.** iOS draws it as a glyph and a label in the tint colour, on glass. A pastel tint would be 1.6 to 1.9:1 in light mode, and Dictus cannot put a fill under it. Proposal: the label colour (black / white), the same in both modes, with no pastel there.
- **Thin text and links elsewhere** (Settings links, small glyphs on white): same reason as the title. They would use the colour's ink (lavender #1C122C) or the label colour, with the pastel as a fill or underline next to them. That is a different shape at each call site, so it belongs in the implementation PR, not in these screens.
- **Live Activity, « Traitement… »** stays pastel text: the banner is always dark (#120C1C), where lavender reads at 9.9:1, so the phone's mode does not matter there.

## The captures

`captures/<colour>-<light|dark>-<n>-<place>.png`, n = 1 `home`, 2 `keyboard` (Safari, Dictus keyboard), 3 `lockscreen-live-activity` (started by a mock-up-only launch argument, « Traitement… » phase), 4 `home-screen-icon` (page 2 of the Home Screen). `captures/<colour>-5-closeup-light-vs-dark.png` is the close-up column on its own.

## Not shown

- Dynamic Island: still not visible in simulator captures, as in round 1.
- The charcoal icon set does not exist; the capture reuses the Lilac slot of the throwaway build, rendered with the slate colours by `AppIconRenderTests`.
- The other screens (onboarding, paywall, settings, voice notes) would follow the same tokens; their thin accent text is the call-site work listed above.
