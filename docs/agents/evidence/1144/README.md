# #1144 evidence (PR #1146). Not merged.

Branch measured: `fix/1144-english-no-french-partner` at `90106563` (bench reports print develop's sha `4e29e82f` because they ran on the uncommitted tree of that same code); develop `4e29e82f` in a scratch worktree.

## Simulator (iPhone 17, iOS 26.5, slimmed, Debug build of the branch)

Fresh install, App Group `dictus.language = en`, `dictus.spokenLanguage = en`, `dictus.hasCompletedOnboarding = YES`, bilingual switch and partner never written, `keyboardLayoutsByLanguage = {}`. Device keyboards: Dictus, English (US), Emoji. A throwaway XCUITest runner (`runner/TypeTests.swift`, host app from `proofs/1143`'s `applerunner`) types `tbh idk ngl brb he texted me ` key by key on the Dictus keyboard (Full Access not granted: the Settings keyboard page renders blank on the slimmed device).

- `simulator/english-only.png`, `english-only.txt`: `Tbh idk ngl brb he texted me`. Nothing replaced.
- `simulator/partner-french.png`, `partner-french.txt`: same install after `dictus.keyboard.partnerLanguage = fr` (what the switch stores): `Tu ici nul ben hé textes me`. The check runs in this environment.
- `simulator/runner-lines.txt`: the runner's own lines.

## Bench (`bench/bench.sh`, iPhone 17 simulator, iOS 26.5, Release flags)

- `dev-C` develop `--bilingual` (= proofs/1143 `develop-release`, byte-identical), `dev-mono` develop without (= C′).
- `br-default` branch `--bilingual` (fresh install, English only; = `dev-mono` byte-identical), `br-typesfr` branch `--bilingual --types-french` (= `dev-C` byte-identical).
- `r1-*`: round 1's 58 sentences (44 → 53). `fr-*`: French control, texts and commits byte-identical. `t-*`: timing replays.
- `tables.md`, `scores.json`: `score2.py` / `render2.py` from proofs/1143.
