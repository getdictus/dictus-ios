# Message keeps verb tenses and moods (#1288)

Measured 2026-12-17 with `polish-harness`, macOS 27.0 (26A428), on develop `1e158f33`.

A beta tester's French dictation about a car trip mixed passé composé, présent and futur
proche, and Message returned its past verbs in the present. Every text in
`corpus-tense.json` is invented: T1 has the same shape as that dictation, none of its words.
The other half of the corpus is `docs/research/572-message/corpus.json`, unchanged.

## What was run

Ten fixtures (4 from #572, 6 here), 10 runs each per round. Only the start of rule 4 changes
between arms; each wording is a file in `arms/`. Each arm was compiled in, so every language
kept its own examples.

| Arm | Outputs | Tenses changed | Due cuts left in | Of which T1's stutter | Blocks closed by a period |
|---|---|---|---|---|---|
| 0, develop | 300 | 0 | 228 of 450 (51 %) | 5 of 30 | 482 of 1457 (33 %) |
| A, full list | 200 | 0 | 164 of 300 (55 %) | 12 of 20 | 337 of 958 (35 %) |
| B, short | 100 | 0 | 85 of 150 (57 %) | 8 of 10 | 182 of 487 (37 %) |
| C, tense sentence last | 100 | 0 | 78 of 150 (52 %) | 6 of 10 | 177 of 470 (38 %) |
| **D, after the cuts (ships)** | **200** | **0** | **147 of 300 (49 %)** | **8 of 20** | **372 of 933 (40 %)** |
| E, "every verb you keep" | 100 | 0 | 74 of 150 (49 %) | 5 of 10 | 168 of 481 (35 %) |
| F, D without the list | 100 | 0 | 77 of 150 (51 %) | 6 of 10 | 188 of 466 (40 %) |

In every arm: 0 guardrail refusals, 0 restored `ne`, 0 tu/vous switch. B dropped the clause
"je voulais vous dire que" 6 times; D replaced "après" with "ensuite" once.

### The due cuts, by kind

"Due cuts" adds up three different things, so here they are apart, for develop and D:

| Left in | Before (develop) | After (D) |
|---|---|---|
| Hesitations ("euh", "uh") | 18 of 150 (12 %) | 8 of 100 (8 %) |
| Repeats and stutters | 120 of 210 (57 %) | 79 of 140 (56 %) |
| Self-corrections | 90 of 90 | 60 of 60 |
| All | 228 of 450 (51 %) | 147 of 300 (49 %) |

Neither rule ever removed a self-correction here, and repeats did not move. The small
difference in the total is mostly hesitations, all of them T6's.

### One lost duration

T5 says "on a attendu, on a attendu une demi-heure". **D lost "une demi-heure" in 1 of 20
outputs** (`runs/D-after-cuts-r1-tense.txt`, T5, run 2): it kept the first half of the repeat and
dropped the half that carried the fact. Develop lost it in 0 of 30. The cut count reads that
output as a repeat cleaned up, so `score.py` now checks durations, hours, days and dates
separately (`lost times`), on every input that mentions one:

| Captures | Before (develop) | After (D) |
|---|---|---|
| The French and English inputs | 0 lost of 810 | 1 lost of 540 |
| The 13 other languages | 0 lost of 154 | 0 lost of 156 |

The other arms lost nothing else: C and F each dropped the same half-hour once in 10. The old
rule can do it too: on an earlier probe with nearly the same sentence, develop dropped it in
1 of 6 (`runs/0-develop-probe.txt`, P2, run 1). These counts are too small to say whether the
new rule makes it more frequent.

### Other languages

Two runs per input over the 13 other languages of `summary-i18n.json`: 51 of 52 accepted on
develop (one Dutch refusal), 52 of 52 with D. Their tenses were not read.

## What this does not show

- **The defect was never reproduced on the Mac.** Develop changes no tense either, here or in
  36 more runs over six rougher shapes. These figures show that the new rule costs nothing
  on tenses, register or the cuts overall; only an iPhone can show that it repairs the tester's case.
- D leaves T1's stutter in more often than develop (8 of 20 against 5 of 30) and T6's "on
  va, on va reprendre" less often (12 of 20 against 27 of 30). T6's other stutter, "on a on a
  quitté", was always removed, so T6's stutters total 12 of 40 against 27 of 60. Its "euh" is
  counted apart: 8 of 20 against 18 of 30. Samples this small do not separate that from noise.
- D closes more blocks with a period than develop (40 % against 33 %; develop's own rounds
  ran from 29 % to 37 %).

## Re-run

```sh
cd DictusCore
swift run polish-harness show ../docs/research/1288-message-tense/corpus-tense.json --mode message --runs 10 > /tmp/tense.txt
python3 ../docs/research/1288-message-tense/score.py /tmp/tense.txt
python3 ../docs/research/1288-message-tense/score.py --times /tmp/tense.txt   # lost times only
```

`scores.txt` is the scorer's output for every arm. `runs/` holds the raw captures of develop
and of the arm that ships.
