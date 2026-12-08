# Proofs for #1183 (iPad app design study, #1182, refs #783)

Proof-only branch, never merged. Everything here was produced on 2026-12-08 on simulators created for the study (iOS 27.2) and deleted afterwards.

| Folder | Content |
| --- | --- |
| `overview/` | One sheet per screen: every device at the same scale (0.32 px per pt) |
| `ipad11/`, `ipad13/`, `mini/` | Mock-ups at 1 px per point, `<screen>-portrait.png` and `<screen>-landscape.png`. Devices: iPad Pro 11-inch (M5) 834 × 1210 pt, iPad Pro 13-inch (M5) 1032 × 1376 pt, iPad mini (A20 Pro) 756 × 1158 pt |
| `duo/` | iPhone Duo mock-ups at 1 px per point: `open-`, `half-book-`, `half-tabletop-`, `closed-<screen>.png`; `open-home-today.png` and `open-recording-today.png` centre in the safe area (today's behaviour) for comparison |
| `references/` | App Store iPad screenshots of the apps studied (source links in the study) and two Apple apps captured on the iPad Pro 13 simulator |
| `measures/` | Raw probe output (one JSON per line): Duo tab bar and safe area per posture, Duo hinge and reserved regions, iPad window and sidebar |
| `prototype/` | Source of the throwaway SwiftUI prototype and probe, compiled with `swiftc` outside the repository, and the capture scripts |

Screens: home, recording, history, models, settings, pro (hub), paywall, onboarding. Data in the mock-ups is invented.
