# #1237: app icon colours, a setting of its own (#1235, round 2)

Rework of #1237 after Pierre approved the round 2 mock-ups (`../1235-picker-round2/` on `proofs/1235-picker`). The Home Screen icon no longer follows the accent: « Icône de l'app » under Settings › Appearance offers Dictus blue (default, the primary icon) and eight pastels. The first version of this PR (accent-matched icons) keeps its evidence in `../1237-matching-app-icon/`, now superseded.

Simulator: iPhone 17, iOS 26.5, French, slimmed (simslim). Debug build of `95f8c06c` (the code is identical to the pushed head; the build ran before the two commits, on the same tree). Pro forced (`dictus.debugProEntitlementForced`), « Couleurs d'accent Pro » on. Captured 2026-12-12 with `verify-dictus-ios`.

## Icons: names and colours

Each pastel is one OKLCH hue at fixed lightness and chroma, written out in sRGB in `AppIconColor.colors(dark:)`. Side bars: light, the deep ink of the hue at 45 % and 65 % opacity; dark, white at 45 % and 65 %, as the brand icon. Tinted: white bars on black, identical for every icon (iOS applies the tint).

| Name (fr / en) | Alternate icon | Light: tile / centre bar / side bars | Dark: tile / centre bar |
| --- | --- | --- | --- |
| Bleu Dictus / Dictus blue (default) | primary (`nil`) | `#0D2040 → #071020` / `#6BA3FF → #2563EB` / white | same as light |
| Rose / Rose | `AppIcon-Rose` | `#FFE8EB → #FDBDC8` / `#C14D69 → #871F3E` / `#50222C` | `#391D22 → #210D11` / `#FFD0D7 → #EB8A9C` |
| Abricot / Apricot | `AppIcon-Apricot` | `#FFEADC → #F8C5A2` / `#B95E00 → #773A00` / `#4D2809` | `#372010 → #200F04` / `#FFD4B8 → #E5955D` |
| Miel / Honey | `AppIcon-Honey` | `#F9EECD → #E2D099` / `#947700 → #5E4B00` / `#3F3100` | `#2E2609 → #191302` / `#F1DDA1 → #C6A848` |
| Pistache / Pistachio | `AppIcon-Pistachio` | `#E3F5D7 → #BFDCA9` / `#578C19 → #335900` / `#253A11` | `#1E2B13 → #0E1706` / `#CBEAB3 → #8EBB69` |
| Menthe / Mint | `AppIcon-Mint` | `#D1F9EB → #9EE2CB` / `#008F73 → #005B48` / `#003D2F` | `#092D24 → #011912` / `#A7F0D8 → #47C3A2` |
| Lagon / Lagoon | `AppIcon-Lagoon` | `#D4F5FF → #98DEF2` / `#0089A3 → #005769` / `#003A47` | `#042C35 → #00171E` / `#A5EBFF → #36BDDD` |
| Lavande / Lavender | `AppIcon-Lavender` | `#EDECFF → #CECAFF` / `#7868CD → #4C3A93` / `#312C54` | `#25233B → #131123` / `#DCD9FF → #A79EF2` |
| Lilas / Lilac | `AppIcon-Lilac` | `#FFE5FC → #EEC0E9` / `#AA55A4 → #752870` / `#462444` | `#331E31 → #1C0E1B` / `#FDCBF8 → #D58ECF` |

The values match the round 2 README. The PNGs are regenerated with `cd DictusCore && DICTUS_RENDER_APP_ICONS=1 swift test --filter AppIconRenderTests`; every run compares the committed PNGs with the renderer.

![Light, dark and tinted, the nine icons as committed](30-sheet-light-dark-tinted.png)

## Settings screens

| Appearance (light) | App icon (light) | App icon (dark) | iOS confirmation |
| --- | --- | --- | --- |
| ![](01-appearance-light.png) | ![](02-icon-screen-light.png) | ![](03-icon-screen-dark.png) | ![](04-alert-rose-light.png) |

## Home Screen, each icon

| Rose | Abricot | Miel | Pistache | Menthe |
| --- | --- | --- | --- | --- |
| ![](10-home-rose.png) | ![](11-home-apricot.png) | ![](12-home-honey.png) | ![](13-home-pistachio.png) | ![](14-home-mint.png) |

| Lagon | Lavande | Lilas | Back to Dictus blue |
| --- | --- | --- | --- |
| ![](15-home-lagoon.png) | ![](16-home-lavender.png) | ![](17-home-lilac.png) | ![](20-home-back-to-dictus-blue.png) |

## « Couleurs d'accent Pro » switched off

With Lavande on the Home Screen, turning the switch off in Expériences switches back to the primary icon (iOS shows its alert with the blue icon). The Appearance row, and with it the App icon row, disappears from Settings, as on `develop`.

| Before (Lavande) | Switch off: iOS alert | Settings: no Appearance row | Home Screen |
| --- | --- | --- | --- |
| ![](21-home-lavender-before-switch-off.png) | ![](22-switch-off-alert.png) | ![](23-settings-switch-off.png) | ![](24-home-switch-off.png) |

## Log

Every change logged by `AppIconSwitcher` (App Group `dictus_debug.log`):

```
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Rose ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Apricot ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Honey ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Pistachio ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Mint ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Lagoon ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Lavender ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Lilac ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Rose ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=primary ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Lavender ok
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=primary ok   ← switch off
```

## Limits

- **Tinted and dark Home Screen not captured.** The slimmed simulator's Home Screen stays on the light icon style; the dark and tinted variants are shown in the sheet above, as committed.
- The wallpaper is black because simslim disables it; it is not part of the change.
- Simulator only. How iOS renders the dark and tinted variants on a real iPhone, and the alert there, need the device test.
