# Evidence for #1160 (#982)

Not product code. Before/after captures for PR #1160: `develop` `d526f3bf` against the branch `5297d995`, Debug simulator builds (each folder's `build.txt` is the keyboard bundle's `DictusBuildInfo.plist`).

| Folder | Device | What |
| --- | --- | --- |
| `iphone-develop/`, `iphone-fix/` | iPhone 17, iOS 27.2 (24B8117) | Fresh portrait and landscape, hot rotation both ways, re-shown after a hidden rotation; row off and on |
| `duo-develop/`, `duo-fix/` | iPhone Duo, iOS 27.2 (24B91016s) | Folded fresh → hot unfold → rotate tall → rotate wide → fold; open wide and tall fresh; row off and on |
| `duo-fold-develop/`, `duo-fold-fix/` | iPhone Duo | Fresh open-wide keyboard, then a hot fold to the cover |

Each step has a screenshot (`.png`, 3×) and its Dictus/host log lines (`.log`). `keyscan.txt` gives each screenshot's key rows in points (the #785 study's `keyscan`). `bench954-*.md` are the #954 in-process bench reports (`run.sh --langs fr`).

Key files:
- #982 itself: `duo-develop/rowon-4-hot-rotate-wide.png` (number row in the wide pose) against `duo-fix/rowon-4-hot-rotate-wide.png`.
- Unfold, row off: `duo-*/rowoff-2-hot-unfold-wide.png`.
- Fold, row off: `duo-fold-*/rowoff-9-hot-fold-from-wide-cover.png`.
- The one change on an ordinary iPhone: `iphone-*/rowoff-2-hot-to-landscape.png`.

Tools (`tools/`): the drivers, and KbProbe. KbProbe is the #785 study's, plus Darwin-notification rotation, because the general runtime ignores Device Hub's orientation event. `hinge.m` and `keyscan.swift` are unchanged from `proofs/1154` (`docs/agents/evidence/785/tools/`).
