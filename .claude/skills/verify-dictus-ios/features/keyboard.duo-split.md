# iPhone Duo split keyboard

- **ID:** `keyboard.duo-split`
- **Tier:** Gratuit (Free), Experiments menu only: Debug and TestFlight builds; read at its default (off) in the App Store build
- **Targets:** DictusKeyboard + DictusCore (+ one switch in DictusApp)
- **Screens:** `kbd.split`, `kbd.panel` (its « Clavier » row) — see [screens.md](screens.md)

## Sub-features

- `keyboard.duo-split-halves` (#1190): on the iPhone Duo open and held upright (the inner panel wider than tall), the keys are drawn in two halves at the keyboard's sides, Apple's split keys (46.3 pt keycaps on a 57 pt pitch, 10 pt in from each side), with nothing between them: a tap in the middle types nothing. The key across a row's middle is on both halves (QWERTY's G and V, AZERTY's V, QWERTZ's Z and H, the 123 page's ?), the space bar is cut in two. Same rows, same heights: the declared height does not move (#166). Spatial autocorrect, Adaptive touch and swipe typing read every touch on the joined page (`SplitKeyPlane.unsplit`, Hex's `unsplitX`), so the key on both halves is one key. Folded, turned, or on any other iPhone or iPad, the keyboard is joined, whatever is stored.
- `keyboard.duo-split-choice` (#1190): « Clavier : Joint | Séparé » first in the ☰ panel (`keyboard.panel.split.joined`, `keyboard.panel.split.split`), App Group key `dictus.keyboard.duoSplitSelected`, joined by default. Shown only on a foldable iPhone with the switch on. A choice redraws the keys in place; the panel stays open.
- `keyboard.duo-split-toggle`: « iPhone Duo : clavier séparé » in Réglages → Expériences, the test menu of #1203 (`settings.keyboard.experiments.duoSplit`, key `dictus.keyboard.duoSplit`, off by default; Titus, 2026-12-11). It follows the menu's rule (`ExperimentsMenu.value`, through `KeyboardFeatureSettings.experiment`). Off, the ☰ panel has no « Clavier » row and the keyboard is exactly develop's.

## How to get to it (user POV)

1. In a Debug or TestFlight build, Réglages → Expériences → « iPhone Duo : clavier séparé » on.
2. On the iPhone Duo open and upright, hold ☰, then « Séparé »; close the panel with ✕. Fold or turn the phone: the keyboard joins; open it upright again: it splits.

## Driving it with axe + Argent

Needs the iPhone Duo simulator (runtime `iOS-27-2-iPhone19-4`) and the hinge helper of the #785 study (`docs/research/785-keyboard-iphone-duo/README.md`, Appendix A). `axe` taps only the cover's display on the Duo; the #1190 proofs used `hosttap` (#1160, on the proofs branch), which reaches the inner panel, on a simulator without simslim. Under Xcode 27.2 `hosttap` no longer works: the official signed AXe 2.2.0 binary replaces it for simulator taps (2026-12-12).

```bash
D=.claude/skills/verify-dictus-ios/scripts/drive.sh
$D set-default dictus.keyboard.duoSplit -bool YES          # the switch
$D set-default dictus.keyboard.duoSplitSelected -bool YES  # « Séparé », as the ☰ pill writes it
# Open the Duo upright (hinge angle 180, rotate portrait), focus a field: two halves.
```

The proof is the screenshot of the inner panel (two halves, the middle empty) and the `KeyboardPanelView duoSplitSelected split=true` line when the choice comes from the panel.

## Gotchas

- Without a hinge angle (iOS 27.2 gives a keyboard extension none, #1181), the split cannot follow Apple's (split half folded, joined flat): the user chooses, and the choice also splits the Duo open flat.
- The suggestion bar, the toolbar and the recording overlay stay across the whole width; Apple puts its predictions over the right half.
- Typing and swipe on two thumbs, the reach of the middle keys and a tap in the middle typing nothing are device checks (Physical test shortlist).
- No capture in `docs/agents/screens/`: the captures are on the `proofs/` branch named in the PR (no PNG in a PR).
