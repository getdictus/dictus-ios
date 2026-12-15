# #1261: rare verb forms below Lexique's cut, study

French autocorrect, space bar. Typed right, `visualises` and `visualisez` became
`visualisée`, and `visualisee` (typed without its accent) became `visualises`
([#1261](https://github.com/getdictus/dictus-ios/issues/1261)). This study reproduces the
three cases, sizes the problem, and compares the two fixes the issue names.

Everything below was measured on develop `5815fd5e` with the keyboard bench (#954) on an
iOS 27.2 simulator (iPhone 17), 2026-12-15, with the 2.1 defaults of #1137:
`--spatial --bilingual --apple-dictionary --capital-i --elision-letter --french-everyday --contractions`.

## Summary

- **Cases 1 and 2** are the issue's probable cause, confirmed. The trie knows
  `visualisée` and `visualisées` (#1016's `fr_trie_only_words.json`) and no other form of
  the verb. `visualisez` is an unknown word, `visualisée` is its only candidate, and
  `CorrectionRanking` writes a lone candidate whatever its score.
- **Case 3** is a second cause: the spatial decoder. The accent pass does write
  `visualisée`, but `visualisee` is an unknown word to the decoder. A tap a little off
  the key centre then reads as a commoner sibling in its word-pair model. In the bench,
  a tap 0.2 key toward r gave `visualiser`, and one 0.4 key toward z gave `visualisez`.
  The bench's taps never gave the issue's exact `visualises`. Neither data fix changes
  this: `visualisee` stays a non-word.
- **Size:** 4,564 verbs have a form in `fr_trie_only_words.json`. 2,617 of them miss
  accent-free forms in the trie: 17,349 forms, of which 4,222 end in -e, -es, -ez or -er.
  Typed right, develop changes **3,116** of those 4,222 forms. 573 go to a #1016 form, the
  rest to other words.
- **Recommendation: option (a′) plus a decoder rule.** (a′) is option (a) (the sibling
  forms, at their Lexique count) plus the regular -er endings Lexique does not attest
  (`temporises`, `squattes`, `verbalisées`). The rule: a word the trie only puts accents
  back on counts as known to the decoder. Together, on every run but the study's two:
  **0 word changed for the worse**, 10 fixed in `fr-1016`. On the verb runs, 51 of the
  53 broken words of `fr-1261` are fixed. In `fr-1261-plain`, 3,032 of develop's 3,116
  broken forms are kept, and **8 forms develop kept now change** (`uses` → `usés`,
  `rebaptise` → `rebaptisé`). Each is a word now, but so is an accented sibling at least
  ten times as frequent, which #994's accent rule prefers when there is no context
  (section 2). Trie +232 KB (+33 %), no slower.
- Option (b) (every Lexique form, no suggestion weight) also protects rare nouns
  (`kiwi`, `quiz`, `gnou`), but it changes one word for the worse in Pierre's sessions
  (and fixes another). It also removes learned words that Lexique has from the user
  dictionary, slows typing on rare words, and grows the trie by 73 %. See
  [Option (b)](#option-b).

## 1. The three cases on develop

`fr-1261` types each form after a short context, every tap on its key's centre
(section 3). Decision log lines from the DEBUG replay
([`out/develop-decisions.md`](out/develop-decisions.md), corpus text only):

```
TJ WORD #6 typed="visualisez" prev="Vous" final="visualisée" outcome=autocorrected by=space branch=trie
TJ WHY #6 TRIE-CANDIDATES word="visualisez" winner="visualisée" ranked=["visualisée"(cost=0.55 freq=4834 ctx=0), "visualisées"(cost=1.41 freq=3050 ctx=0)]
TJ WORD #4 typed="visualises" prev="Tu" final="visualisée" outcome=autocorrected by=space branch=trie
TJ WHY #4 TRIE-CANDIDATES word="visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WORD #18 typed="visualisé" prev="a" final="visualisée" outcome=autocorrected by=space branch=trie
```

`visualisée` scores `4834/65535 - 0.35 × 0.55 = -0.12`, below `plausibleScore` (0.15).
But that bar only applies among close readings. With no runner-up that close, the best
candidate is written whatever its score (`CorrectionRanking.decide`). Even `visualisé`,
typed *with* its accent, becomes `visualisée`: the trie lacks it too, because its
accent-free spelling `visualise` is a Lexique word, which #1016's rule excludes.

The same gap opens a second door: when the French trie keeps the word as too unsure,
the bilingual check asks English (`bilingual.otherFixes`). `temporise` → `emporis`,
`intensifie` → `intensified`, `verbalise` → `herbalife`.

**Case 3** is not reproduced on key centres: `visualisee` → `visualisée` there. With the
bench's touch model (`make_runs.py`, 20 passes of 7 sentences), 14 of 81 `visualisee` came
out as another form of the verb:

```
TJ WORD #64 typed="visualisee" prev="est" final="visualiser" outcome=autocorrected by=space branch=accent,spatial
TJ WHY #64 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #64 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="est"
```

The accent pass restores `visualisée`; then `SpatialCorrection.correct`, told the word
is unknown (`isKnown: false`, its smaller margin), weighs `visualisée` against its own
reading on the taps and keeps `visualiser`, one key away and far commoner in Google
Books. Sweeping the last e alone (every other tap on its centre):

| last e, x offset (key widths) | -0.5 | -0.4 | -0.3 … 0.1 | 0.2 | 0.3 | 0.4 |
|---|---|---|---|---|---|---|
| written | visualisez | visualisez | **visualisée** | visualiser | visualiser | visualiser |

Only a tap within about 0.25 key of the centre keeps the accent. The issue's
`visualises` did not come out of any tap tried. It needs the s, a row below, which the
sweep does not reach. On the device, Adaptive touch moves the key centres the decoder
reads with (#1014), which the bench does not replay. Same branch, same cause: a device
journal of the case would settle the exact word.

## 2. Size of the problem

[`lexique_forms.py`](lexique_forms.py) on Lexique 3.83 and the two files the trie is built
from:

| | count |
|---|---:|
| trie words (develop) | 67,808 |
| forms in `fr_trie_only_words.json` | 28,179 |
| … of which verb forms | 18,029 |
| verb lemmas with a form in that file | 4,564 |
| … with an accent-free form the trie lacks | **2,617** |
| accent-free forms the trie lacks, those verbs | 17,349 |
| … ending in -e, -es, -ez or -er | 4,222 (791 -e, 451 -es, 1,215 -ez, 676 -iez, 1,089 -er) |

`fr-1261-plain` types those 4,222 forms, right, ten to a line
([`out/plain-summary.md`](out/plain-summary.md)):

| keyboard | kept | broken | → a #1016 form | → a top-40,000 word | → an accented sibling | split | other (English, decoder) |
|---|---:|---:|---:|---:|---:|---:|---:|
| develop | 1,106 | **3,116** | 573 | 1,450 | 208 | 160 | 725 |
| (a) + rule | 4,130 | 92 | 0 | 0 | 92 | 0 | 0 |
| (a′) + rule | 4,130 | 92 | 0 | 0 | 92 | 0 | 0 |
| (b) + rule | 4,197 | 25 | 0 | 12 | 1 | 0 | 12 |

So #1016 is the direct cause of 573 of them; the other 2,543 were broken before it, by
the same gap: the form is below the cut. The 92 left with (a) and (a′) all come from
#994's accent rule. The form is now a word, but an accented sibling at least ten times
as frequent wins (`lies` → `liés`, `mure` → `mûre`). Typed alone, with no context to
say otherwise, that is the rule's intended reading.

84 of the 92 were broken on develop too. The other **8 are new**: develop kept them, and
(a) and (a′) change them ([`out/compare.md`](out/compare.md), the `-` lines):

- `uses` → `usés` and `replies` → `repliés`. The sibling was already a top-40,000 word.
  The typed form now has a count of its own (13 and 5), and the sibling is more than ten
  times that.
- `rebaptise`, `vitrifie`, `cloisonne`, `entrecoupe`, `filoutes`, `effarouches` → -é /
  -és. Here (a) itself adds the sibling: it is a Lexique form whose accent-free spelling
  is a Lexique word, which #1016's rule left out.

The same taps can be meant as the accented sibling. Then develop left the accent out,
and (a′) is right. On every other run, no word moved this way. Keeping the last six as
typed would mean leaving out their -é siblings. That brings back the issue's own case:
`visualisé`, typed with its accent, became `visualisée`.

## 3. Rare verbs, form by form

`fr-1261` ([`make_run.py`](make_run.py), [`corpus/fr-1261.txt`](corpus/fr-1261.txt)): 13
rare -er verbs below the cut, plus `décaler` (#1016's `decalee`) and `utiliser` (common,
control). Each form follows a short context **invented for this study** (`je _`, `tu _`,
`vous _`, `il faut _`, `elle est _`, `elles sont _`, `il a _`; `je` before a vowel is
typed unelided, which this run does not measure). -ee and -ees are typed without the
accent; -é with the AZERTY accent key. Every tap on its key's centre.

**Apple's French keyboard does not autocorrect on the simulator.** The iOS 27.2 runtime
ships an empty French language bundle (`LinguisticData/RequiredAssets_fr.bundle`, 4 KB,
against 98 MB for English), as `docs/keyboard-measurement.md` already records.
Typed on it anyway, in Reminders with `tools/keyboard-bench/sim_replay.py --keyboard apple`
([`out/apple-fr-simulator.tsv`](out/apple-fr-simulator.tsv)), eleven of the run's
sentences come out as typed, capital letter aside: `Tu visualises`, `Vous visualisez`,
`Elle est visualisee`, `Visualisee`. Two typos added as controls stay too: `contebt`,
`bonjoir`. Apple's keyboard changes nothing, right or wrong, so the simulator cannot
give its column. It is in the fix PR's manual list, on a phone. (The replay script
looks for an English `space` label; this run used a copy that also reads `espace`.)

Bold: not what was meant ([`out/verb-table.md`](out/verb-table.md)).

Each cell: develop / a′ / b.

| verb | e | es | ez | er | ee → ée | ees → ées | é (accent key) |
|---|---|---|---|---|---|---|---|
| visualiser | **visualisée** / visualise / visualise | **visualisée** / visualises / visualises | **visualisée** / visualisez / visualisez | **visualisée** / visualiser / visualiser | visualisée / visualisée / visualisée | visualisées / visualisées / visualisées | **visualisée** / visualisé / visualisé |
| facturer | facture / facture / facture | factures / factures / factures | **factures** / facturez / facturez | facturer / facturer / facturer | facturée / facturée / facturée | facturées / facturées / facturées | **facture** / facturé / facturé |
| temporiser | **emporis** / temporise / temporise | **temporisée** / temporises / **temporisée** | **temporisée** / temporisez / temporisez | **temporisée** / temporiser / temporiser | temporisée / temporisée / temporisée | **temporisée** / temporisées / **temporisée** | **emporis** / temporisé / temporisé |
| colorier | **colorié** / colorie / **colorié** | **coloriés** / **coloriés** / **coloriés** | coloriez / coloriez / coloriez | **coloriée** / colorier / colorier | coloriée / coloriée / coloriée | coloriées / coloriées / coloriées | colorié / colorié / colorié |
| intensifier | **intensified** / intensifie / intensifie | **intensifiée** / intensifies / **intensifiée** | **intensifiée** / intensifiez / intensifiez | **intensifiée** / intensifier / intensifier | intensifiée / intensifiée / intensifiée | intensifiées / intensifiées / intensifiées | **intensified** / intensifié / intensifié |
| accaparer | accapare / accapare / accapare | **accaparés** / accapares / **accaparés** | accaparez / accaparez / accaparez | **accaparée** / accaparer / accaparer | accaparée / accaparée / accaparée | accaparées / accaparées / accaparées | accaparé / accaparé / accaparé |
| verbaliser | **herbalife** / verbalise / verbalise | **ver valises** / verbalises / **ver alises** | **verbalisée** / verbalisez / verbalisez | **verbalisée** / verbaliser / verbaliser | verbalisée / verbalisée / verbalisée | **verbalisée** / verbalisées / **verbalisée** | **verbalisée** / verbalisé / verbalisé |
| sanctionner | **sanctionnée** / sanctionne / sanctionne | **sanctionnés** / sanctionnes / **sanctionnés** | **sanctionnée** / sanctionnez / sanctionnez | **sanctionnée** / sanctionner / sanctionner | sanctionnée / sanctionnée / sanctionnée | sanctionnées / sanctionnées / sanctionnées | **sanctionnée** / sanctionné / sanctionné |
| raccorder | **accords** / raccorde / raccorde | **raccordés** / raccordes / **raccordés** | **accordez** / raccordez / raccordez | **accorder** / raccorder / raccorder | raccordée / raccordée / raccordée | raccordées / raccordées / raccordées | raccordé / raccordé / raccordé |
| squatter | squatte / squatte / squatte | **squattés** / squattes / **squattés** | **squares** / squattez / squattez | **quarter** / squatter / squatter | squattée / squattée / squattée | squattées / squattées / squattées | squatté / squatté / squatté |
| authentifier | authentifie / authentifie / authentifie | **authentifiés** / authentifies / **authentifiés** | authentifiez / authentifiez / authentifiez | **authentifiée** / authentifier / authentifier | authentifiée / authentifiée / authentifiée | authentifiées / authentifiées / authentifiées | authentifié / authentifié / authentifié |
| chouchouter | **choucroute** / chouchoute / chouchoute | **chouchoutée** / chouchoutes / chouchoutes | **chouchoutée** / chouchoutez / chouchoutez | **chouchoutée** / chouchouter / chouchouter | chouchoutée / chouchoutée / chouchoutée | **chouchoutée** / chouchoutées / **chouchoutée** | **choucroute** / chouchouté / chouchouté |
| superposer | **superposés** / superpose / superpose | **superposés** / **superposés** / **superposés** | **superposés** / superposez / superposez | **superposés** / superposer / superposer | superposée / superposée / superposée | superposées / superposées / superposées | **superposés** / superposé / superposé |
| décaler | **décalé** / **décalé** / **décalé** | **décalés** / **décalés** / **décalés** | décalez / décalez / décalez | décaler / décaler / décaler | décalée / décalée / décalée | décalées / décalées / décalées | décalé / décalé / décalé |
| utiliser | utilise / utilise / utilise | utilises / utilises / utilises | utilisez / utilisez / utilisez | utiliser / utiliser / utiliser | utilisée / utilisée / utilisée | utilisées / utilisées / utilisées | utilisé / utilisé / utilisé |

The issue's words alone, at a sentence start:

| typed | develop | a′ | b |
|---|---|---|---|
| `visualises` (meant `visualises`) | **Visualisée** | Visualises | Visualises |
| `visualisez` (meant `visualisez`) | **Visualisée** | Visualisez | Visualisez |
| `visualisee` (meant `visualisée`) | Visualisée | Visualisée | Visualisée |

With (a′), the two words left are #994's accent rule (`colories` → `coloriés`,
`superposes` → `superposés`: the derived -es form has the lowest count). `decale` →
`décalé` after `je` is develop's too, and the word was typed without its accent.

## 4. The options

Each option was built with `tools/dict_builder.py`, then replayed with and without the
decoder rule (section 5). The bench's monolingual runs (`fr`, `fr-learned`, `fr-slang`,
`fr-1016`), `corpus-rare/fr` (3 passes), the bilingual replay (`--pair fr,en`, six runs),
Pierre's two device sessions (private journals, counts only), and the two runs above.

- **(a)**: every Lexique form of each verb lemma that has a form in
  `fr_trie_only_words.json`, at its Lexique count (19,320 forms).
- **(a′)**: (a), plus the regular -er endings of the same verbs that Lexique does not
  attest, derived from forms it does: the present's -e form takes -s and -nt, the
  infinitive -ez, the participle in -é takes -e, -s and -es (10,114 more forms, count 1).
  Lexique only lists forms seen in its corpora. It has `visualises`, but not
  `temporises`, `colories`, `squattes` or `authentifies`. Without them, `tu temporises`
  stays broken under (a).
- **(b)**: every Lexique form the trie lacks (53,530), stored at frequency 1, a value
  no weighted word takes (the rarest stores about 3,000). The C++ scorer skips such a
  word as a candidate (`dictus_scorer.cpp`), so it only keeps itself from being
  corrected.

### Results

Broken / miscorrected / fixed, per run. Every other count of every run is unchanged.

| run | develop | (a) | rule alone | (a) + rule | **(a′) + rule** | (b) + rule |
|---|---|---|---|---|---|---|
| fr | 0 / 0 / 31 | = | = | = | **=** | = |
| fr-learned | 0 / 4 / 6 | = | = | = | **=** | not replayable (below) |
| fr-slang | 0 / 0 / 0 | = | = | = | **=** | = |
| fr-1016 | 0 / 22 / 149 | = | 0 / 12 / 159 | 0 / 12 / 159 | **0 / 12 / 159** | 0 / 12 / 159 |
| corpus-rare/fr | 26 / 9 / 21 | = | = | = | **=** | **6** / 9 / 21 |
| fr-1261 | 53 / 5 / 31 | 10 / 3 / 31 | = | 10 / 3 / 31 | **2 / 2 / 34** | 11 / 5 / 31 |
| fr-1261-plain | 3,116 / 0 / 0 | 92 (8 new) | = | 92 (8 new) | **92 (8 new)** | 25 (0 new) |
| Pierre's session A (247 words) | 5 / 15 / 63 | = | = | = | **=** | 5 / 14 / 63, missed 10 → 11 |
| Pierre's session B (330 words) | 19 / 17 / 69 | = | = | = | **=** | 19 / 16 / 69, missed 19 → 20 |
| `--pair fr,en`, wrong words | unchanged | unchanged | = | unchanged | **unchanged** | unchanged |

Words that changed ([`out/compare.md`](out/compare.md)):

- **The rule** (any option): 10 words of `fr-1016`, all fixes. `enervee` → `énervée` (was
  `énervé`, twice), `envoyes` → `envoyés` (was `envoyé`, three times), `livrees` →
  `livrées` (was `livrés`, twice), `abimee` → `abîmée` (was `animée`, twice), `reposee` →
  `reposée` (was `déposée`). Each time the decoder had overwritten the trie's accent
  restoration with a reading one key away.
- **(a′) over (a)**: 11 words of `fr-1261`, all fixes (`tu temporises`, `tu squattes`,
  `tu raccordes`, `elles sont verbalisées`…). Nothing else anywhere.
- **(a) and (a′) in `fr-1261-plain`**: 3,032 forms now kept, 8 forms develop kept now
  changed (section 2), 27 still wrong but differently (`condamnes`: `condemned` →
  `condamnés`).
- **`--pair`**: one word moved in `en@qwerty` under `mono-fr` (an English sentence on
  the French keyboard alone): `the` was `ne` and is `thé`, wrong both times. Under (a),
  two words of `mixed` are decided French instead of English with the same final text.
- **Pierre's sessions**, under (b) only, the same two words in each: a typo develop
  expanded to the elision meant is now kept, because it is a rare Lexique word, and one
  miscorrection is now right. Under (a) and (a′), no word moved.

### Size and time

| | develop | (a) | (a′) | (b) |
|---|---:|---:|---:|---:|
| `fr_spellcheck.dict` | 703,314 B | 865,076 B | 935,411 B | 1,216,620 B |
| words | 67,808 | 87,128 | 97,238 | 121,338 |
| growth | | +23 % | +33 % | +73 % |

Time per keystroke, release build, median of three replays of each configuration,
interleaved (develop, (a′), (b), three times over), on an idle Mac; p50 / p95 in ms
([`timing.py`](timing.py), [`out/timing.md`](out/timing.md)). Both fixes ran with the
decoder rule.

| run | key | develop | (a′) | (b) |
|---|---|---:|---:|---:|
| fr | letter | 0.20 / 1.00 | 0.18 / 0.92 | 0.18 / 1.12 |
| fr | space | 0.71 / 3.02 | 0.59 / 2.98 | 0.57 / 3.07 |
| fr-1016 | letter | 0.20 / 0.91 | 0.21 / 0.98 | 0.20 / 1.06 |
| fr-1016 | space | 0.59 / 3.17 | 0.62 / 3.35 | 0.58 / 3.36 |
| fr-1261-plain | letter | 0.75 / 1.93 | 0.59 / 1.01 | 1.90 / 2.79 |
| fr-1261-plain | space | 4.93 / 6.87 | 2.95 / 3.54 | 3.46 / 4.44 |

On everyday text (`fr`, `fr-1016`), the differences are within a replay's noise (a
tenth of a millisecond). On the rare verbs, (a′) is faster than develop: a word the trie
knows ends at the `already-valid` guard, where develop searched corrections for it. (b)
is slower per letter on them (p50 0.75 → 1.90 ms): its known-only words sit under the
same prefixes, and the scorer probably walks them before skipping them (not profiled).

The trie is memory-mapped: the bench's footprint showed no difference beyond its
run-to-run noise (7.5 to 9.7 MB on every configuration).

### Option (b)

What (b) brings that (a′) does not: rare words of every kind, not only verbs. On
`corpus-rare/fr`, 20 words that develop breaks are kept (`kiwi` was `lui`, `quiz` was
`qui`, `zygote` was `quote`, `gnou` was `fou`, `okapi` was `miami`).

What it costs, measured:

- **Learned words.** `fr-learned` seeds `cluster` and `pipeline` as learned words; under
  (b) both are dictionary words, and the bench refuses to seed a word the trie knows
  (#287: the keyboard never learns one, and its load-time prune removes it). On a phone,
  the prune would remove every learned word Lexique has. The word would still be kept
  as typed, but it would lose the first slot ADR 0004 gives a learned word in the bar.
- **Typos hidden by rare words.** In Pierre's session, a typo develop expanded to an
  elision is now kept, being a Lexique word. Any rare form is now a place where a typo
  stays.
- **No weight is not neutral.** Every `wordExists` caller sees the 53,530 words: the
  split pass's halves, the contraction expansion, the elision repairs, the bilingual
  check's `knows`, the lexicon. And a word with no weight gives the language vote no
  French evidence: 12 of the 25 forms (b) still breaks went to English (`castrer` →
  `caster`, `lorgner` → `longer`, `atomiser` → `promised`).
- **Size and code.** +513 KB, a format convention (frequency 1 means known-only) and a
  change to the vendored C++ scorer.

## 5. The decoder rule

`SpatialCorrection.correct` treats a word the trie knows as known: the decoder changes it
only on its larger margin. The rule adds one case: when the trie's correction puts
accents back on the letters typed and changes nothing else, the word counts as known
too. `visualisee` is then read as `visualisée` typed with its accent would be. On
`fr-1016` it turned 10 miscorrections into fixes and broke nothing. Without it, (a) and
(a′) change nothing in `fr-1016`. The rule is what fixes case 3.

## 6. Recommendation

Fix #1261 with **(a′) and the decoder rule**:

1. `scripts/curate_fr_dictionary.py`: next to `accented_forms_below_cut`, write the
   sibling forms of each verb it adds to, at their Lexique count, and the regular -er
   endings Lexique lacks, at count 1, into `fr_trie_only_words.json`; rebuild
   `fr_spellcheck.dict`.
2. `SpatialCorrection.isKnown`: a word whose trie correction only restores accents is
   known.
3. Tests on the three cases and `decalee` → `décalée`; the bench again, with
   `fr-1261` added.

Option (b)'s gain on rare nouns is real, but it is not this issue. If it is wanted, it
needs its own decision on learned words (ADR 0004) and on the typos rare words hide.

## Limits

- Apple's French autocorrect could not be compared on the simulator (section 3). A
  device run of the three cases on Apple's keyboard is in the fix PR's manual list.
- The verb run types on key centres: it measures the dictionary, not the touch model.
  `fr-1016`, the public runs and Pierre's sessions carry the touch model.
- The exact `visualises` of case 3 was not reproduced (section 1).
- Lexique attests forms, it does not conjugate: (a′) derives only the endings that
  never change the stem in -er verbs. Other groups and irregular stems are left as
  Lexique has them.
- Pierre's sessions are replayed from private journals, which are not in the
  repository; counts only.

## Reproduce

```bash
# Lexique 3.83, the file scripts/curate_fr_dictionary.py downloads
curl -sSLO http://www.lexique.org/databases/Lexique383/Lexique383.tsv
python3 -I docs/research/1261-rare-verb-forms/lexique_forms.py Lexique383.tsv <lists>
python3 -I docs/research/1261-rare-verb-forms/make_run.py docs/research/1261-rare-verb-forms \
    docs/research/1261-rare-verb-forms/corpus/fr-1261-plain.txt
python3 -I tools/dict_builder.py DictusKeyboard/Resources/fr_frequency.json \
    scripts/fr_trie_only_words.json <lists>/option-a-prime.json fr_spellcheck.dict
# then, per configuration: build the bench once in a worktree (tools/keyboard-bench/run.sh),
# and replay every run with the trie under test
UDID=<udid> OUT=<bench dir> RARE_RUNS=<corpus-rare runs, 3 passes> \
    docs/research/1261-rare-verb-forms/matrix.sh <worktree> fr_spellcheck.dict aprime-rule
python3 -I docs/research/1261-rare-verb-forms/compare.py <bench dir> develop aprime-rule
python3 -I docs/research/1261-rare-verb-forms/timing.py <timing dir> develop aprime b
```

Option (b) needs the builder's `--known-only` input and the scorer change, prototyped for
this study only: [`option-b.patch`](option-b.patch) applies to develop `5815fd5e`. The
decoder rule is the fix PR's.

| File | What it is |
|---|---|
| `lexique_forms.py` | the size of the problem, and the word lists of (a), (a′) and (b) |
| `make_run.py`, `corpus/`, `runs/fr-1261.tsv` | the two runs (`runs/fr-1261-plain.tsv`, 1.1 MB, is rewritten from its corpus) |
| `matrix.sh` | one configuration through every run |
| `compare.py`, `out/compare.md` | the configurations side by side, and every word that changed |
| `verb_table.py`, `out/verb-table.md` | `fr-1261` as a verb × form table |
| `out/plain-summary.md` | `fr-1261-plain` by what replaced each broken form |
| `out/develop-decisions.md` | develop's decision log on `fr-1261` and case 3 |
| `timing.py`, `out/timing.md` | time per keystroke, median of three replays |
| `out/apple-fr-simulator.tsv` | Apple's French keyboard on the simulator |
| `option-b.patch` | option (b)'s builder input and scorer change |
