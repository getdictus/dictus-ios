# Captures for the iPad gap list of December 2026 (#783)

Proof-only branch, never merged. Read by `docs/ipad/783-ipad-gaps-2026-12.md`.

- **Build:** `develop` at `26fba91f`, Debug. Both bundles' `DictusBuildInfo.plist` printed `26fba91f`.
- **Devices:** simulators created for the run, iOS 26.5: iPad Pro 13-inch (M5), iPad mini (A17 Pro), and one iPhone 17 for a comparison. Nothing here is a physical device.
- **Seed:** onboarding done, Pro forced (Debug), trial started, « Small (quantifié) » listed without its files, six made-up history records.
- **Size:** 1 px per point.

| Name | What it shows |
| --- | --- |
| `*-off-*` | the default layout, « Disposition iPad » off |
| `*-on-*` | the same screens with « Disposition iPad » on (Experiments) |
| `*-trial-sheet-*` | the trial announcement |
| `*-pro-hub-*`, `*-paywall-*` | the Pro covers; the simulator has no StoreKit products, so no plan cards |
| `*-onb-*` | onboarding, welcome and language steps |
| `*-home-pro-card-after-tap` | Home 1.5 s after one tap in the middle of the « Dictus Pro » card |
| `*-ax-*` | text size `accessibility-extra-large` |
| `*-kb-dictus-*`, `*-kb-apple-*` | the Dictus and Apple keyboards in Safari, no Full Access |
