# #1248 (PR #1249): rule v2, implemented

Debug build of `edbf96a7` on a slimmed iPhone 17 / iOS 26.5 simulator (verify-dictus-ios run `20261214-115139`), French device, `dictus.debugProEntitlementForced` and « Couleurs d'accent Pro » on, Full Access on, Dictus keyboard selected in Safari's address bar. Captures resized to 874 px high. These are real captures of the PR's code, not mock-ups (the mock-ups are on `proofs/palette-dark-mockups`, `v2/`).

![board](board.png)

`board.png`: rows Home, Appearance, keyboard; columns blue, lavender, slate, each light then dark.

| File | What it shows |
| --- | --- |
| `<colour>-<light\|dark>-1-home.png` | Home with Pro: logo bar in the colour, « Dictus Pro » in the label colour with an underline in the colour (blue keeps its gradient title), trial capsule and download disc filled with the colour and its ink, crown in ink on a tile of the colour, selected tab « Accueil » in the colour. Dark mode: the colour's dark background |
| `<colour>-<light\|dark>-2-appearance.png` | Settings › Appearance in French: eight tiles, the last one « Ardoise »; preview, mic pill and « Continuer » in the colour with its ink; selected tab « Réglages » in the colour |
| `<colour>-<light\|dark>-3-keyboard.png` | The Dictus keyboard in Safari: mic pill, « Coller » chip and the acting return key in the colour, glyphs in its ink |
| `switch-off-light-3-keyboard.png` | « Couleurs d'accent Pro » off: the return key is Apple's system blue, as before #1248 |

## Measured on the captures (pixel picked at the same spot in light and dark)

| Pixel | Blue light / dark | Lavender light / dark | Slate light / dark | Switch off |
| --- | --- | --- | --- | --- |
| Return key | #3D7EFF / #3D7EFF | #C7AFF5 / #C7AFF5 | #70757C / #70757C | #0088FF (system blue) |
| Keyboard mic pill | #3D7EFF / #3D7EFF | #C7AFF5 / #C7AFF5 | #70757C / #70757C | #3D7EFF |
| Home background | #F2F2F7 / #0A1628 | #F2F2F7 / #120C1C | #F2F2F7 / #111214 | |

## Not shown

- **Live Activity and Dynamic Island**: no debug hook starts one on a simulator without a model and a recording (the round 2 mock-up used a throwaway launch argument). The banner's fill is `AccentSwatch.darkBackground` (`testTheLiveActivityDrawsAProColourInItsDarkValues`: lavender #120C1C, slate #111214).
- **The return key does not follow a colour change while the keyboard stays open**: the keys are drawn when the keyboard appears, so it takes the new colour at the next keyboard opening. The mic pill follows at once (Darwin ping).
