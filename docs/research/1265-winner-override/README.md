# #1265: why `je trouce` gave `trouvé`

Measured 2026-12-15 on an iPhone 17 simulator, iOS 26.5, the bench and the model re-measured
2026-12-16 after review. "develop" is `6a6402a3`; line
numbers are that commit's. The four phrases and their taps come from the device journal
attached to #1265 (words 25, 104, 160 and 200).

## Result

- **Cause:** two rules chose between `trouve` and `trouvé` on how frequent each spelling is,
  which the trie's ranking had already counted. Both are on develop.
- **The local model (#1012) is not the cause.** On the same build and the same French keyboard,
  off or on, the four phrases come out the same.
- **Apple's keyboard writes `trouve`, `trouve`, `marche`, `trouve`** for the same taps.
- **The trie's fix holds only after a subject pronoun.** Made everywhere, it also took the
  accent off participles nothing announces (`chapitre intitulé`, `été trouvé`): 25 losses
  against 33 gains on a draw of such words. After `je`, `tu`, `il`, `qui`, `se`… it loses none.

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

#1012 (`7c09bc68`) was merged into develop (`6a6402a3`) locally, and the bench run `fr-1265`
replayed on that one build, French keyboard alone in every row (the bench asks the model on the
monolingual keyboard only), with the 2.1 defaults but the bilingual check. Only the model's
switch changes between the first three rows. Model: Qwen2.5-0.5B.

| replay, same build | `Je troice` | `Je rrouce` | `que lqeche` | `je trouce` |
|---|---|---|---|---|
| model off | trouvé | trouvé | marché | trouvé |
| model on, shipped weight (0.01), no time limit | trouvé | trouvé | marché | trouvé |
| model on, shipped weight, 15 ms budget | trouvé | trouvé | marché | trouvé |
| model on, weight 0.015 | trouve | trouve | marché | trouve |
| model on, weight 0.05 | trouve | trouve | marché | trouve |

Off and on with the shipped weight, the run's 70 words are identical (2026-12-16; the weight
rows are from 2026-12-15, on the same merge and keyboard). The model leans the right way, too
weakly to change the word, and no weight tried changes `que lqeche`. So this issue gives no
reason to hold #1012 back.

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

- **Trie:** after a subject pronoun, or a pronoun between the subject and its verb (`je`, `tu`,
  `il`, `elle`, `on`, `nous`, `vous`, `ils`, `elles`, `qui`, `ne`, `me`, `te`, `se`, `lui`:
  `ParticipleContext.verbTriggers`), spellings of the same letters count as one among close
  readings. The first ranked is written, unless the previous word or the word pairs prefer
  another. Anywhere else the more frequent stays, as on develop. Not `le`, `la`, `les`, `leur`
  (also determiners) nor `que` (a subject follows it).
- **Decoder:** when the model has no pair for the word it read, it takes the accents of the trie's
  first ranked spelling of those letters, and the accent pass then runs on the result.
- The accents a sentence calls for still come from the accent pass (#994): `j'ai trouce` gives
  `trouvé`.

## Bench

`tools/keyboard-bench`, 2.1 defaults (`--spatial --bilingual --apple-dictionary --capital-i
--elision-letter --french-everyday --contractions`), develop (`6a6402a3`) against this branch,
the same taps. A word counts right when what is written is the intended word. After develop
was merged in (`7e46a939`, with #1012's model, off by default), the same runs against that
develop give the same table, word for word.

| run | words | right | gained | lost |
|---|---|---|---|---|
| fr-1265 | 70 | 56 → **65** | 9 | 0 |
| fr-learned | 57 | 51 → 52 | 1 (`ne compile`) | 0 |
| 1,500 French word pairs, one slip each | 3,000 | 2,777 → 2,780 | 3 | 0 |
| 1,500 word pairs whose second word has two spellings, one slip each | 3,000 | 2,540 → 2,557 | 17 | 0 |
| fr, fr-slang, fr-1016, fr-1109, fr-1110-typos, fr-elision-typos, fr-agrave-typos, fr-retro-typos, fr-device, fr-1261, corpus-rare | 1,871 | no word changes | | |
| en, es, de and their typo runs, en-learned, en-1110-typos, en-retro-typos, en-its, corpus-rare en | 1,101 | no word changes | | |

The two draws of word pairs come from the spatial decoder's own French pairs (`fr.hextm`),
seed `1265`: each second word typed without its accents, with one letter slipped to the key
beside it on the AZERTY row, on the key centres. The second draw keeps only pairs whose second
word has another spelling of the same letters (`trouve`, `trouvé`), where the rule acts. Its
generator and every word that changed are on the branch
[`proofs/1267`](https://github.com/getdictus/dictus-ios/tree/proofs/1267/docs/agents/evidence/1267/bench-review).

**The first version** applied the trie's rule after any word. On the second draw it gained 33
words and lost 25: participles and adjectives nothing before them announces to the accent pass,
after a noun (`budget consacré`, `chapitre intitulé`), an adverb (`simplement oublié`), `fut` or
`été` (`été provoqué`; `été` is not a trigger of the accent pass, being also the noun). The
16 gains it gave up by keeping to pronouns were after a determiner, a noun, `le` or `et`
(`nouvelle couche`, `le frappe`, `et organise`): there a verb and a participle are both
French, and the same draw lost more participles than it gained verbs. `fr-1265` sentences 28 to 32 (`été réalisé`, `été trouvé`, `chapitre
intitulé`, `droits attachés`, `non autorisé`, typed with a slip) now hold the five the first
version lost; of the 69 slips one key away on those five words, develop writes 57 right, and
so does this branch.

Time per space on the first draw, p50 / p95: 2.52 / 5.30 ms on develop, 2.37 / 4.95 on the
branch, measured while other builds ran on the machine: no cost shows.
