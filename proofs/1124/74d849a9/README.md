# #1124 at `74d849a9`: dictation stats after merging `develop` 556e1a47

2026-12-16, iOS 26.5 simulators created for this run, French, Debug build of `74d849a9`. Data from the Debug hook (`-DictusDebugDictationStats YES -DictusDebugSeedDictationStats YES`), not real dictations. « blue » is the shipped colour; « lavender » is the Pro palette v2 (#1248), switched on for these captures.

## Home, free figure (iPhone 17, trial ended)

| | Light | Dark |
| --- | --- | --- |
| Home | ![blue-home-free-light](blue-home-free-light.png) | ![blue-home-free-dark](blue-home-free-dark.png) |
| Paywall opened from the figure | ![blue-paywall-from-figure-light](blue-paywall-from-figure-light.png) | ![blue-paywall-from-figure-dark](blue-paywall-from-figure-dark.png) |

## Home, Pro (iPhone 17, 14-day trial)

| | Light | Dark |
| --- | --- | --- |
| Blue | ![blue-home-pro-light](blue-home-pro-light.png) | ![blue-home-pro-dark](blue-home-pro-dark.png) |
| Lavender | ![lavender-home-pro-light](lavender-home-pro-light.png) | ![lavender-home-pro-dark](lavender-home-pro-dark.png) |

## Pro stats screen (iPhone 17)

| | Light | Dark |
| --- | --- | --- |
| Blue, top | ![blue-stats-top-light](blue-stats-top-light.png) | ![blue-stats-top-dark](blue-stats-top-dark.png) |
| Blue, scrolled | ![blue-stats-bottom-light](blue-stats-bottom-light.png) | ![blue-stats-bottom-dark](blue-stats-bottom-dark.png) |
| Lavender, top | ![lavender-stats-top-light](lavender-stats-top-light.png) | ![lavender-stats-top-dark](lavender-stats-top-dark.png) |
| Lavender, scrolled | ![lavender-stats-bottom-light](lavender-stats-bottom-light.png) | ![lavender-stats-bottom-dark](lavender-stats-bottom-dark.png) |

The day bars are the one code change: they read the fill (`dictusAccentSurface`), so in light mode a Pro colour draws its pastel and not its near-black ink. Blue is the same value as before.

## Share image, the exact 1080 × 1350 PNG handed to the share sheet

| | Light | Dark |
| --- | --- | --- |
| Blue | ![blue-share-image-light](blue-share-image-light.png) | ![blue-share-image-dark](blue-share-image-dark.png) |
| Lavender | ![lavender-share-image-light](lavender-share-image-light.png) | ![lavender-share-image-dark](lavender-share-image-dark.png) |

The image always draws its dark version, whatever the phone's mode.

## Home layout, trial in its last 2 days, stats card and last transcription

| | Light | Dark |
| --- | --- | --- |
| iPhone 15 Pro Max | ![blue-layout-15promax-light](blue-layout-15promax-light.png) | ![blue-layout-15promax-dark](blue-layout-15promax-dark.png) |
| iPhone SE (3rd gen) | ![blue-layout-se3-light](blue-layout-se3-light.png) | ![blue-layout-se3-dark](blue-layout-se3-dark.png) |
| iPhone SE, scrolled | ![blue-layout-se3-scrolled-light](blue-layout-se3-scrolled-light.png) | ![blue-layout-se3-scrolled-dark](blue-layout-se3-scrolled-dark.png) |

For the layout captures the App Group says Parakeet v3 is downloaded, which it is not, so that the mic shows.
