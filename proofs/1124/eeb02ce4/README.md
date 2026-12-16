# #1124 at `eeb02ce4`: Home with the stats off is develop's Home

2026-12-16, iPhone SE (3rd generation) simulator, iOS 26.5, French, Debug builds, trial in its last 2 days, a last transcription. The App Group says Parakeet v3 is downloaded, which it is not, so that the mic shows.

With the stats off, the previous head folded the trial reminder into the badge and faded the cards at the bottom. Now only the stats card brings those two changes.

| | Stats off, `eeb02ce4` | `develop` 556e1a47 |
| --- | --- | --- |
| Light | ![](se3-stats-off-branch-light.png) | ![](se3-develop-light.png) |
| Light, scrolled | ![](se3-stats-off-branch-scrolled-light.png) | ![](se3-develop-scrolled-light.png) |
| Dark | ![](se3-stats-off-branch-dark.png) | ![](se3-develop-dark.png) |
| Dark, scrolled | ![](se3-stats-off-branch-scrolled-dark.png) | ![](se3-develop-scrolled-dark.png) |

Compared pixel by pixel at 750 × 1334: rows 0 to 847 (status bar, header and cards) are identical in all four pairs. Below, only the mic's halo, arrows and the chevron differ; they are animated, and this PR does not touch them.

Stats on, unchanged (seeded data):

| | Light | Dark |
| --- | --- | --- |
| Top | ![](se3-stats-on-light.png) | ![](se3-stats-on-dark.png) |
| Scrolled | ![](se3-stats-on-scrolled-light.png) | ![](se3-stats-on-scrolled-dark.png) |

The stats screen and the share image did not change: see [`74d849a9`](../74d849a9/README.md).
