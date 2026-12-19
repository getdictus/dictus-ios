# Retroactive correction (#980): measurements

The next word corrects the word before it, in French, behind the Experiments switch
« Corriger le mot précédent » (off by default). Measured on 2026-12-08 on the branch
`feature/980-retroactive-correction`, iPhone 17 simulator on iOS 27.2 (my own, `swipe-980-iphone17`),
develop at `d526f3bf`.

What Apple's keyboard does, and what a keyboard extension can do, is PR #979's study (closed,
branch `docs/research-a-grave-vs-apple`); this folder holds its three probe sets, copied
unchanged: [`corpus-a-grave.tsv`](corpus-a-grave.tsv) (117 `a` / `à` sentences, 124 scored
tokens), [`corpus-fr.tsv`](corpus-fr.tsv) and [`corpus-en.tsv`](corpus-en.tsv) (10 and 26 probes).

## The rule

`ContextualHomograph.retroactiveForm` (DictusCore), with its word sets as data in
`FrenchRetroactiveWords`. At the space after the next word, and only when that space changed
nothing else:

| Pair | When | Example |
|---|---|---|
| `a` → `à` | the next word is an infinitive (291), a set-phrase head (`pied`, `cause`, `l'heure`…) or an object pronoun the auxiliary never precedes (`me`, `te`, `se`, `nous`, `vous`, `moi`, `toi`, `y`), and the words before do not prove the verb (#501's subjects, clause openers, a capitalised word) | `une machine a laver` → `à laver` |
| `à` → `a` | the keyboard wrote that `à` itself (typed `a`), and the next word is a past participle (334) or `besoin` | `… arrivé à été` → `a été` |
| `ma` → `m'a` | a masculine participle or an adverb (98) | `il ma dit` → `m'a dit` |
| `sa` → `ça` | a verb, a clitic, `a` or `est` (42); a sentence's first word too | `Sa va` → `Ça va` |
| `ou` → `où` | `est`, `habite`, `vit`… (13); a sentence's first word too | `Ou est` → `Où est` |
| `la` → `là` | `où`, `pour`, `que`, `ce`, `aujourd'hui`, `demain`… (13); a sentence's first word too | `je suis la ce soir` → `là` |
| `et` → `est` | only after `il`, `elle`, `on`, before a participle or an adjective (100) | `il et parti` → `est` |
| `son` → `sont` | only after `ils`, `elles` (90) | `ils son partis` → `sont` |

How the sets were chosen: every next word that follows the spelling it calls for at least 8 to
28 times in Tatoeba's French sentences and never follows the other spelling, Tatoeba's own
misspellings aside (read one by one), then trimmed by hand of nouns (`terre`, `titre`), of words
that also follow the verb (`peine`: `il a peine à croire`; `moitié`; `l'intérieur`: `cette tasse a
l'intérieur rouge`) and, for `et` → `est`, of adverbs: `comme ça et pas autrement` and `elle et pas
moi` were the six false positives of the first measurement. The same corpus then measures the
false positives below, so it is a tuning corpus, as for #501; the #979 probes were not read
while choosing.

English is untouched: `well be` → `we'll be` is #1104's revision (always on in Release), and
the probes below confirm it.

## Replay (#954 bench), switch off and on

`tools/keyboard-bench/run.sh` with the 2.1 defaults (`--spatial --bilingual --apple-dictionary
--capital-i --elision-letter --french-everyday --contractions`), `SWIFT_DETERMINISTIC_HASHING=1`.
The probes are typo runs on the key centres (`make_retro_corpus.py`, then `make_runs.py`):
lowercase, no accent typed, apostrophes typed. Scored with `score_retro.py --before <off> --after <on>`.

#### fr-agrave-typos

| case | scored | right before | right after | fixed | broken |
|---|---:|---:|---:|---:|---:|
| must become à / adj-à | 5 | 4 | 5 | 1 | 0 |
| must become à / cap-start | 6 | 6 | 6 | 0 | 0 |
| must become à / elision | 5 | 4 | 4 | 0 | 0 |
| must become à / name | 2 | 1 | 1 | 0 | 0 |
| must become à / noun-à | 10 | 0 | 5 | 5 | 0 |
| must become à / phrase | 12 | 10 | 10 | 0 | 0 |
| must become à / question | 5 | 5 | 5 | 0 | 0 |
| must become à / start | 9 | 8 | 8 | 0 | 0 |
| must become à / verb-à | 15 | 13 | 13 | 0 | 0 |
| must become à / y-a | 1 | 1 | 1 | 0 | 0 |
| must stay a / elision | 6 | 6 | 6 | 0 | 0 |
| must stay a / il-a | 12 | 12 | 12 | 0 | 0 |
| must stay a / name | 4 | 4 | 4 | 0 | 0 |
| must stay a / noun-a | 10 | 10 | 10 | 0 | 0 |
| must stay a / noun-à | 1 | 1 | 1 | 0 | 0 |
| must stay a / pronoun-a | 5 | 5 | 5 | 0 | 0 |
| must stay a / question | 3 | 3 | 3 | 0 | 0 |
| must stay a / relative | 7 | 7 | 7 | 0 | 0 |
| must stay a / verb-à | 1 | 1 | 1 | 0 | 0 |
| must stay a / y-a | 5 | 5 | 5 | 0 | 0 |
| **total** | 124 | 106 | 112 | **6** | **0** |

`a` tokens that must stay `a`: 54 scored, 54 right after, **0 broken**.

#### fr-retro-typos

| case | scored | right before | right after | fixed | broken |
|---|---:|---:|---:|---:|---:|
| elision: ces bon pour moi | 1 | 0 | 0 | 0 | 0 |
| elision: il ma dit non | 1 | 1 | 1 | 0 | 0 |
| elision: sa va bien | 1 | 0 | 1 | 1 | 0 |
| homograph: il ce lave | 1 | 0 | 0 | 0 | 0 |
| homograph: il et parti | 1 | 0 | 1 | 1 | 0 |
| homograph: ils son partis | 1 | 0 | 1 | 1 | 0 |
| homograph: je suis la ce soir | 1 | 0 | 1 | 1 | 0 |
| homograph: je vais a paris | 1 | 1 | 1 | 0 | 0 |
| homograph: on a gagne | 1 | 1 | 1 | 0 | 0 |
| homograph: ou est la gare | 1 | 0 | 1 | 1 | 0 |
| **total** | 10 | 3 | 8 | **5** | **0** |

#### en-retro-typos

| case | scored | right before | right after | fixed | broken |
|---|---:|---:|---:|---:|---:|
| contraction: cant wait | 1 | 1 | 1 | 0 | 0 |
| contraction: dont worry | 1 | 1 | 1 | 0 | 0 |
| contraction: hell be fine | 1 | 1 | 1 | 0 | 0 |
| contraction: id like a coffee | 1 | 1 | 1 | 0 | 0 |
| contraction: ill be there soon | 1 | 1 | 1 | 0 | 0 |
| contraction: its a good idea | 1 | 1 | 1 | 0 | 0 |
| contraction: its raining again | 1 | 1 | 1 | 0 | 0 |
| contraction: lets go now | 1 | 1 | 1 | 0 | 0 |
| contraction: shed be back soon | 1 | 0 | 0 | 0 | 0 |
| contraction: shell be back tomorrow | 1 | 1 | 1 | 0 | 0 |
| contraction: wed like to come | 1 | 1 | 1 | 0 | 0 |
| contraction: well be late | 1 | 1 | 1 | 0 | 0 |
| contraction: were going home now | 1 | 0 | 0 | 0 | 0 |
| contraction: wont you come | 1 | 1 | 1 | 0 | 0 |
| contraction: your welcome | 1 | 0 | 0 | 0 | 0 |
| homophone: better then nothing | 1 | 0 | 0 | 0 | 0 |
| homophone: i dont want to loose it | 1 | 0 | 0 | 0 | 0 |
| homophone: it was to late | 1 | 0 | 0 | 0 | 0 |
| homophone: their is a problem | 1 | 0 | 0 | 0 | 0 |
| homophone: there car is red | 1 | 0 | 0 | 0 | 0 |
| keep: hell no | 1 | 0 | 0 | 0 | 0 |
| keep: its own way | 1 | 0 | 0 | 0 | 0 |
| keep: well done | 1 | 1 | 1 | 0 | 0 |
| keep: were here yesterday | 1 | 1 | 1 | 0 | 0 |
| pronoun-i: i think so | 1 | 1 | 1 | 0 | 0 |
| typo: teh car is red | 1 | 1 | 1 | 0 | 0 |
| **total** | 26 | 16 | 16 | **0** | **0** |


#### Every scored word the change moved

| run | sentence | expected | before | after | |
|---|---|---|---|---|---|
| fr-agrave-typos | une machine à laver | `à` | `a` | `à` | fixed |
| fr-agrave-typos | la salle à manger | `à` | `a` | `à` | fixed |
| fr-agrave-typos | un fer à repasser | `à` | `a` | `à` | fixed |
| fr-agrave-typos | il reste du travail à faire | `à` | `a` | `à` | fixed |
| fr-agrave-typos | on a une maison à vendre | `à` | `a` | `à` | fixed |
| fr-agrave-typos | elle est la première à arriver | `à` | `a` | `à` | fixed |
| fr-retro-typos | sa va bien | `ça` | `sa` | `ça` | fixed |
| fr-retro-typos | ou est la gare | `où` | `ou` | `où` | fixed |
| fr-retro-typos | il et parti | `est` | `et` | `est` | fixed |
| fr-retro-typos | ils son partis | `sont` | `son` | `sont` | fixed |
| fr-retro-typos | je suis la ce soir | `là` | `la` | `là` | fixed |

## Switch off: develop, byte for byte

develop (`d526f3bf`, a scratch worktree) against this branch with the switch off, same simulator,
same flags: `commits.tsv`, `texts.tsv` and `register.tsv` are **byte-identical** on `fr`, `en`,
`en-typos`, `fr-device` and on the three probe runs. With the switch on, the same three files are
byte-identical to off on `fr`, `en`, `en-typos` and `fr-device`: none of their 470 words gives the
rule anything to do.

| run | words | wrong words (develop = off = on) | broken | miscorrected |
|---|---:|---:|---:|---:|
| fr | 152 | 0 | 0 | 0 |
| en | 157 | 2 | 0 | 2 |
| en-typos | 129 | 1 | 0 | 1 |
| fr-device | 9 | 0 | 0 | 3 |

Space bar, engine time (ms, simulator, p50 / p95): fr 0.84 / 3.88 develop, 0.77 / 3.16 off,
0.67 / 2.95 on; en 0.54 / 1.73, 0.48 / 1.77, 0.47 / 1.56. Within run-to-run noise: the rule is a
few set lookups, and only after a kept French word.

## False positives on real French (Tatoeba)

`tools/retroactive-eval/run.sh`: Tatoeba's 732,812 French sentences (downloaded 2026-12-08,
CC BY 2.0 FR), every word a rule can change typed as a fast typist types it (`a` for `a` and
`à`, `ma` for `m'a`, `ou` for `où`, `la` for `là`; `sa`, `et`, `son` as written), written as the
space bar writes it (#501's left rule decides `a`), then the next word committed.

| written in Tatoeba | typed | occurrences | fixed by the next word | broken by the next word |
|---|---|---:|---:|---:|
| `a` | `a` | 64,458 | 12 | 9 |
| `à` | `a` | 96,370 | 12,427 (12.9%) | 0 |
| `m'a` | `ma` | 5,874 | 4,291 (73.1%) | 0 |
| `ma` | `ma` | 11,607 | 0 | 2 |
| `où` | `ou` | 8,510 | 1,080 (12.7%) | 0 |
| `ou` | `ou` | 5,350 | 0 | 1 |
| `là` | `la` | 1,975 | 958 (48.5%) | 0 |
| `la` | `la` | 120,523 | 0 | 0 |
| `sa` | `sa` | 12,092 | 0 | 0 |
| `et` | `et` | 36,682 | 0 | 0 |
| `son` | `son` | 17,738 | 0 | 0 |
| all | | 381,179 | 18,768 | 12 (0.003%) |

Read one by one, 11 of the 12 "broken" are Tatoeba's own misspellings, which the rule corrects:
`Bilal allait a l'école`, `Il a été condamné a payer une amende`, `elle ma donné un journal`… The
one real false positive is a surname: `M. Ou est venu au Japon` (`Ou` after `M.`, read as a
sentence's start). **Real false-positive rate: 1 in 381,179 words.** `sa`, `et` and `son` show no
fix because Tatoeba does not misspell `ça`, `est` and `sont` that way; only their false positives
are measured.

## What Hex does

Hex (github.com/anomalyco/hex, `dev` at `61e70185`, MIT) rewrites the word before too:
`AutocorrectEngine.revision(of:before:next:field:autocorrectionType:)`
(`ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine+Context.swift`), three kinds, all from
its typing model's word pairs: English contraction groups (`contextChoice` with a next word,
which #1104 ported as `EnglishContextChoice.revision`), a bilingual contraction
(`bilingualRevision`, `AutocorrectEngine.swift:957`, `Im in`), and the partner language's accents
(`accentRevision`, `AutocorrectEngine+Accents.swift:13`, `voce esta` → `você esta`). It has no
French homograph table. Nothing of it is reused here beyond what #1104 already took: the anchor
rule (the text before the next word must still end as the last space left it) is #1104's.

## Limits

- The replay types on the key centres; real taps add their own misses, which the bench's `fr`
  and `en` runs carry (and on which the rule changed nothing).
- No host here windows its context; the anchor check and the mirror refusals are tested in
  `RetroactiveCorrectionTests`, the windowed host is the iPhone's (Physical test shortlist).
- #1104's English revision does not refuse a dormant mirror surplus (`reviseContractionBeforeCursor`
  goes through `AutocorrectCountingSite`, which checks `isSuspect` only). This PR does not
  change it, so that switch-off stays develop's; worth its own issue.
