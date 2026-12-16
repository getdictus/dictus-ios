# PR #1267 review: the bench, develop against the branch

2026-12-16, iPhone 17 simulator (iOS 26.5), `tools/keyboard-bench/run.sh` with the 2.1 defaults
(`--spatial --bilingual --apple-dictionary --capital-i --elision-letter --french-everyday
--contractions`). develop is `6a6402a3`; the first version of the PR is `13c1a945`; this
version is `e6d90622` (the rule after a subject pronoun only).

## The two draws

`make_pairs.py` (reads `DictusKeyboard/Resources/fr.hextm` with `hextm.py`) draws 1,500 French
word pairs from the spatial decoder's own pairs, seed `1265`, and types each second word without
its accents, with one letter slipped to the key beside it on the AZERTY row. `make_runs.py` turns
the `.keys` into taps on the key centres (a `-typos` run).

```
python3 -I make_pairs.py <repo>/DictusKeyboard/Resources/fr.hextm corpus fr-pairs-typos 1500 1265 all
python3 -I make_pairs.py <repo>/DictusKeyboard/Resources/fr.hextm corpus fr-same-typos 1500 1265 same-letters
python3 -I <repo>/tools/keyboard-bench/make_runs.py --corpus corpus --out runs --langs fr-pairs-typos,fr-same-typos
```

- `fr-pairs-typos`: any pair (both words a-z once folded, the second of 3 letters or more).
- `fr-same-typos`: only pairs whose second word has another spelling of the same letters in the
  model (`trouve`, `trouvé`), where the rule acts.

## Files

- `first-version-vs-develop.txt`: `13c1a945` against develop on fr-1265 (28 sentences then) and
  the two draws. fr-same-typos: 33 gained, **25 lost**.
- `this-version-vs-develop.txt`: `e6d90622` against develop on every run replayed (fr, en, es, de,
  the typo and learned runs, fr-1265 with its 33 sentences, the two draws): 30 words change, all
  gained, none lost. `-corpus-rare.txt`: the same on corpus-rare, no change.
- `five-participles-69-slips.txt`: `été réalisé`, `été trouvé`, `chapitre intitulé`, `droits
  attachés`, `non autorisé`, every slip one key away (69); develop and this version write the
  same 57 right.
- `all-base-commits.tsv`, `all-head-commits.tsv`: the replays behind `this-version-vs-develop.txt`.
- `model-off-commits.tsv`, `model-on-commits.tsv`, `model-on15-commits.tsv`: fr-1265 on one build,
  develop + #1012 (`7c09bc68`) merged locally, French keyboard alone, the 2.1 defaults but the
  bilingual check; the model off, on with its shipped weight, and on with a 15 ms budget. The 70
  words are identical.
- `diff.py`: compares two `commits.tsv`, word by word.

## After the merge of develop

`after-merge-vs-develop-7e46a939.txt`: the branch after merging develop (`1f256554`) against
develop `7e46a939`, every run above: the same 30 gains, no loss, no other word changes. The
five participles of fr-1265 (sentences 28-32) keep their accent. `after-merge-base-commits.tsv`
and `after-merge-head-commits.tsv` are the replays behind it.
