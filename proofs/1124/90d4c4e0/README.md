# #1124 at `90d4c4e0`: the stats card's chevron

2026-12-16, iPhone 17 simulator, iOS 26.5, French, Debug builds, seeded data, 14-day trial. Before: `eeb02ce4`. After: `90d4c4e0`.

| | Before | After |
| --- | --- | --- |
| Light | ![](before-light.png) | ![](after-light.png) |
| Dark | ![](before-dark.png) | ![](after-dark.png) |

Horizontal positions, in points, from the accessibility tree (screen 402 pt wide):

| | Before | After |
| --- | --- | --- |
| Statistics card, chevron | 310.67 to 317.33 | **363.33 to 369.33** |
| Dictus Pro card, chevron | 363.33 to 369.33 | **363.33 to 369.33** |
| Share button (44 × 44) | 326 to 370 | 313 to 357 |

VoiceOver reads the same two elements with the same labels: « 7 derniers jours, 2 260 mots dictés, environ 27 min gagnées » and « Partager mon chiffre ». A press on the chevron or the text opens the stats, a press on the share button opens the share sheet.

The two cards, before above after:

| Light | Dark |
| --- | --- |
| ![](cards-before-after-light.png) | ![](cards-before-after-dark.png) |

Free user (a lock, ending the row the same way), and accessibility text size:

| Free | Large text |
| --- | --- |
| ![](after-free-light.png) | ![](after-large-text-light.png) |
