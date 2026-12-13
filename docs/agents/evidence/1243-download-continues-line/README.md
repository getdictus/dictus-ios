# #1243 — "The download continues if you leave the app." on the Models screen (#1242)

Simulator proof, not for merge. iPhone 17, iOS 26.5 (slimmed), Debug build of `9cfee3f7`, driven with the `verify-dictus-ios` skill on 2026-12-13.

## French (Medium, 1529 MB)

| Step | Capture | Progress |
| --- | --- | --- |
| Models → Medium: overlay while downloading, « Le téléchargement continue si vous quittez l'app. » | `fr-01-downloading.png` | 0 % |
| Home (app in background) | `fr-03-home-screen.png` | — |
| Back in Dictus, Models tab | `fr-05-models-after-return.png` | 41 % |

## English (Small, 486 MB)

| Step | Capture | Progress |
| --- | --- | --- |
| Models → Small: "The download continues if you leave the app." | `en-11-downloading.png` | 0 % |
| Home (app in background) | `en-12-home-screen.png` | — |
| Back in Dictus, Models tab | `en-13-back-in-app.png` | 28 % |
| Download done, compile phase: line back to "Please stay on this page and do not leave the app." (unchanged) | `en-14-compiling.png` | — |

`download.log` holds the App Group log lines for both runs (`modelDownloadProgress` before and after the background stay).

Note: on this simulator iOS ended the app process a few seconds after it went to the background and relaunched it in the background for the URLSession events (`appBackgroundSessionEvents`, `modelDownloadSessionRestored`). The download went on through that; doctor found no crash signal. The return therefore lands on the Home tab, and the overlay is found again under Models.
