# iPad: paywall column and Pro hub grid (#1351)

Proof-only branch, never merged. iOS 26.5 simulators, French, US storefront prices. `before` = `a9860871` (develop), `after` = `22a62602` unless said otherwise.

Boards, top row before, bottom row after: `board-mini.png`, `board-pro13.png` (hub and paywall during the trial), `board-mini-paid.png`, `board-pro13-paid.png` (subscriber hub and thank-you page).

Width of the button, accessibility frame, points:

| Device | Screen | Before | After |
| --- | --- | --- | --- |
| iPad mini, portrait | hub / paywall | 640 / 704 | 380 / 500 |
| iPad mini, landscape | hub / paywall | 640 / 1093 | 380 / 500 |
| iPad Pro 13-inch, portrait | hub / paywall | 640 / 992 | 380 / 500 |
| iPad Pro 13-inch, landscape | hub / paywall | 640 / 1336 | 380 / 500 |

- `subscriber` and `success` need a purchase, which a simulator cannot make: both come from a throwaway build of the same code (`before`: `a9860871`, `after`: `1886a46c`) with the state forced. That patch was never committed. The commits after `1886a46c` only change the paywall's column at accessibility text sizes.
- `trial-ended` has no before: the page opens once.
- `ax3` = accessibility-extra-large text, `ax5` = the largest size (`fr`, `de`, `es`), captured with the final 760 pt column.
- `iphone17`: the paywall is pixel-identical in light mode. On the hub every element of the screen has the same frame; the pixels differ by at most 20/255, no more than between two launches of the unchanged app (glass rendering).
