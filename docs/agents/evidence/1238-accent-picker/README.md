# #1238: two-tone accent palette and picker (#1235, part 3)

PR: https://github.com/getdictus/dictus-ios/pull/1238, head `49a80d38` (merge of develop `33434a01`). Captured on 2026-12-12, iPhone 17 simulator, iOS 26.5, Xcode 27, Debug build, French device, status bar pinned to 09:41. Pro forced with the Debug key `dictus.debugProEntitlementForced`; colours picked in Réglages → Apparence or written to the App Group (`dictus.accent.palette`, `dictus.accent.customColor`, `dictus.accent.proPaletteEnabled`). Captures are downscaled to 603 × 1311 and quantized; pixel diffs were computed on the 1206 × 2622 originals.

## The contrast rule

Every colour comes from one hue and chroma, derived in OKLCH (`DictusCore/Design/AccentDerivation.swift`):

- **Surface** (what the accent fills: mic pill, tiles, buttons, selected states): start at lightness 0.80 (or the pick's own lightness if higher), chroma capped at 0.11, and lighten in steps of 0.005 until navy #0A1628 is at **4.5:1 or more** on the surface and on both ends of its gradient (surface + 0.05, surface − 0.08). In dark mode the surface must also stand at 4.5:1 on the dark backgrounds #0A1628, #161C2C, #1C1C1E, #171717.
- **Text** (light mode only: text, links, thin lines): start at lightness 0.62 (or the pick's own if lower), chroma capped at 0.13, and darken until the text and its highlight (text + 0.07) are at **4.5:1 or more** on #F2F2F7, #FFFFFF and #DDDFE3.
- **Dark mode**: the accent, text included, is the surface; ink on it is navy.
- Colours outside sRGB are brought in by lowering chroma, the hue kept.
- **Bleu** is not derived: it keeps the shipped values in both modes (#3D7EFF, highlight #6BA3FF, gradient #6BA3FF → #2563EB, white ink), and the adjusted blue when its switch is on.

| Preset | Light surface | Navy on it | Light text | Lowest text contrast | Dark | Navy on it |
|---|---|---|---|---|---|---|
| Bleu | #3D7EFF | white 3.7 | #3D7EFF | 2.8 (shipped, unchanged) | #3D7EFF | white 3.7 |
| Lavande | #C7AFF5 | 9.4 | #5A4380 | 6.2 | #C7AFF5 | 9.4 |
| Rose | #F2A3C1 | 9.3 | #7C3855 | 6.2 | #F2A3C1 | 9.3 |
| Pêche | #F0AD7F | 9.5 | #7A400D | 6.1 | #F0AD7F | 9.5 |
| Miel | #D9BA70 | 9.7 | #644C00 | 6.1 | #D9BA70 | 9.7 |
| Menthe | #76D3B4 | 10.1 | #005A45 | 6.2 | #76D3B4 | 10.1 |
| Lagon | #6ECCEC | 9.9 | #00566B | 6.2 | #6ECCEC | 9.9 |
| Personnalisée #FEFCDD (very pale) | #F9F7D8 | 16.7 | #525036 | 6.1 | #F9F7D8 | 16.7 |
| Personnalisée #11053B (very dark) | #B4B6FA | 9.5 | #11053B | 14.2 | #B4B6FA | 9.5 |

The table is printed by `AccentPaletteTests.testPrintTheTable`; `testAnyPickReads` checks the rule on 232 picks across the hue circle.

## Presets

Sheets: [light](sheets/presets-light.png), [dark](sheets/presets-dark.png) (one row per preset: picker, Accueil, keyboard). The picker shows the preview card (logo, Dynamic Island sample, the keyboard's top bar, a filled button) above the grid.

The keyboard captures in this table were taken **before** the « Coller » fix (`8a054f02`), so « Coller » there is white on the pastel; see « Coller » below for the fixed button. The picker in this table is before the merge of develop; see « After the merge » for the screen with the app icon row.

| Preset | Light | Dark |
|---|---|---|
| Bleu | [picker](captures/blue-light-picker.png) · [home](captures/blue-light-home.png) · [keyboard](captures/blue-light-keyboard.png) | [picker](captures/blue-dark-picker.png) · [home](captures/blue-dark-home.png) · [keyboard](captures/blue-dark-keyboard.png) |
| Lavande | [picker](captures/lavender-light-picker.png) · [home](captures/lavender-light-home.png) · [keyboard](captures/lavender-light-keyboard.png) | [picker](captures/lavender-dark-picker.png) · [home](captures/lavender-dark-home.png) · [keyboard](captures/lavender-dark-keyboard.png) |
| Rose | [picker](captures/rose-light-picker.png) · [home](captures/rose-light-home.png) · [keyboard](captures/rose-light-keyboard.png) | [picker](captures/rose-dark-picker.png) · [home](captures/rose-dark-home.png) · [keyboard](captures/rose-dark-keyboard.png) |
| Pêche | [picker](captures/peach-light-picker.png) · [home](captures/peach-light-home.png) · [keyboard](captures/peach-light-keyboard.png) | [picker](captures/peach-dark-picker.png) · [home](captures/peach-dark-home.png) · [keyboard](captures/peach-dark-keyboard.png) |
| Miel | [picker](captures/honey-light-picker.png) · [home](captures/honey-light-home.png) · [keyboard](captures/honey-light-keyboard.png) | [picker](captures/honey-dark-picker.png) · [home](captures/honey-dark-home.png) · [keyboard](captures/honey-dark-keyboard.png) |
| Menthe | [picker](captures/mint-light-picker.png) · [home](captures/mint-light-home.png) · [keyboard](captures/mint-light-keyboard.png) | [picker](captures/mint-dark-picker.png) · [home](captures/mint-dark-home.png) · [keyboard](captures/mint-dark-keyboard.png) |
| Lagon | [picker](captures/lagoon-light-picker.png) · [home](captures/lagoon-light-home.png) · [keyboard](captures/lagoon-light-keyboard.png) | [picker](captures/lagoon-dark-picker.png) · [home](captures/lagoon-dark-home.png) · [keyboard](captures/lagoon-dark-keyboard.png) |

## Personnalisée

- Very pale pick #FEFCDD: picker [light](captures/custom-pale-FEFCDD-light-picker.png) · [dark](captures/custom-pale-FEFCDD-dark-picker.png), Accueil [light](captures/custom-pale-FEFCDD-light-home.png) · [dark](captures/custom-pale-FEFCDD-dark-home.png). The footnote shows the derived chips Choisie / Clair / Texte / Sombre.
- Very dark pick #11053B: picker [light](captures/custom-dark-11053B-light-picker.png) · [dark](captures/custom-dark-11053B-dark-picker.png), Accueil [light](captures/custom-dark-11053B-light-home.png) · [dark](captures/custom-dark-11053B-dark-home.png).
- A live pick through the system ColorPicker: [the picker open](captures/custom-system-picker-light.png), [a colour picked](captures/custom-system-picker-light-picked.png), [the result](captures/custom-system-picker-light-result.png). The App Group then read back `dictus.accent.customColor = 16251611` (#F7FADB) and `dictus.accent.palette = custom`; the keyboard drew it: [light](captures/custom-live-light-keyboard.png) · [dark](captures/custom-live-dark-keyboard.png).

## Migration of an old value

`dictus.accent.palette = violet` written to the App Group (develop's value), app launched: [Accueil](captures/migration-violet-home-light.png), picker [light](captures/migration-violet-picker-light.png) · [dark](captures/migration-violet-picker-dark.png). Lavande is drawn and selected, no crash; the stored string stays `violet` (the mapping is on read). Each old value's mapping has a unit test (`AccentPaletteTests`, `AccentSettingsTests`).

## « Coller » (ToolbarView paste button, approved by Swipe)

Sheet: [paste](sheets/paste.png). The keyboard stayed open through each sequence; the copy was made inside the simulator (Safari, Copier), because `simctl pbcopy` has no effect on this device.

| | Before (`ca8b1bc7`) | After (`49a80d38`) |
|---|---|---|
| Miel, dark | [white on pastel](captures/paste-before-honey-dark.png) | [navy](captures/paste-after-honey-dark.png) |
| Miel, light | [white on pastel](captures/paste-before-honey-light.png) | [navy](captures/paste-after-honey-light.png) |
| Bleu, dark | [before](captures/paste-before-blue-dark.png) | [after](captures/paste-after-blue-dark.png) |
| Bleu, light | [before](captures/paste-before-blue-light.png) | [after](captures/paste-after-blue-light.png) |

- Appearance flips with the keyboard open, Miel: dark → [light](captures/paste-after-honey-light.png) → [dark](captures/paste-after-honey-dark-2.png) → [light](captures/paste-after-honey-light-2.png): navy on the pastel each time.
- Colour change with the keyboard process alive: Lagon picked in the app, back to Safari. The keyboard logged `AccentRefresh … reason=darwin changed=true palette=lagoon` and drew « Coller » in Lagon with navy: [light](captures/paste-after-lagoon-light.png) · [dark](captures/paste-after-lagoon-dark.png).
- **Bleu is pixel-identical** before and after over the button (x 220-510, y 1620-1740 at full size), light and dark: maximum channel difference 0.

## After the merge of develop

Develop `33434a01` (#1237, app icon) merged into the branch. The Appearance screen keeps the icon row as a card under the accent grid: [Miel light](captures/merged-honey-light-picker.png), [Lagon light](captures/merged-lagoon-light-picker.png), [Lagon dark](captures/merged-lagoon-dark-picker.png).

## Switch off against develop

The branch (`49a80d38`) against develop (`33434a01`), same simulator, switch « Couleurs d'accent Pro » off with `violet` stored. Sheets: [light](sheets/switch-off-light.png), [dark](sheets/switch-off-dark.png) (develop left, branch right).

| Screen | Light | Dark | Max channel difference (below the status bar) | Pixels differing by more than 16/255 |
|---|---|---|---|---|
| Accueil | [develop](captures/switch-off-develop-light-home.png) · [branch](captures/switch-off-branch-light-home.png) | [develop](captures/switch-off-develop-dark-home.png) · [branch](captures/switch-off-branch-dark-home.png) | 67 light, 31 dark | 131 / 104, all inside x 571-633, y 2246-2267: the animated « Balayez pour l'historique » chevron |
| Réglages | [develop](captures/switch-off-develop-light-settings.png) · [branch](captures/switch-off-branch-light-settings.png) | [develop](captures/switch-off-develop-dark-settings.png) · [branch](captures/switch-off-branch-dark-settings.png) | 1 light, 3 dark | 0 |
| Keyboard (Safari) | [develop](captures/switch-off-develop-light-keyboard.png) · [branch](captures/switch-off-branch-light-keyboard.png) | [develop](captures/switch-off-develop-dark-keyboard.png) · [branch](captures/switch-off-branch-dark-keyboard.png) | 1 light, 2 dark | 0 |

Differences of 1 to 3 are glass and blur rendering; two captures of one build 1.3 s apart already differ by 396 pixels (text cursor).

## Checks

- `swift test` (DictusCore) on `49a80d38`: 4971 tests, 4 skipped, 0 failures.
- Build DictusApp Debug (simulator) on `49a80d38`: succeeded. `swiftlint lint --strict`: clean.
- `scripts/simulator-smoke-test.sh`: `SMOKE PASS commit=49a80d38`.
