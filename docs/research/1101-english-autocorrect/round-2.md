# English autocorrect against Apple's keyboard, round 2 (#1101)

Study only: no app code changes. Round 1 ([`README.md`](README.md), 2026-11-28) measured
58 sentences and led to #1102 to #1106. #1102 to #1105 are merged. Since then, 2.1 has made
most of the keyboard's rules always on in Release. This round asks the same question again
on **120 new sentences that no fix was tuned on**: is English autocorrect as good as
Apple's keyboard now, and if not, why not?

Measured on 2026-12-02 on an iPhone 17 simulator (iOS 26.5, Xcode 27.2), develop
`4e29e82f` (tag `build/61`). Dictus was measured with the #954 bench
(`tools/keyboard-bench/`); Apple was measured with taps on its own keys. Every table is in
[`round-2-results.md`](round-2-results.md). The raw data is on the branch `proofs/1143`,
<https://github.com/getdictus/dictus-ios/tree/proofs/1143/docs/research/1101-english-autocorrect/round-2>
(commit `1bcc2aa9`): the corpus, the texts each keyboard wrote, the decision logs, the
timing runs and the tools.

## Verdict

**Develop is much better than build 47, but by default it is not better at leaving
correct words alone, and it is still behind Apple.** The cause is one 2.1 default: the
bilingual check, which is on with French as the partner of an English keyboard. With it
off, develop breaks 3 correct words against Apple's 1.

| 120 sentences, 706 words, 83 typed wrong | A Apple | B build 47 | C develop | D C + adaptive | C′ C, bilingual off | E C + #1130 |
|---|---:|---:|---:|---:|---:|---:|
| **Sentences right** (words, case ignored) | **115** | 79 | 96 | 96 | **102** | 95 |
| Typed wrong, **fixed** (of 83) | **80** | 48 | 68 | 68 | 68 | 67 |
| Typed wrong, left as typed | 3 | 31 | 13 | 13 | 13 | 13 |
| Typed wrong, changed to another wrong word | 0 | 4 | 2 | 2 | 2 | 3 |
| **Typed right, broken** (false positives, of 623) | **1** | 8 | **10** | 10 | **3** | 10 |
| Word added that nobody typed | 1 | 0 | 0 | 0 | 0 | 0 |
| **Wrong words in the final text** (incl. added) | **5** | 43 | 25 | 25 | 18 | 26 |
| Sentences right, capitals too | 113 | 65 | 87 | 87 | 93 | 86 |
| Capital `I`, `I'm`, `I'll`, `I'd` (of 26) | 26 | 16 | 26 | 26 | 26 | 26 |
| Names and brands spelled right (of 13) | 11 | 0 | 1 | 1 | 1 | 1 |

- **Better since the user reports, B → C.** 17 more sentences are right (79 → 96). 20 more
  slips are fixed (48 → 68). The pronoun is capitalised every time (16 → 26 of 26). Each
  fix is visible in the decision log:
  - the contractions come from #1104 (7 sentences);
  - the two-letter slips and swaps come from the spatial decoder, on in Release (#1105,
    #1110): `ro`, `st`, `jn`, `ia`, `fo`, `fi`, `waht`, `funn`, `cofee`, `hapy`;
  - `venmo`, `coworker`, `texted`, `boba` and `idk` are kept thanks to Apple's dictionary
    (#1102).
- **But not better at leaving correct words alone.** By default (C), develop breaks 10
  correct words, against 8 for build 47 and 1 for Apple. Seven of the 10 come from the French
  partner: `tbh` → `Tu`, `ngl` → `nul`, `idk` → `Ici`, `brb` → `Ben`, `texted` → `textes`,
  `wagged` → `danger`, `boba` → `bons`. In each case English had decided to keep the word
  (`AUTOCORRECT-SKIP reason=apple-dictionary`) and the bilingual check
  (`bilingual.otherFixes.en`) then wrote French over it.
  - Round 1's 58 sentences replayed on develop show the same split: 44 right with the
    default, 53 with the bilingual check off. Apple gets 51 there.
  - The default also writes `my` → `M'y`, `chipotle` → `chiotte` (a French vulgarity) and
    `ill` → `il`.
  - A fresh 2.1 install with only English gets this. Nothing in
    `KeyboardFeatureSettings.bilingualPair(for:)` asks whether the user types French, and
    `defaultPartnerLanguage(for: .english)` is `.french`.
- **Still behind Apple: 102 at best against 115.** Five causes remain. Each has a fix below,
  ranked.
  1. Real words typed by mistake: `cat` for car, `dig` for dog, `of` for if, `out` for our.
     Apple fixes all 4 from where the tap landed.
  2. `were` for we're, twice.
  3. A missed letter that lands on a list entry: `stor`, `mil`.
  4. Frequency over cost: `gme` → `the`, `hry` → `Try`.
  5. Names left lowercase: 1 of 13 right, against Apple's 11.
- **D = C, byte for byte.** Adaptive touch became active during the run (1,824 labelled
  taps, `active=yes`) but learned nothing to correct. These taps land on key centres, so it
  moved no key by more than 0.023 of a key.
- **E (#1130, #1106) changes one sentence, and makes it worse.** `The cofee` becomes
  `The cover`; develop writes `coffee` there. Develop's trie finds `cofee` ambiguous
  (`cover` 0.85, `codes` 0.90, `coffee` 1.00) and leaves it to the spatial decoder, which
  writes `coffee`. #1130's pair scores break that tie (`the cover` −0, `the coffee` −0.01),
  so the trie writes `cover` itself (`TJ WHY NOTE trie-pairs`). #1130 does not touch
  `The gme` → `the` either: no `trie-pairs` line is logged for it. This should be checked
  before #1130 merges.

## Method

### Is the simulator running Apple's English autocorrect?

Yes. The simulator was created for this study and deleted at the end. Its settings:
`AppleLanguages = (en-US)`, `AppleLocale = en_US`, and one keyboard,
`en_US@sw=QWERTY;hw=Automatic` (with `AppleKeyboardsExpanded = 1`). It was slimmed with
`simslim on --keep com.apple.remindd`. Auto-correction is on by default.

The first sentences show it working: `dont` → `don’t`, `im` → `I’m`, `well see` →
`We’ll see` (revised after `see`), `hry` → `Hey`. The top row starts with `q`, which the
runner asserts. Round 1 found the en_US language data in the runtime. No iPhone protocol
(step 6 of the brief) was needed for the Apple column.

### How Apple was typed

`axe`, the tool round 1 used, is not installed on this Mac, and this study installs
nothing. Instead, a throwaway XCUITest runner was built under `build/`; its source is on the
proofs branch.

- **The field.** A blank app with one `UITextView`, left at UIKit's defaults
  (autocorrection, sentence capitals, spell checking). The app is relaunched for each
  sentence.
- **The taps.** The runner reads Apple's key frames from the accessibility tree. It taps
  each key's centre plus the run's offset: in key widths across, key heights down, as
  `sim_replay.py` does.
- **The reading.** After every space it reads the field, which shows a word changed later.
  At the end it reads the final text.
- **The timing.** The run's intervals are a floor. Each XCUITest tap takes about 0.3 s, so
  Apple was typed more slowly than the 170 ms rhythm (see Limits).

### The sentences

There are 120 sentences, written for this study (Claude, writing US texting English). They
contain no personal text, and none is reused from round 1, whose sentences #1102 to #1105
were tuned on.

- **Categories**: 22 contractions typed without an apostrophe, covering `dont`, `im`,
  `youre`, `cant`, `wont`, `ill`, `id`, `its`, `well`, `were`, `lets`, `shes`, `hes`,
  `theyre`, `thats`, `whats`, `didnt` and `shell`. Then 3 with a lowercase `i`, 7 missed
  letters, 9 swaps, 6 doubled or missing doubles and 9 neighbour keys. Then 8 short words,
  4 short words left as one letter, and 10 names and brands (`iPhone`, `Google`, `Venmo`,
  `DoorDash`, `Chicago`...). Then 3 slips right after a name, 3 right after an unknown word,
  9 slang sentences, 3 slips on the first word, and 24 sentences typed right (20 %).
- **Traps among the 24 typed right**: `its` (possessive), `well`, `ill` (sick), `were`,
  `lets`, `hell`, `shed`, a sentence-start `Its`, `texted` and `coworker`. Six of the slang
  sentences are typed right too, so 30 sentences in all must stay as typed.
- **The taps** are generated as in round 1, by
  [`make_run.py`](make_run.py) adapted to this corpus. Each tap lands on the centre of the
  key typed. The exception is a neighbour slip, which lands 0.3 of a key towards the key
  meant. The rhythm is 170 ± 40 ms from a fixed seed. That gives 3,434 taps.

### The targets

| Column | Code | How |
|---|---|---|
| **A** Apple | iOS 26.5 en_US | XCUITest runner, same taps |
| **B** build 47 | `9bfa9203` | that commit's own bench, in a scratch worktree, with no switch flags: its Experiments switches were all off by default |
| **C** develop | `4e29e82f` | the bench in Release (no `DEBUG`), with every feature `alwaysOnInRelease` forces: `--spatial --apple-dictionary --capital-i --contractions --elision-letter --french-everyday`, plus `--bilingual`, the Keyboard-page default (partner French) |
| **D** C + adaptive | `4e29e82f` | C with `--adaptive learn` |
| **C′** bilingual off | `4e29e82f` | C without `--bilingual` (Keyboard › Bilingual autocorrect off) |
| **E** C + #1130 | `5e1573ca` merged with `4e29e82f` | PR #1130's head with develop merged in locally (never pushed), flags as C; #1106 has no switch |

How build 47 was found:

- `git tag -l 'build/*'` lists the TestFlight cuts. `build/47` is `9bfa9203`, dated
  2026-11-26.
- It is the last tag before the English series: `git merge-base --is-ancestor d302aa82
  build/47` is false, and `d302aa82` is #1113, the merge of #1102.
- Round 1 showed it already contains #993 and #995.
- `build/61`, the build now in test, is develop's head `4e29e82f`.

**What is on in develop** (`KeyboardFeatureSettings`, #1122 and #1129):

- **Always on in Release**, with a switch in Debug only (`alwaysOnInRelease`): spatial
  autocorrect (#1105; its default is also `true`), Apple's dictionary in English (#1102),
  the English capital I (#1103), English contractions (#1104), the letter before the
  apostrophe (#1079, French), everyday French words (#1078), and the suggestion capsules.
  **Spatial is therefore already on by default.**
- **On by default, with a switch on the Keyboard page**: the bilingual check, whose
  partner is French for an English keyboard (`defaultPartnerLanguage`), swipe typing, the
  paste pill and the delete swipe.
- **Experiments page, off by default**: Adaptive touch, the only one left. That is D.

### Reasons and scoring

**Reasons.** Every Dictus gap was read in the decision log. Each configuration was
replayed in DEBUG with the typing journal (`run.sh --journal`), and its texts are
byte-identical to the Release replay's. The reason column of
[`round-2-results.md`](round-2-results.md) quotes the branch and the reason.

**Scoring.** Scoring is as in round 1 (`score2.py`):

- each intended word is kept, broken, fixed, left as typed, or miscorrected;
- capitals are scored apart;
- a word right after one the typist got wrong is counted apart.

Two additions:

- **A word added that nobody typed** makes the sentence wrong. Apple's inline prediction
  turned `on the way` into `on the way home`.
- **Accepted spelling.** Apple's `air fryer` for `airfryer` counts as right: it is the
  dictionary spelling.

## Where each keyboard fails, and why

Each line gives the number of words, the targets, and the reason from the decision log.

### Counted apart (brief, step 4)

- **Errors on a word that follows a slip** (the context was the typist's error): **none in
  any column.** Every wrong word here has the cause of its own line.
- **Single letters accepted as words**: `t` (meant to), `n` (in), `f` (of), `o` (on).
  - Dictus keeps all 4, in B, C, C′, D and E: each is an entry of the 39,944-word list
    (`already-valid`).
  - Apple writes `to` and `on`, and keeps `n` and `f`.
  - Hex never corrects a single letter (`AutocorrectEngine.swift:1284`, decoder ≥ 2
    letters).
  - No fix is proposed: Apple's own score here is 2 of 4.
- **Correct words broken (false positives)**:
  - Apple, 1: `Its battery` → `It’s battery`.
  - B, 8: `venmo` → `venom`, `boba` → `bona`, `airfryer` → `hairdryer`, `idk` → `Idl`,
    `brb` → `Ben`, `texted` → `tested`, `coworker` → `coworkers`, `Its` → `It's`.
  - C, D and E, 10: the seven French ones above, plus `airfryer` → `hairdryer`, `Its` →
    `It's` and `Hell` → `He'll`.
  - C′, 3: `airfryer`, `Its`, `Hell`.

### What develop still gets wrong (C′, bilingual off: 18 wrong words)

| Words | What | Apple | Why (decision log) |
|---:|---|---|---|
| 4 | `cat` (car), `dig` (dog), `of` (if), `out` (our): a neighbour slip onto another real word | fixes all 4 | `already-valid`. The spatial decoder needs a 7-nat margin to change a valid word, and these taps are 0.3 of a key off centre. Apple reads the tap position. |
| 4 | `t`, `n`, `f`, `o` | fixes 2 | `already-valid` (list entries) |
| 2 | `were` → `we're` (sentence start, twice) | fixes both | `already-valid`. #1104 left `were` out, as Hex did then; Hex added it in #3193 (below). |
| 2 | `stor` (store), `mil` (milk) | fixes both | `already-valid`: both are list entries. UITextChecker rejects `stor` but accepts `mil`. |
| 1 | `gme` → `the` (meant game) | `game` | trie: `the` (cost 1.13, the highest frequency) beats `game` (1.00), with no context (`ctx=0`) |
| 1 | `hry` → `Try` (meant Hey) | `Hey` | trie: `try` (0.64, more frequent) beats `hey` (0.40). UITextChecker's first guess is `hey`. |
| 1 | `hym` (gym) | `gym` | kept: UITextChecker knows `hym` (`apple-dictionary`) |
| 3 | `airfryer`, `Its`, `Hell` | 2 of 3 right | trie `hairdryer` (1.40, only candidate); `contextual-contraction` (`English.swift:88`: a sentence-start `its` is always `it's`); context choice at a sentence start (a 3-nat bonus, not revised by `yeah`). Apple writes `He’ll` on the space, then revises it to `Hell` after `yeah`. |

**Names.** Develop writes 1 of 13 names right (`Venmo`); Apple writes 11. #1102 asks
Apple's dictionary only about words the 39,944-word list lacks. `chicago`, `texas`,
`friday`, `tyler`, `seattle`, `brittany` and `ashley` are in the list in lowercase, so
they are `already-valid` and never asked about. UITextChecker rejects each of them in
lowercase and accepts it capitalised (`out/textchecker-round2.tsv`, a probe on the same
runtime). `iphone` and `doordash` would need their inner capital, which only UITextChecker's
guesses give, at 1.2 ms a call. Apple, for its part, leaves `google` and `lakers` in
lowercase.

**Later corrections.** Apple revised 2 words after their own space, both right
(`well see` → `We’ll see`, `He’ll yeah` → `Hell yeah`). Dictus revised none in this run:
the journal has no revision line.

## Hex

Hex is <https://github.com/anomalyco/hex>, branch `dev`, MIT, Copyright (c) 2026
Christopher Langton. Round 1 read it file by file at `2f8c3b70`
([`hex-english.md`](hex-english.md)). This round reads the 151 commits up to `be0fe9fc`
(2026-12-02). The paths below are at that head: `AE` is
`ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift`, `CTX` is
`…/AutocorrectEngine+Context.swift`, `DICT` is `…/AutocorrectEngine+Dictionaries.swift`
and `RWR` is `ios/HEXShared/FullKeyboard/RetroactiveWordRepair.swift`.

### Already taken

| Hex mechanism | Dictus |
|---|---|
| Validity from `UITextChecker`, a capital for a word known only capitalised (`AE:1215-1217`, `:1243-1264` at `2f8c3b70`) | #1102, PR #1113 (`AppleDictionaryWords`): only for words the list lacks |
| `shorthandAllowlist`, 65 chat words (`DICT:27-35`, unchanged since) | PR #1113, copied as is (`AppleDictionaryWords.shorthand`) |
| `i` → `I`, `im` → `I'm` (`DICT:40`, `:208-219`) | #1103, PR #1112 |
| Context choice `its`/`id`/`ill`/`hell`/`shell`/`wed`/`lets`/`well`, and `wont` → `won't` (`:1266-1383` at `2f8c3b70`) | #1104, PR #1114 (`EnglishContextChoice`) |
| Spatial decoder, on by default (`TypingDecoder.swift`) | #1011, PRs #1010 and #1020; on by default since #1105; the word before (#1109, PR #1126) and swaps (#1110, PR #1135) |
| Bilingual partner (`cautiousReplacement`, `KeyboardLanguageList.partner`) | #1015, PR #1020 (`BilingualCheck`), with a different default (below) |
| Adaptive touch | #1014, Experiments |
| `en.hextm` (the word pairs) | shipped, in the earlier `14370569` version |

### Left to take, against this round's failures

| Failure here | Hex at `be0fe9fc` | Where |
|---|---|---|
| French partner on an English keyboard | **No fixed partner.** The partner is the first other Latin-script language *the user chose*; with one language chosen there is no partner, and no separate switch. | `KeyboardLanguage.swift:1065-1077`, `:1012-1025` |
| The partner overrides a word English keeps (`tbh`, `texted`) | The shorthand is checked before any correction, the partner included (`AE:934`). The partner's fix is used only when English does not know the word as typed (`AE:992`, `knowsAsTyped` = model + `en.valid` + UITextChecker + shorthand + learned). One gap remains: a word English does not know at all still takes the partner's fix whatever the lean (`AE:997-999`). | `AE:934`, `:971-999`, `:1057-1063` |
| `were` → `we're` | **Added in #3193.** `were` is a context group, never changed on space, and decided by the next word, with blockers: no change before `you`, `the`, ... at a sentence start, nor after `they`, `we` or `you`. | `CTX:10`, `:19`, `:42-45`, `:193-194` |
| `Its battery`, `Hell yeah` | Kept. `well`/`hell`/`were`/`wed`/`shell` with no word before wait for the next word. Apostrophe-only changes need 3.0 nats once the next word is known (it was 1.5). There are blockers after `the`, `my`, `its`... Hex's own tests assert `its battery lasts`, `its tail wagged` and `hell no` as traps that must never flip. | `CTX:56-60`, `:114-151`, `:191-213`; `RetroactiveRepairTests.swift:252-253` |
| `cat`/`dig`/`of`/`out` | **Previous-word repair (#3193)** on the next word's space: candidates come from the taps (a slip ≥ ~0.2 key towards the other key, a swap, a dropped letter), the next word must vouch for the change, there is an 8-point safety gate, and one Backspace undoes it. Estimated offline here: `on out way` → `our` (if the tap leans ≥ 0.31 key towards `r`). The other three stay: no word follows `cat` or `dig`, and `me of` beats `me if`. | `RWR:139-336`, `:458-600`, `:717-767` |
| Names' capitals | `en.spellings` (299 spellings: `iPhone`, `ChatGPT`) and `UILexicon` | `AutocorrectEngine+Spellings.swift`, `ios/HEXKeyboard/TypingModel/en.spellings` |
| Valid-word margin | #3136 caps a valid word's literal cost at 15 nats and adds 0.75 nats when two rewrites nearly tie | `TypingDecoder.swift:600-606`, `:648-700` |
| A newer vocabulary | #3226 rebuilt `en.hextm` (1,200 archaic words out, 1,200 chat and tech words in) and added `en.valid`, 8,057 SCOWL words outside the model | `ios/scripts/build-modern-hextm.py` |

### Licences and size, per source

Each was checked on its own page on 2026-12-02. Round 1's §12 of
[`hex-english.md`](hex-english.md) has the quotes for Google Books, SCOWL, Leipzig and
LDNOOBW.

| Data | Source | Licence | Bytes per language | Memory in the keyboard |
|---|---|---|---:|---|
| Hex's rule tables (context groups, blockers, shorthand, `unambiguousFixes`, `RWR` gates), `MODERN_DEV_TIERS` | written for Hex | MIT, <https://github.com/anomalyco/hex/blob/dev/LICENSE> | a few KB of code | none |
| `en.hextm` at `be0fe9fc` | Google Books Ngram v3 (CC BY 3.0), SCOWL ≤ 70 (SCOWL notice), Leipzig news (CC BY; version not stated on the page), Hex's own tables (MIT) | as listed; Leipzig is **not** in Dictus's Licences screen today | 3,594,473 (replaces 3,600,000: 0 net) | memory-mapped; round 1 measured +0.15 MB of touched pages for Hex's previous model |
| `en.valid` (new on iOS) | SCOWL ≤ 70 | SCOWL notice, <https://raw.githubusercontent.com/en-wl/wordlist/master/scowl/Copyright> | 81,913 | mapped, bisection: only the pages touched |
| `en.spellings` | Hex | MIT | about 4.6 KB (round 1) | negligible |
| `en.hxkg` (swipe only) | FUTO swipe dataset (MIT), How We Swipe (MIT) | MIT, <https://huggingface.co/datasets/futo-org/swipe.futo.org/blob/main/LICENSE>, <https://osf.io/sj67f> | 608 | negligible |
| Apple's dictionary | `UITextChecker` | system API, no data shipped | 0 | 0 |

The licences of Dictus's own English lists are less clear than Hex's:

- **`en_frequency.json`, the 39,944-word list.** It comes from Norvig's `count_1w.txt`
  (`scripts/curate_en_dictionary.py`). <https://norvig.com/ngrams/> states **no licence
  for the data**: only the code is MIT. The data is "derived from the Google Web Trillion
  Word Corpus … distributed by the Linguistic Data Consortium".
- **`en_ngrams.dict`.** It is built from orgtre's Google Books lists, which are **CC BY 3.0**
  per the README
  (<https://raw.githubusercontent.com/orgtre/google-books-ngram-frequency/main/README.md>),
  and from orgtre's OpenSubtitles sentences, which come "with the same license as the
  underlying corpus". The OPUS page that README links to answers 404, so that licence is
  not verified.
- **The Licences screen** credits neither Norvig nor orgtre (`LicensesView.swift`).

This is fix 6.

## Latency

Each configuration was replayed three times on this study's simulator (the medians are
given). The figures are the simulator's: compare the runs with each other, never with a
device (#591).

| | letter p50 / p95 (ms) | space p50 / p95 (ms) | bench footprint |
|---|---:|---:|---:|
| B build 47 | 1.47 / 2.64 | 0.08 / 0.97 | 9.73 MB |
| develop, every switch off | 1.48 / 2.63 | 0.08 / 1.02 | 9.79 MB |
| C′ develop, bilingual off | 1.48 / 2.75 | 0.47 / 1.51 | 9.71 MB |
| **C develop, as installed** | 1.49 / 2.76 | **0.94 / 2.71** | **10.93 MB** |
| E C + #1130 | 1.49 / 2.80 | 0.92 / 2.73 | 10.96 MB |

- **Letters are unchanged** since build 47: p50 1.47 → 1.49 ms. The p95 rose by 0.1 ms
  with the always-on rules.
- **The space bar** costs +0.39 ms p50 for the always-on rules (mostly the spatial
  decoder). The bilingual check costs **another +0.47 ms p50, +1.2 ms p95 and +1.2 MB**
  (the French engine). Fix 1 removes that cost for the users it applies to.
- **UITextChecker**, one validity call on this runtime: p50 22 µs, p95 0.56 ms, 46 calls
  including the first, cold one. Round 1 measured p50 5 µs on 295 words.

## Fixes, ranked

The gain counts sentences right on this round's 120 sentences, against C (96). The gains
overlap, so do not add them up. **None of these fixes touches the letter path.** The space
bar cost of each is given below; nothing here may make typing slower.

| # | Fix | Gain on the 120 | Broken words | Risk | Latency, size |
|---:|---|---|---|---|---|
| 1 | English keyboard: no bilingual partner unless the user types French | **+6, measured** (C′: 96 → 102); round 1: 44 → 53 | **10 → 3** | low; it is a default, and the switch stays | **−0.47 ms p50, −1.2 ms p95 on space, −1.2 MB** |
| 2 | Bilingual check: never hand the partner a word the keyboard's language keeps | +6 estimated, for users who keep a partner (the same 7 sentences, less `hym`) | 10 → 3 estimated | low | 0: the verdict is already computed |
| 3 | English context choice: catch up with Hex #3193 (`were`/`we're`, sentence-start `its`, `hell` and `well` wait for the next word) | +2 to +4 estimated (sentences 10, 71, 118, 119) | −2 (`Its`, `Hell`) | low to medium; check on a held-out run | ≤ 4 pair lookups per space on 9 words: under 0.01 ms (to measure) |
| 4 | Names: capitalise a list word Apple's dictionary knows only capitalised, plus a small spellings table | 0 words; names 1 → 8 of 13 (10 with the table); sentences right with capitals +7 estimated | 0 | low (`bill`, `mark` and `will` are valid in lowercase, so they stay) | 2 validity calls on space, for list words outside the 5,000 most frequent: about +0.02 ms p50; 0 on letters; table ~5 KB |
| 5 | Previous-word repair from the next word (Hex #3193). Already #980: add this evidence, no new issue | +1 estimated (`out` → `our`). Apple fixes 4 here | 0 (Hex: 0 flips on 124 traps) | medium (it rewrites the host's text: Hex's 8-point gate) | on the next word's space: ≤ 6 candidates × 2 pair lookups, under 0.05 ms (to measure) |
| 6 | English word-list licences: credit them, check them, and replace the list's source if needed | 0 (legal); a cleaner source would drop junk entries (`stor`, `jn`) | 0 | none | 0 |

Not proposed:

- **Single letters.** Apple only gets 2 of 4 itself, and Hex never corrects them.
- **A cost gate for unknown long words**, #1078's rule (keep a 5+-letter unknown word
  rather than write a correction costing ≥ 1.2). It would keep `airfryer` but also stop
  `tommorow` → `tomorrow` (cost 1.94), the same trie branch: net 0 here. Apple's
  `air fryer` comes from its guesses, which cost 1.2 ms a call.
- **#1130 (#1106) as it stands.** Measured −1 (`cofee` → `cover`). It is worth taking only
  once the trie still defers to the spatial decoder where it was ambiguous before the
  pairs.

With fixes 1 to 4, the wrong words left on this run would be about 14. Apple leaves 5. That
is an estimate, not a measurement. What would be left: `cat`, `dig`, `of`, `out`, `t`, `n`,
`f`, `o`, `stor`, `mil`, `gme`, `hry`, `hym` and `airfryer`, plus `were` twice if fix 3
does not win them, less what #980 wins.

## Issue drafts

Ready to file; this study files none.

### 1. English keyboard: no French partner for the bilingual check unless the user types French

```markdown
refs #1101 (study: `docs/research/1101-english-autocorrect/round-2.md`).

## Problem

2.1 turns the bilingual check on by default (`KeyboardFeatureSettings.Defaults.bilingualAutocorrect = true`) and an English keyboard's partner defaults to French (`defaultPartnerLanguage(for: .english)` returns `.french`). Nothing asks whether the user types French: a fresh install with only English types with a French dictionary behind it.

On #1101 round 2 (120 held-out US sentences, develop `4e29e82f`), this default breaks **7 correct English words** that develop otherwise keeps: `tbh` → `Tu`, `ngl` → `nul`, `idk` → `Ici`, `brb` → `Ben`, `texted` → `textes`, `wagged` → `danger`, `boba` → `bons` (decision log: `AUTOCORRECT-SKIP reason=apple-dictionary`, then `bilingual.otherFixes.en`). On round 1's sentences it also writes `my` → `M'y`, `chipotle` → `chiotte`, `ill` → `il`. Sentences right: 96 with the default, 102 without (Apple 115); round 1: 44 against 53 (Apple 51).

It also costs every English typist +0.47 ms p50 and +1.2 ms p95 on the space bar, and +1.2 MB (the French engine), for nothing.

## Proposal

As Hex does (github.com/anomalyco/hex, `dev` `be0fe9fc`, MIT, `ios/HEXShared/FullKeyboard/KeyboardLanguage.swift:1065-1077`): the partner comes only from what the user chose. No partner for an English keyboard unless French is among the user's languages (decision for Pierre: which signal — a French keyboard layout enabled in Dictus, French dictation, or an explicit partner choice). With no partner, the check is off and the English keyboard is monolingual. A user who picks a partner keeps it.

French keyboards (partner English) are out of scope here: #1111 measures them.

## Gain (measured, bench)

`docs/research/1101-english-autocorrect/round-2-results.md`, columns C and C′: +6 sentences of 120, broken words 10 → 3; round 1 44 → 53 of 58.

## Risk, cost

- Risk: a bilingual user who never set French loses the check until they do. Low: the switch and the partner picker stay.
- Latency: −0.47 ms p50 / −1.2 ms p95 on space, −1.2 MB, for English-only users. Letters unchanged.

## Done when

A fresh install with English only types with no partner (`BilingualAutocorrect.current == nil`); the #1101 round-2 run gives C′'s numbers; a user with French chosen keeps the check.

## TestFlight

fr: Avec seulement le clavier anglais, tapez « tbh idk ngl brb » puis « he texted me » : rien ne devient « Tu », « Ici », « nul », « Ben » ni « textes ».
```

### 2. Bilingual check: never hand the partner a word the keyboard's language keeps

```markdown
refs #1101 (study: `docs/research/1101-english-autocorrect/round-2.md`).

## Problem

`BilingualCheck.decide` asks the partner when the active language "does not know" the word (`DictusCore/Sources/DictusCore/LanguageDetection/BilingualCheck.swift:116-128`, `mayAskOther = !activeKnows`). `activeKnows` is the word list only. So a word English keeps because Apple's dictionary or the shorthand list knows it (#1102: `tbh`, `idk`, `ngl`, `brb`, `texted`, `wagged`, `boba`) still goes to the French partner, whose trie writes its nearest word: `Tu`, `Ici`, `nul`, `Ben`, `textes`, `danger`, `bons` (#1101 round 2, journal: `reason=apple-dictionary` then `bilingual.otherFixes.en`). Once `tbh` is `Tu`, the lean turns French and `dont` stays `dont` (`bilingual.keptOtherWord.en`).

## Proposal

As Hex (`dev` `be0fe9fc`, MIT, `AutocorrectEngine.swift:934` and `:992`): a word the active language knows as typed is never handed to the partner, where "knows" includes Apple's dictionary (`AppleDictionaryWords` verdict `.keep` or `.spelling`), the shorthand list, learned words and the lexicon, and for French the everyday words (#1078). The same rule for a French keyboard with an English partner.

## Gain (estimate)

For users who keep a partner: the 7 broken words of round 2 (+6 sentences: `hym` → `gym` came from the partner path and would be lost), the same as C′ in `round-2-results.md`. To be measured with `run.sh --bilingual` on `en-us` (round 2), `en`, `fr`, `mixed`.

## Risk, cost

- Risk: a real partner-language typo that Apple's English dictionary accepts stays as typed. Check `mixed`, `mixed-heldout`.
- Latency: none; the verdict is already computed before the check.

## Done when

Round 2's 7 words kept with `--bilingual`; `mixed` runs unchanged or better.

## TestFlight

fr: Bilingue activé (français + anglais), sur le clavier anglais, tapez « tbh I dont care » et « idk » : « tbh » et « idk » restent, « dont » devient « don't ».
```

### 3. English context choice: catch up with Hex #3193 (`were`/`we're`; `its`, `hell`, `well` at a sentence start)

```markdown
refs #1101, #1104 (study: `docs/research/1101-english-autocorrect/round-2.md`).

## Problem

On #1101 round 2, develop (`4e29e82f`):
- leaves `were` for `we're` twice (`Were running about…`, `Were flying to Chicago…`): `already-valid`, no rule; #1104 left `were` out as Hex did at `2f8c3b70`. Apple fixes both.
- breaks `Its battery died` → `It's battery` (`contextual-contraction`, `English.swift:88`: a sentence-start `its` is always `it's`). Apple does the same.
- breaks `Hell yeah we won` → `He'll yeah` (context choice at a sentence start, 3-nat bonus, no revision by `yeah`). Apple writes `He'll` then revises it back to `Hell` after `yeah`.

## Proposal

Port Hex's context choice at `be0fe9fc` (MIT, `ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine+Context.swift`), added in #3193:
- `["were", "we're"]` as a group (`CTX:10`, `:19`), never changed on space (`CTX:194`), decided by the next word, blocked before `you the we there…` at a sentence start (`CTX:42-45`) and without a left pair (`they were`, `we were` stay).
- `well`, `hell`, `wed`, `shell`, `were` with no word before wait for the next word (`CTX:193`); `well` blocked before discourse followers (`CTX:49-52`); a right-side gain ≥ 1.35 for `well`/`hell` (`CTX:132-136`).
- Apostrophe-only margin 3.0 once the next word is known (was 1.5), left blockers after `the my its in on…` (`CTX:56-60`), the calibrated pair cost (`CTX:68-76`).
- Retire `ContextualContraction`'s sentence-start `its` (`English.swift:88`): the pair choice decides it (Hex keeps `Its battery`, changes `Its raining`).

## Gain (estimate)

+2 to +4 sentences of 120 (10, 71, 118, 119), 2 broken words fewer. Hex's own tests assert 0 flips on 124 traps including `they were going`, `were you`, `hell no`, `its battery lasts`, `its tail wagged` (`RetroactiveRepairTests.swift:132-296`). Check on the round-1 run, `en`, `en-its` and a held-out set: tune nothing on round 2.

## Risk, cost

- Risk: `were` is the commonest of these words; a wrong `we're` is a visible error. Hex's blockers exist for that.
- Latency: at most a few pair lookups per space on 9 words; under 0.01 ms expected — measure with `run.sh --fresh` (space p50/p95), letters unchanged. `en.hextm` is already mapped in Release.

## Done when

Round 2: `were` ×2 fixed, `Its` and `Hell` kept; round 1 and `en`, `en-its` unchanged or better; no new broken word.

## TestFlight

fr: Clavier anglais : tapez « were late again » (devient « We're late again »), « Its battery died » et « Hell yeah » (restent tels quels).
```

### 4. English: capitalise names Apple's dictionary knows only with a capital, even when the word list has them

```markdown
refs #1101, #1102 (study: `docs/research/1101-english-autocorrect/round-2.md`).

## Problem

On #1101 round 2, develop writes 1 of 13 names and brands right (`Venmo`); Apple writes 11. #1102 asks UITextChecker only about words the 39,944-word list lacks; `chicago`, `texas`, `friday`, `tyler`, `seattle`, `brittany`, `ashley` are in the list in lowercase, so they are `already-valid` and never capitalised. UITextChecker (iOS 26.5, en_US) rejects each of them lowercase and accepts it capitalised (`out/textchecker-round2.tsv` on the proofs branch). `iphone` and `doordash` need an inner capital, which only UITextChecker's guesses give (1.2 ms a call, too slow).

## Proposal

On space, for an English word the list holds, outside the 5,000 most frequent: if UITextChecker rejects it as typed and accepts it with its first letter capitalised, write the capital (only when the host field capitalises, as #1102). Words valid in lowercase (`bill`, `mark`, `will`, `google`) stay. Add a small spellings table for inner capitals (`iPhone`, `DoorDash`, `YouTube`, `ChatGPT`…), as Hex's `en.spellings` (299 entries, MIT, `ios/HEXKeyboard/TypingModel/en.spellings`).

## Gain (estimate)

0 word errors; names right 1 → 8 of 13 (10 with the table); about 7 more sentences right with their capitals.

## Risk, cost

- Risk: a list word that is mostly a name but sometimes a word (`may` is valid lowercase, so safe). Check the 5,000 cut on the list.
- Latency: two validity calls on space for those words only: UITextChecker p50 5–22 µs, p95 up to 0.56 ms cold. About +0.02 ms p50 on space; nothing on letters. Measure with `run.sh --fresh` (space p95 must not move more than 0.1 ms).
- Size: the table, about 5 KB.

## Done when

Round 2: `Chicago`, `Texas`, `Friday`, `Tyler`, `Seattle`, `Brittany`, `Ashley`, `iPhone`, `DoorDash` capitalised; no word changed otherwise; space p95 within 0.1 ms.

## TestFlight

fr: Clavier anglais : tapez « flying to chicago on friday with tyler » : « Chicago », « Friday » et « Tyler » prennent leur majuscule.
```

### 5. For #980 (exists, no new issue): evidence from #1101 round 2

```markdown
#1101 round 2 (`docs/research/1101-english-autocorrect/round-2.md`): Apple fixes 4 neighbour slips that land on a real word, from where the tap fell (0.3 key towards the key meant): `in the cat` → `car`, `feed the dig` → `dog`, `call me of you can` → `if`, `on out way` → `our`. Develop keeps all 4 (`already-valid`; the spatial decoder's 7-nat valid margin).

Hex added a previous-word repair in #3193 (`dev` `be0fe9fc`, MIT, `ios/HEXShared/FullKeyboard/RetroactiveWordRepair.swift`): candidates from the taps (substitution only when the tap leans ≥ ~0.2 key, swaps ≥ 4 letters, a dropped letter ≥ 5), the next word must vouch for it (`RWR:286-336`), an 8-point safety gate on the host's text (`RWR:458-550`), one Backspace undoes it and blocks the pair for the session (`RWR:717-767`). Hex's tests: ≥ 95 % recall on 71 cases, 0 flips on 124 traps. Offline on these 4: only `on out way` → `our` (the others have no next word, or `me of` beats `me if`). Gain here +1 sentence; cost on the next word's space ≤ 6 candidates × 2 pair lookups, to measure.

## TestFlight

fr: Clavier anglais : tapez « we are on out way » en visant mal le « r » : « out » devient « our » au mot suivant.
```

### 6. Licences of the English word list and n-grams: credit them, check them

```markdown
refs #1101 (study: `docs/research/1101-english-autocorrect/round-2.md`, "Licences and size").

## Problem

- `en_frequency.json` (the 39,944-word list) comes from Norvig's `count_1w.txt` (`scripts/curate_en_dictionary.py`). https://norvig.com/ngrams/ states no licence for the data (the code is MIT); it is "derived from the Google Web Trillion Word Corpus … distributed by the Linguistic Data Consortium".
- `en_ngrams.dict` uses orgtre's Google Books lists, CC BY 3.0 per their README (https://raw.githubusercontent.com/orgtre/google-books-ngram-frequency/main/README.md), and orgtre's OpenSubtitles sentences, "with the same license as the underlying corpus" (OPUS; that page answers 404, not verified).
- Neither Norvig nor orgtre is in the Licences screen (`DictusApp/Views/LicensesView.swift`). If Hex's newer `en.hextm` is adopted, Leipzig (CC BY) must be added too.

The list also holds junk that blocks corrections (`stor`, `jn`, `ro`, single letters: `already-valid`).

## Proposal

1. Credit orgtre (CC BY 3.0) and record the OpenSubtitles terms once found.
2. Settle the Norvig list: find its terms or rebuild the English list from a source with a clear licence — e.g. the vocabulary of `en.hextm` (Google Books CC BY 3.0 filtered by SCOWL, both already credited), which would also drop junk entries. Measure the rebuilt list on `en`, `en-typos`, #1101 rounds 1 and 2.

## Gain

Legal first. A rebuilt list could fix `stor` (UITextChecker rejects it) — not measured.

## Risk, cost

None for the credits. A rebuilt list changes every English decision: bench before and after.

## Done when

Every English data source has a recorded licence and a Licences entry where it requires one.

## TestFlight

fr: Réglages › À propos › Licences : les sources des listes anglaises apparaissent.
```

## Limits

- **Invented sentences.** All 120 were written by a model for this study, not by US
  typists. The slips follow real categories but were placed by hand. They show families
  and causes; the counts are not a typing study.
- **Key-centre taps.** Only the neighbour slips land off centre, at 0.3 of a key. A real
  thumb scatters, which helps Apple's touch model and Dictus's spatial decoder alike. It is
  also why Adaptive touch (D) learned nothing.
- **Apple's rhythm.** XCUITest taps took about 0.3 s each, so Apple typed slower than the
  run's 170 ms. Round 1 saw one French sentence change with the rhythm. The snapshot taken
  after each space sometimes lagged a tap behind, so a later correction may have been
  missed.
- **One Apple keyboard state.** There were no contacts, no learned words and no history.
  The run did leave Apple's learning on across the 120 sentences, as a phone would.
- **E** is #1130 merged with develop locally, not the PR as it stands (its base is
  `67412eab`).
- **Estimates.** Fixes 2 to 5 were not run in the keyboard. Their gains come from the
  decision logs, the UITextChecker probe and Hex's rules restated offline.
- **Simulator timings** are not device timings (#591).
- **Not reproduced:** the original US reports. As in round 1, they are not attached to the
  issue.

## Reproduce

The tools are on `proofs/1143`, under `docs/research/1101-english-autocorrect/round-2/`
(written `R2` below). Every command runs from the repository root, on one booted simulator
set up as in "Is the simulator running Apple's English autocorrect?".

```bash
R2=docs/research/1101-english-autocorrect/round-2
python3 -I $R2/tools/corpus2.py $R2/corpus/sentences.tsv && python3 -I $R2/tools/make_run2.py
REL="--spatial --apple-dictionary --capital-i --contractions --elision-letter --french-everyday"
B="tools/keyboard-bench/run.sh --udid <udid> --langs en-us --corpus $R2/corpus --runs $R2/runs"
$B --out $R2/out/develop-release $REL --bilingual                          # C
$B --out $R2/out/develop-release-adaptive $REL --bilingual --adaptive learn # D
$B --out $R2/out/develop-release-mono $REL                                  # C′
# B: the same `run.sh` with no flags, in a worktree at 9bfa9203 (build/47), --out $R2/out/build47
# E: the same flags as C, in a worktree at 5e1573ca with develop 4e29e82f merged, --out $R2/out/pr1130-release

# A, Apple: the XCUITest runner types runs/en-us.tsv and writes one line per sentence.
(cd $R2/applerunner && TEST_RUNNER_RUNFILE=$PWD/../runs/en-us.tsv TEST_RUNNER_OUTFILE=$PWD/../out/apple.tsv \
    TEST_RUNNER_START=0 TEST_RUNNER_END=120 xcodebuild test -project AppleRunner.xcodeproj \
    -scheme HostUITests -destination "id=<udid>" -derivedDataPath build/dd -test-timeouts-enabled NO)

O=$R2/out
python3 -I $R2/tools/score2.py --corpus $R2/corpus/sentences.tsv --out $O/scores6.json \
    --run "A Apple=apple:$O/apple.tsv" \
    --run "B build 47=bench:$O/build47/texts.tsv:$O/build47/commits.tsv" \
    --run "C develop=bench:$O/develop-release/texts.tsv:$O/develop-release/commits.tsv" \
    --run "D C + adaptive=bench:$O/develop-release-adaptive/texts.tsv:$O/develop-release-adaptive/commits.tsv" \
    --run "C′ bilingual off=bench:$O/develop-release-mono/texts.tsv:$O/develop-release-mono/commits.tsv" \
    --run "E C + #1130=bench:$O/pr1130-release/texts.tsv:$O/pr1130-release/commits.tsv"
python3 -I $R2/tools/render2.py $O/scores6.json $O/reasons.tsv > $O/tables6.md
```
