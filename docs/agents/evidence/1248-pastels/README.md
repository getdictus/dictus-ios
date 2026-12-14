# #1248 (PR #1249): pastels and charcoal, one value per colour, logo-style icons

Debug build of `f583b1ed4` on a slimmed iPhone 17 / iOS 26.5 simulator (verify-dictus-ios run `20261214-093318-f583b1ed4`), French device, `dictus.debugProEntitlementForced` and `dictus.accent.proPaletteEnabled` on. Captures resized to 874 px high.

| File | What it shows |
| --- | --- |
| `picker-lavender-light.png` | Appearance, light: 8 tiles (Bleu, Rose, Pêche, Miel, Menthe, Lagon, Lavande, Charcoal), no « Personnalisée ». Lavender mic pill and « Continuer » with navy ink; name, logo bar and ring in navy |
| `picker-honey-light.png` | The palest pastel: honey fills, navy ink, no honey text on the light background |
| `picker-charcoal-light.png` | Charcoal, light: dark gray fills with white ink |
| `picker-lavender-dark.png`, `picker-honey-dark.png` | Dark: the same fill values as in light; text accents are the pastel |
| `picker-charcoal-dark.png` | Charcoal, dark: light gray fills (#D5D8DD) with navy ink, visible on the dark background |
| `icons-light.png`, `icons-dark.png` | App icon screen: every icon is a dark tile with a light middle bar, in both modes |
| `icon-alert.png` | iOS's alert after picking Lavender: the dark-tile lavender icon in light mode |
| `home-screen-icon-lavender-light.png` | Home Screen after the change (light mode; the slimmed simulator's wallpaper is black) |
| `keyboard-lavender-light.png`, `keyboard-lavender-dark.png` | The Dictus keyboard in Safari: lavender mic pill, navy glyph, both modes |
| `keyboard-charcoal-light.png`, `keyboard-charcoal-dark.png` | Charcoal pill: dark with white glyph in light mode, light gray with navy glyph in dark mode |

Log line proving the keyboard took the colour change from the app's Darwin ping (`dictus_debug.log`):

```
[2026-12-14T08:41:28Z] DEBUG   [keyboard] <KBD> diagnosticProbe component=AccentRefresh instanceID=process action=reload details=reason=darwin changed=true palette=charcoal
```

Not shown by the simulator: the Home Screen icon in Dark and Tinted (device only), the Live Activity (not reproduced by this skill).

## Review fixes (`04588914`)

Debug build of `04588914` (CodeRabbit's two threads), same simulator setup (verify-dictus-ios run `20261214-105257`), charcoal picked.

| File | What it shows |
| --- | --- |
| `picker-anthracite-fr-light.png`, `picker-anthracite-fr-dark.png` | Appearance in French: the eighth tile and the preview read « Anthracite », not « Charcoal » |
| `experiments-no-adjusted-blue.png` | Settings › Expériences, bottom: the accent section has only « Couleurs d’accent Pro », and its footer no longer mentions the adjusted blue. The page's accessibility tree has no `adjustedBlue` identifier and no « Bleu ajusté » label |

The earlier captures above still show « Charcoal » because they come from `f583b1ed4`, before the translation.
