# #1248: Ardoise alternate app icon (PR #1255)

Simulator: iPhone 17, iOS 26.5, French, slimmed (simslim). Debug build of `bdf24062` (the PR head). Pro forced (`dictus.debugProEntitlementForced`), « Couleurs d'accent Pro » on. Captured 2026-12-14 with `verify-dictus-ios`.

| Icon (light = dark) | Tile | Centre bar | Rim | Side bars |
| --- | --- | --- | --- | --- |
| ![](00-icon-slate.png) | `#23272C → #101419` | `#D9DEE6 → #A6ABB3` | `#9A9FA6` | white 45 % / 65 % |

The pastels' OKLCH lightness steps (tile 0.27 → 0.19, bar 0.90 → 0.74, rim 0.70) at the slate accent's hue and chroma (`#70757C`: 257°, C 0.012).

| Picker, ten tiles | iOS confirmation | Ardoise chosen | Home Screen |
| --- | --- | --- | --- |
| ![](01-app-icon-picker.png) | ![](02-app-icon-alert.png) | ![](03-app-icon-slate-selected.png) | ![](04-home-screen-slate.png) |

Log (App Group `dictus_debug.log`):

```
<APP> diagnosticProbe component=AppIconSwitcher instanceID=app action=setAlternateIconName details=icon=AppIcon-Slate reason=setting ok
```

Built `Info.plist`, `CFBundleAlternateIcons`: AppIcon-Apricot, Honey, Lagoon, Lavender, Lilac, Mint, Pistachio, Rose, Slate.

Not shown by the simulator: the dark and tinted Home Screen variants (Modifier › Personnaliser), a device check.
