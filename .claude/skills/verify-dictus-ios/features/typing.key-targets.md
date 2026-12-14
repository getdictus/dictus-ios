# Predictive key targets

- **ID:** `typing.key-targets`
- **Tier:** Gratuit (Free), Experiments menu only: Debug and TestFlight builds; read at its default (off) in the App Store build
- **Targets:** DictusKeyboard + DictusCore (+ one switch in DictusApp)
- **Screens:** `kbd.keys` (no screen of its own: the drawn keys never move) — see [screens.md](screens.md)

## Sub-features

- `typing.key-targets-pick` (#949): a tap near the edge between two letter keys types the letter the word being typed needs next, as Apple's keyboard does: the invisible boundary between the two keys moves toward the less likely one, by at most 0.15 key width. A tap within 0.25 key of a keycap's centre always types that key. The language comes from the `<lang>_spellcheck.dict` trie the keyboard already ships (frequency of every word under the prefix, accents folded: `tres` counts toward `très`); no n-gram is read. Only letter keys on the letter pages are redistributed: space, shift, delete, return, 123 and the AZERTY accent key keep today's hit test, and so do the 123 and `#+=` pages. A tap in a gap between two cells (#954's top-row bands) types a letter instead of nothing. A finger that drifts after touch-down keeps the key chosen at touch-down through `KeyBorderCushion` (#1136), the model's choice included; past the cushion the model picks again, from the word read at touch-down. Where the finger landed still reaches the spatial decoder and the typing journal unchanged. French, English, Spanish and German; a language without a dictionary keeps today's hit test.
- `typing.key-targets-toggle`: « Zones de touche prédictives » (« Predictive key targets ») switch in Réglages → Expériences, the test menu of #1203 (`settings.keyboard.experiments.keyTargets`, key `dictus.keyboard.keyTargets`, off by default; Titus, 2026-12-11). It follows the menu's rule (`ExperimentsMenu.value`, through `KeyboardFeatureSettings.experiment`): a Debug or TestFlight build acts on the stored choice, the App Store build reads the default (off) whatever is stored. The keyboard reads it in `refreshExperiments`, at each appearance and for each new keyboard view, never per tap. Off, the keyboard holds no picker and its hit test is exactly develop's (`keyIndexPath`).

## How to get to it (user POV)

1. In a Debug or TestFlight build, Réglages → Expériences → « Zones de touche prédictives » on.
2. Make the keyboard reappear, then type a word and tap on the edge between two letters: after `tem`, a tap on the right edge of `o` types `p`.

## Driving it with axe + Argent

```bash
D=.claude/skills/verify-dictus-ios/scripts/drive.sh
$D set-default dictus.keyboard.keyTargets -bool YES     # Debug or TestFlight build: the switch acts
$D set-default dictus.autocorrectDebugLogging -bool YES # for the KEY-TARGET lines below
# Full Access, select-keyboard, tap into a text field, then type "tem" by key centre and tap
# the AZERTY top row at 0.45 key right of "o"'s centre.
```

The proof is the field's text, then the Debug log (`dictus_debug.log` in the App Group). `KEY-TARGETS on=true lang=fr reason=…:on` is an installation line: it is written when a picker is installed (a new keyboard view, or the first appearance after the switch or the language changed), and an appearance that finds the picker already installed writes nothing, although the feature still acts. Then, for each tap the model weighed, `KEY-TARGET changed plain=o typed=p prefix="tem" us=… readUs=… nodes=…` (or `same` when it kept the key under the finger). With the switch off, each appearance writes `KEY-TARGETS on=false … reason=…:off`, no `KEY-TARGET` line is ever written and the same tap types `o`. Captures: the `proofs/` branch named in the PR.

## Gotchas

- `drive.sh type` taps keycap centres, which the model never changes (the 0.25 core): only a tap placed off-centre by coordinate shows the feature.
- The measure is `tools/keyboard-bench/key_targets.sh` (wrong letters, words after autocorrect, rare words, time per tap, with and without `--spatial`): the replay runs DictusCore's `KeyTargetModel`, the keyboard's own code. Synthetic touches flatter the model, whose touch term is a Gaussian like the runs' landing noise.
- The Debug log's `us=` is a Debug build's time on whatever runs it; the budget (under 1 ms per tap on the slowest supported iPhone) is read from a device, in Instruments' `KeyPress` signposts (`keyTarget` interval) or the `us=` of a Debug device build.
- No new screen: the switch is a row of `app.settings.keyboard.experiments` (test builds only), and the keys look the same on and off. Captures are on the `proofs/` branch named in the PR.
