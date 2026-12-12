# #1235 part 3, round 2: version A with Pierre's decisions (12/12)

Mock-ups only, no PR. The code is local commit `c7954f33` on the branch `mockup/1235-picker`, which is never pushed. The real PR will be rewritten from it. Round 1 (versions A and B) is in [`../1235-picker/`](../1235-picker/), unchanged.

Simulator: iPhone 17, iOS 26.5, in French. Debug build of `e0d7d7ef` (develop, with parts 1 and 2 merged) plus the round 2 changes (the build ran before the commit; the only later edits are lint fixes). Pro is forced (`dictus.debugProEntitlementForced`) and « Couleurs d'accent Pro » is on. Captured 2026-12-12.

## 1. Pastel palette

Seven presets. Brand blue stays first and stays the default. Every preset has one value for light mode and one for dark mode, plus the colour of the text and glyph that sit on it ("ink").

| Name | Light: accent / gradient | Light ink | Dark: accent / gradient | Dark ink |
| --- | --- | --- | --- | --- |
| Bleu (default) | `#3D7EFF` / `#6BA3FF → #2563EB` | white 3.7:1 | same as light | white 3.7:1 |
| Lavande | `#6E5695` / `#826BAB → #5A4380` | white 6.1:1 | `#C7AFF5` / `#D6C1FF → #AE96DA` | navy 9.4:1 |
| Rose | `#924C69` / `#A8607D → #7C3855` | white 6.1:1 | `#F2A3C1` / `#FFB5D1 → #D68AA8` | navy 9.3:1 |
| Pêche | `#905326` / `#A6683B → #7A400D` | white 6.1:1 | `#F0AD7F` / `#FFBE91 → #D59466` | navy 9.5:1 |
| Miel | `#7B5F06` / `#907326 → #644C00` | white 6.0:1 | `#D9BA70` / `#E9CA80 → #BFA157` | navy 9.7:1 |
| Menthe | `#006E55` / `#1E8469 → #005843` | white 6.2:1 | `#76D3B4` / `#87E3C4 → #5CB99B` | navy 10.1:1 |
| Lagon | `#006B85` / `#10819E → #00566B` | white 6.1:1 | `#6ECCEC` / `#7EDDFD → #53B3D1` | navy 9.9:1 |

Navy ink is `#0A1628`, the brand background.

What changes for the user: the colours are now soft pastels in dark mode, with dark text on the « Continuer » button and a dark mic glyph in the keyboard. In light mode the same hues are deeper and quieter, because there the accent is also text on a white background.

| | Bleu | Lavande | Pêche |
| --- | --- | --- | --- |
| Light | ![](p-light-blue.png) | ![](p-light-lavender.png) | ![](p-light-peach.png) |
| Dark | ![](p-dark-blue.png) | ![](p-dark-lavender.png) | ![](p-dark-peach.png) |

### Readability rule (`AccentDerivation`, shared by the presets and the custom colour)

Each preset is only a hue (an OKLCH seed). The rule computes the rest, so a preset and a custom colour follow the same rule.

1. Keep the hue. Cap the chroma at 0.13 in light mode and 0.11 in dark mode.
2. **Light mode:** start at lightness min(pick, 0.62), then darken in 0.005 steps until all of these hold at **4.5:1 or more** (WCAG 2.x):
   - white text reads on the accent and on its lighter gradient end (L + 0.07);
   - the accent, used as text, reads on `#F2F2F7` (grouped background), `#FFFFFF` and `#DDDFE3` (keyboard).
3. **Dark mode:** start at lightness max(pick, 0.80), then lighten until all of these hold at **4.5:1 or more**:
   - navy text `#0A1628` reads on the accent and on its darker gradient end (L − 0.08);
   - the accent reads on `#0A1628`, `#161C2C`, `#1C1C1E` and `#171717`.
4. Out-of-gamut colours are brought back into sRGB by lowering the chroma, never by changing the hue.

`AccentPaletteTests` checks every preset, plus 216 picks on a 6 × 6 × 6 RGB grid and 11 hand-picked extremes (white, black, very pale yellows, near-black, pure primaries), in both modes.

**Known exception:** brand blue keeps its shipped values. White on `#3D7EFF` is 3.7:1. That is below 4.5 for text, but the only thing on the accent is the mic glyph, an icon, and 3:1 is enough for icons. It is also the default that has shipped since 1.0.

## 2. Realistic keyboard preview

The card at the top of the screen now shows the keyboard's real toolbar: the menu glyph on the left and the mic pill on the right, at the toolbar's real size.

How it is built (`DictusApp/Views/KeyboardToolbarPreview.swift`): a small read-only view that **mirrors** the toolbar. It does not reuse `ToolbarView`.

- Height 52 pt (`KeyboardToolbarMetrics.barHeight`, #166). Margins and paddings come from `KeyboardToolbarMetrics.phone`.
- `AnimatedMicButton(status: .idle, isPill: true, pillMetrics: KeyboardToolbarMetrics.phone.pill)`, exactly like `ToolbarView`'s `disabledMic`. `DictationStatus` comes from DictusCore.
- The accent comes from `AccentTheme`, the same live source the keyboard reads (#1186).
- No haptics and no gestures (`allowsHitTesting(false)`). The view is hidden from VoiceOver.

**The real PR will do it the same way:** a read-only mirror built only from DictusCore pieces. `ToolbarView` stays in the keyboard target. No `KeyboardState` or `SuggestionState` shim. Nothing in `ToolbarView.swift` changes.

One change in DictusCore goes with this: the mic glyph in `AnimatedMicButton` now uses the accent's ink (`dictusOnAccent`) when idle. That is white on Bleu and on every light-mode preset, and navy on the dark-mode pastels. While recording or transcribing it stays white on red, as today. The keyboard takes this change automatically.

## 3. Custom colour (« Personnalisée »)

The last tile opens the system colour picker (SwiftUI `ColorPicker`). Dictus keeps the hue of the pick and applies the readability rule above, separately for light and dark. Under the grid, three chips show the derivation: « Choisie » (the pick) → « Clair » → « Sombre ». The pick is stored in the App Group (`dictus.accent.customColor`), so the keyboard and the Live Activity read the same value.

Picks captured on the simulator:

| Pick | Light accent | Dark accent |
| --- | --- | --- |
| very pale yellow `#FEFCDD` | `#656349` (darkened until white text reads) | `#FEFCDD` (kept) |
| very dark indigo `#11053B` | `#11053B` (kept) | `#B4B6FA` (lightened until navy text reads) |

More examples from the tests: `#FAFAFA` → light `#626262`, dark `#FAFAFA`; `#0B0B0B` → light `#0B0B0B`, dark `#BEBEBE`.

What changes for the user: any colour can be chosen, and the app adjusts it in each mode so that text on the colour, and the colour itself as text, stays readable. A very pale pick looks muted in light mode, and a very dark pick looks lighter in dark mode. The chips show this before the user leaves the screen.

| | Picker open | Pale pick | Result | Dark pick | Result |
| --- | --- | --- | --- | --- | --- |
| Light | ![](c-light-1-picker-open.png) | ![](c-light-2-pale-picked.png) | ![](c-light-3-pale-result.png) | ![](c-light-4-dark-picked.png) | ![](c-light-5-dark-result.png) |
| Dark | ![](c-dark-1-picker-open.png) | ![](c-dark-2-pale-picked.png) | ![](c-dark-3-pale-result.png) | ![](c-dark-4-dark-picked.png) | ![](c-dark-5-dark-result.png) |

## 4. App icon colours (separate setting)

Settings › Appearance › « Icône de l'app ». This setting is independent of the accent: changing one does not change the other. There are nine icons: the brand icon (default) and eight pastels around the colour wheel. Every icon is drawn from `DictusLogoGeometry` by the renderer from `feature/1235-matching-app-icon`, copied here. Each icon is an alternate icon (`setAlternateIconName`) with a light, a dark and a tinted variant. iOS shows its own confirmation, « Vous avez modifié l'icône de « Dictus » ».

| Name | OKLCH hue | Light: tile / centre bar | Dark: tile / centre bar |
| --- | --- | --- | --- |
| Dictus (default) | – | `#0D2040 → #071020` / `#6BA3FF → #2563EB` | same as light |
| Rose | 8° | `#FFE8EB → #FDBDC8` / `#C14D69 → #871F3E` | `#391D22 → #210D11` / `#FFD0D7 → #EB8A9C` |
| Abricot | 55° | `#FFEADC → #F8C5A2` / `#B95E00 → #773A00` | `#372010 → #200F04` / `#FFD4B8 → #E5955D` |
| Miel | 92° | `#F9EECD → #E2D099` / `#947700 → #5E4B00` | `#2E2609 → #191302` / `#F1DDA1 → #C6A848` |
| Pistache | 132° | `#E3F5D7 → #BFDCA9` / `#578C19 → #335900` | `#1E2B13 → #0E1706` / `#CBEAB3 → #8EBB69` |
| Menthe | 172° | `#D1F9EB → #9EE2CB` / `#008F73 → #005B48` | `#092D24 → #011912` / `#A7F0D8 → #47C3A2` |
| Lagon | 218° | `#D4F5FF → #98DEF2` / `#0089A3 → #005769` | `#042C35 → #00171E` / `#A5EBFF → #36BDDD` |
| Lavande | 288° | `#EDECFF → #CECAFF` / `#7868CD → #4C3A93` | `#25233B → #131123` / `#DCD9FF → #A79EF2` |
| Lilas | 330° | `#FFE5FC → #EEC0E9` / `#AA55A4 → #752870` | `#331E31 → #1C0E1B` / `#FDCBF8 → #D58ECF` |

Side bars: in light mode, the deep ink of the hue (OKLCH L 0.32, C 0.07) at 45 % and 65 % opacity; in dark mode, white at 45 % and 65 %, as in the brand icon.

What changes for the user: they can put a pastel Dictus icon on the Home Screen without changing the colour of the app and the keyboard, and the reverse.

![All nine icons: light, dark, tinted](app-icons-light-dark-tinted.png)

| | Icon screen | iOS confirmation | Chosen |
| --- | --- | --- | --- |
| Light (choosing Lavande) | ![](i-light-1-screen.png) | ![](i-light-2-alert.png) | ![](i-light-3-chosen.png) |
| Dark (choosing Miel) | ![](i-dark-1-screen.png) | ![](i-dark-2-alert.png) | ![](i-dark-3-chosen.png) |

Home Screen:

| Light, Lavande | Dark, Lavande | Dark, Miel |
| --- | --- | --- |
| ![](h-light-lavender.png) | ![](h-dark-lavender.png) | ![](h-dark-honey.png) |

### Limits of these captures

- **Tinted Home Screen: not captured.** On this simulator, « Personnaliser » in the Home Screen edit menu opens nothing, even with wallpapers and widgets re-enabled. The tinted variants are shown in the contact sheet above as rendered: white bars on transparent. iOS colours them with the user's tint.
- **Dark Home Screen:** the simulator's Home Screen icon style stayed on light, so the Home Screen captures in dark appearance show the light variant of the icon. The dark variant is in the contact sheet, and also in the iOS confirmation alert in dark mode, where iOS itself drew it.
