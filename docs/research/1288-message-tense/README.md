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

Two runs per input over the 13 other languages of `summary-i18n.json`: 51 of 52 accepted on
develop (one Dutch refusal), 52 of 52 with D. Their tenses were not read.

## What this does not show

- **The defect was never reproduced on the Mac.** Develop changes no tense either, here or in
  36 more runs over six rougher shapes. These figures show that the new rule costs nothing
  overall; only an iPhone can show that it repairs the tester's case.
- D leaves T1's stutter in more often than develop (8 of 20 against 5 of 30) and T6's two
  stutters less often (20 of 40 against 45 of 60). Samples this small do not separate that
  from noise.
- D closes more blocks with a period than develop (40 % against 33 %; develop's own rounds
  ran from 29 % to 37 %).

## Re-run

```sh
cd DictusCore
swift run polish-harness show ../docs/research/1288-message-tense/corpus-tense.json --mode message --runs 10 > /tmp/tense.txt
python3 ../docs/research/1288-message-tense/score.py /tmp/tense.txt
```

`scores.txt` is the scorer's output for every arm. `runs/` holds the raw captures of develop
and of the arm that ships.
