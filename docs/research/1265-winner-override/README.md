# #1265: why `je trouce` gave `trouvé`

Measured 2026-12-15 on an iPhone 17 simulator, iOS 26.5. "develop" is `6a6402a3`; line
numbers are that commit's. The four phrases and their taps come from the device journal
attached to #1265 (words 25, 104, 160 and 200).

## Result

- **Cause:** two rules chose between `trouve` and `trouvé` on how frequent each spelling is,
  which the trie's ranking had already counted. Both are on develop.
- **The local model (#1012) is not the cause.** Off or on, the four phrases come out the same.
- **Apple's keyboard writes `trouve`, `trouve`, `marche`, `trouve`** for the same taps.
- **No rule for subject pronouns is needed.** With both causes fixed, `je`, `il`, `elle` and
  `on` before `trouce` give `trouve`, as Apple's does.

## What overrode `ranked[0]`

| phrase | typed | cheapest (cost) | written | by |
|---|---|---|---|---|
| Je | `troice` | trouve (0.80) | trouvé (0.95) | trie |
| Je | `rrouce` | trouve (0.80) | trouvé (0.95) | trie |
| je | `trouce` | trouve (0.40) | trouvé (0.55) | trie |
| que | `lqeche` | marche (1.21) | marché (1.36) | spatial decoder |

**(a) The trie's branch.** `CorrectionRanking.decide` ranks the candidates by frequency and
cost, then picks among the close ones (within 0.25 of cost and 0.12 of score) with
`isBetterPick` (`CorrectionRanking.swift:134`). With no context, that pick is the more
frequent word (`:166`). `trouvé` is 1.1 times as frequent as `trouve` in the trie (45,035
against 44,534, on a log scale), so it won, and the 0.15 its accent costs no longer counted.
The rule is meant for two different words that are equally easy to mistype (`zrreve`:
`arrive` or `arrête`). Here the two are the same letters.

**(b) The spatial decoder's branch.** The trie keeps `lqeche` as typed, because `marche` costs
1.21 and a French correction that costs 1.2 or more is only offered (#1078). The decoder then
reads the taps as `march` + e. It charges 1.0 for an accent (`SpatialDecoder.swift:56`) and
weighs the word model by 1.25 (`:30`). The model has no pair `que marche` or `que marché`, so
what is left is each word's frequency in books: 9.5 nats for `marche`, 8.5 for `marché`. That
difference is worth 1.25, more than the accent's 1.0, so `marché` won
(`SpatialCorrection.swift:159` returns it without asking the trie).

Not involved: the bigram rerank, the accent pass (`trouve` after `je` is left alone) and the
local model.

## The local model, off and on

#1012 (`7c09bc68`) was merged into develop locally and the bench run `fr-1265` (28 phrases)
replayed with its model, Qwen2.5-0.5B.

| replay | `Je troice` | `Je rrouce` | `que lqeche` | `je trouce` |
|---|---|---|---|---|
| develop, no model | trouvé | trouvé | marché | trouvé |
| model on, shipped weight (0.01), no time limit | trouvé | trouvé | marché | trouvé |
| model on, shipped weight, 15 ms budget | trouvé | trouvé | marché | trouvé |
| model on, weight 0.015 | trouve | trouve | marché | trouve |
| model on, weight 0.05 | trouve | trouve | marché | trouve |

With the shipped weight, all 28 phrases are identical to develop. The model leans the right way,
too weakly to change the word, and no weight tried changes `que lqeche`. So this issue gives no
reason to hold #1012 back.

Limit: the bench replays the model on the French keyboard alone; the develop column is the
bilingual keyboard, the default since 2.1.

## Apple's choice

Apple's French keyboard in Reminders, each key tapped, the title read back. Out of the box it
does not correct French on the simulator: `install-apple-french-sim.sh` from #979 installs its
French model (the February 2026 build). Control: `tres prendrr ` gives `Très prendre`. All 19
phrases are in [`apple.tsv`](apple.tsv).

| phrase | Apple, the iPhone's taps | Apple, key centres | Dictus before | Dictus after |
|---|---|---|---|---|
| `je troice` | trouve | trouve | trouvé | trouve |
| `je rrouce` | trouve | trouve | trouvé | trouve |
| `je trouce` | trouve | trouve | trouvé | trouve |
| `que lqeche` | marche | l'arche | marché | marche |

The Dictus columns use the iPhone's taps. On the key centres, Dictus keeps `lqeche` as typed,
before and after.

After a subject pronoun Apple writes the conjugated verb: `je`, `tu`, `il`, `elle`, `on` +
`trouce` all give `trouve`. After an auxiliary it is not reliable: `on a trouce` gives `trouvé`,
`il a trouce` and `elle est trouce` give `trouve`. Dictus gives `trouvé` in all three.

**Left as is:** `le mqrche` and `au mqrche` give `marche` in Dictus, before and after, where Apple
writes `marché`. The trie's own ranking puts `marche` first there, so nothing overrides it.

## The fix

- **Trie:** among close readings, spellings of the same letters count as one. The first ranked is
  written, unless the previous word or the word pairs prefer another.
- **Decoder:** when the model has no pair for the word it read, it takes the accents of the trie's
  first ranked spelling of those letters, and the accent pass then runs on the result.
- The accents a sentence calls for still come from the accent pass (#994): `j'ai trouce` gives
  `trouvé`.

## Bench

`tools/keyboard-bench`, 2.1 defaults (`--spatial --bilingual --apple-dictionary --capital-i
--elision-letter --french-everyday --contractions`).

| run | words | fixed | miscorrected | broken |
|---|---|---|---|---|
| fr-1265 (new) | 60 | 14 → **23** | 13 → **4** | 0 → 0 |
| fr-learned | 54 | 6 → 7 | 4 → 3 | 0 → 0 |
| fr, fr-slang, fr-1016, fr-1109, fr-1110, fr-elision, fr-agrave, fr-retro, fr-device, fr-1261, corpus-rare | 2,048 | no word changes | | |
| two held-out French draws | 5,161 | no word changes | | |
| en, es, de and their typo runs, en-learned | 862 | no word changes | | |

**The cost.** A harder run was drawn to look for losses: 1,500 word pairs from the decoder's own
French pairs, each second word with one slip to a neighbouring key. Fixed 1,327 → 1,341,
miscorrected 192 → 178. Inside that, 19 words are gained and **5 are lost**, all participles or
adjectives whose accent nothing before them calls for in our rules: `été réalisé`, `été trouvé`,
`chapitre intitulé`, `droits attachés`, `non autorisé`, typed with a slip. `été` is not a
trigger of the accent pass, because it is also the noun (summer).

Time per space on that run, p50 / p95: 1.46 / 2.63 ms before, 1.46 / 2.70 after.
