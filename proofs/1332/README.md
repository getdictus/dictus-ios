# Trial announcement on iPad (#1332)

Proof-only branch, never merged. iOS 26.5 simulators, French, `before` = `26fba91f` (develop), `after` = the fix branch.
`default` = default text size, `ax3` = accessibility-extra-large, `ax5` = the largest size.

Visible part of « Commencer mon essai gratuit » without scrolling (accessibility frame, points):

| Device | Text | Before | After |
| --- | --- | --- | --- |
| iPad mini, portrait and landscape | default | 1.5 of 56 | 56 of 56 |
| iPad Pro 13-inch, portrait and landscape | default | 1.5 of 56 | 56 of 56 |
| iPad mini and Pro 13-inch, both orientations | ax3 | not on screen | whole, 134.5 |
| iPhone 17, portrait | default | 46 of 56 | 46 of 56, same frames |

`ipad-mini-landscape-default-scrolled` is the only iPad case at the default text size where the terms do not all fit: they scroll above the button.
`ipad-pro13-portrait-after-tap` is Home once the button was tapped: trial started, 14 days left.
