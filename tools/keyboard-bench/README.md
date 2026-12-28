# Keyboard bench (#954)

Measures the Dictus keyboard on fast typing, and Apple's keyboard on the same taps.
Measurement only: it runs the keyboard code as it ships and changes nothing.

The protocol (what to run when, how to read the numbers, what each run can and cannot
show) is [`docs/keyboard-measurement.md`](../../docs/keyboard-measurement.md). This
file says what each piece is.

## Pieces

| File | What it is |
|---|---|
| `corpus/fr.txt`, `corpus/en.txt` | 20 everyday sentences per language, the text the typist means. Lowercase, no punctuation. |
| `register.tsv` | Real autocorrect cases reported on #500: the text before the word, the word as typed, what was meant. Committed by the same space-bar path as the runs. |
| `corpus/es.txt`, `corpus/de.txt` | The same for Spanish and German: 20 sentences each from [Tatoeba](https://tatoeba.org) (CC BY 2.0 FR), written by self-declared native speakers. Sources and checks: [`docs/research/multilingual-autocorrect/corpus.md`](../../docs/research/multilingual-autocorrect/corpus.md). |
| `corpus/<lang>-typos.txt`, `corpus/<lang>-typos.keys` | Typo runs for en, es, de: 20 Tatoeba sentences each (`.txt`, what the typist means) and what a typist who makes the language's frequent real mistakes types (`.keys`). |
| `make_typos.py` | Writes the `.keys` files from the `.txt` files and the typo pairs of `docs/research/multilingual-autocorrect/typos-<lang>.tsv`. Deterministic. |
| `make_runs.py` | Turns the corpus into touch runs, with a fixed seed. Rerunning it rewrites the same files byte for byte. A typo run's taps land on the key centres. |
| `corpus/<lang>-learned.txt`, `corpus/<lang>-learned.words` | 8 sentences per language around words the user taught the keyboard, and the learned words the replay seeds before typing them, with their usage counts (#498). |
| `runs/<lang>.tsv` | One row per tap: the key aimed at, where the finger lands relative to its centre (in key units), and when. Committed for fr, en, es, de, the learned runs and the typo runs. |
| `run.sh` + `main.swift` + `DeviceContext.swift` | The in-process replay: compiles the shipping layout and engine sources, replays the runs on a simulator with `simctl spawn`, and prints the report. |
| `compile_core.sh` | How this bench, `split-pass-bench`, `a-grave-eval` and `retroactive-eval` compile DictusCore: on every core, each file optimised on its own. |
| `sim_replay.py` | Types the runs on a real keyboard in a simulator, Apple's or Dictus, through `axe`, and reads the text back. |
| `probe_boundaries.py` | Sweeps taps across each boundary of the Dictus top row on the real keyboard and prints where a tap types nothing. |
| `score.py` | The report, for every source: a replay directory, a simulator run, or text pasted from a device. |
| `corpus-rare/fr.txt`, `corpus-rare/en.txt` | 20 sentences per language around words the dictionary lacks or ranks low (#949): what a language model must not break. |
| `KeyTargetModel.swift` | The #949 key-target model in the replay: glue from the grid's cells to DictusCore's `KeyTargetModel` and `NextLetterPrior`, the code the keyboard ships (step 2). `run.sh --hit model` uses it instead of the plain hit test. |
| `corpus/fr-device.txt`, `runs/fr-device.tsv` | Words Pierre typed on his iPhone on 2026-11-23 that the keyboard got wrong, replayed from the keys and offsets of the session's `TJ TAP` lines (times evened to 170 ms): `test bug`, then `j'ai hâte` typed `jaihate`, `j'aihate` and `j'ainhate`, and `oui` typed `oji`. Not in the default runs: `run.sh --spatial --langs fr-device`. |
| `journal_to_run.py` | Turns a typing journal exported from a Debug build (#1001) into `runs/<lang>-journal.tsv` and `corpus/<lang>-journal.txt`, so a session typed on a device replays here. Tests: `python3 -I -m unittest discover -s tools/keyboard-bench/tests`. |
| `corpus/fr-1109.txt`, `runs/fr-1109.tsv` | #1109, written by hand: Pierre's `J'aime bié` and `plutôt bir` of 2026-11-28 (meant `bien`, written `vie`), on the key centres and with the b on its left edge, next to v; then `c'est plutôt bio` and `j'aime la vie`, which must stay. Not in the default runs: `run.sh --spatial --langs fr-1109`. `--spatial-tune` takes the context's `contextMargin`, `strongPairCost`, `contextFollowers` and `contextEditDistance`. |
| `corpus/fr-1016.txt`, `runs/fr-1016.tsv` | #1016: 20 everyday French sentences full of accented inflected forms (`décalée`, `téléchargées`, `repassées`), written by hand before reading which of them the word list knew (`décalée` is the `fr` run's, the one that started it), typed without accents, three passes (`make_runs.py --langs fr-1016 --passes 3`). Measures the accented forms below Lexique's 40,000-word cut that the trie reads from `scripts/fr_trie_only_words.json`. Not in the default runs: `run.sh --spatial --bilingual --langs fr-1016`. |
| `corpus/fr-1261.txt`, `runs/fr-1261.tsv` | #1261: 15 verbs (13 rare -er verbs below Lexique's cut, `décaler`, and `utiliser` as a control), each typed in seven forms after a short context invented for the study (`tu visualises`, `vous visualisez`, `elle est visualisee`…), then the issue's three words alone. How the run is made, so it can be rewritten from the corpus: each line's words are typed as written, each followed by `space`, except that a stem is typed without its accents (`decal`), -ée and -ées are typed `ee` and `ees`, and -é is typed `e` then `accent` (the AZERTY key beside `n`). Every tap lands on its key's centre (`dx` and `dy` 0), 170 ms apart within a line (`t_ms` = tap × 170). The study's generator, `make_run.py` in `docs/research/1261-rare-verb-forms/` (#1262), writes the same file. Measures the forms of verbs `scripts/fr_trie_only_words.json` carries. Not in the default runs: `run.sh --spatial --bilingual --langs fr-1261`. |
| `corpus/fr-1265.txt`, `runs/fr-1265.tsv` | #1265: two spellings of the same letters (`trouve`, `trouvé`). Sentences 0-3 are words 25, 104, 160 and 200 of a device journal, with their recorded offsets (`je troice`, `je rrouce`, `que lqeche`, `je trouce`); 4-7 are the same on the key centres; the rest, by hand on the key centres, are other subject pronouns and the accents that must stay (`j'ai trouvé`, `le marché`); 28-32 are participles nothing announces, typed with a slip (`ete realide` for `été réalisé`, `chapitre intitume`), which the first version of #1267 wrote without their accent. Taps 170 ms apart. Not in the default runs: `run.sh --spatial --bilingual --langs fr-1265`. Results: `docs/research/1265-winner-override/`. |
| `Journal.swift` | The typing journal's calls during a replay, at the moments the keyboard makes them. Only a bench built with `run.sh --debug` has the journal: `--journal` turns it on, writes `journal.log` beside the report, and adds the journal's cost per tap to it. |
| `DictusCore/Sources/adaptive-touch-status` | Decodes an Adaptive touch file (`adaptive-touch.bin`) exported from a Debug build's Developer section (« Exporter le toucher adaptatif », #1081) and prints the `adaptiveTouchStatus` line the keyboard logs at each appearance (labelled taps, sessions, profile, active, promotions, max shift), then each context's counts and per-key offsets. Names the keys when a shipped letter page matches the file's geometry hash. On the Mac, no simulator: `swift run --package-path DictusCore -c release adaptive-touch-status <file.bin>`. A bench run with `--adaptive` writes the same report to `adaptive-status.txt`. |
| `key_targets.sh` + `compare_hits.py` | #949 in one command: draws held-out runs, replays them through both hit tests, and compares them tap by tap. `--langs fr,en,es,de` and `--spatial` (the spatial decoder on in both replays). Results: [`docs/research/949-key-targets/`](../../docs/research/949-key-targets/README.md). |
| `corpus/fr-1110-typos.txt` / `.keys`, `corpus/en-1110-typos.txt` / `.keys`, `runs/fr-1110-typos.tsv`, `runs/en-1110-typos.tsv` | #1110, written by hand on the key centres: two letters swapped (`desgin` after `le`, after `nouveau` and alone, `tmeps`, `cmome`, `poeple`), and words typed right whose swap is a commoner word, which must stay (`lion`, `loin`, `mine`, `maire`, `destin`; `form`, `quiet`, `trial`, `sign`). Not in the default runs: `run.sh --spatial --langs fr-1110-typos,en-1110-typos`. `--spatial-tune transpositionCost=<nats>` sweeps the decoder's swap. |
| `corpus/mixed.txt`, `corpus/mixed.lang`, `runs/mixed.tsv` | 20 sentences that mix French and English, the gold language of every word (`f` or `e`), and their touch run (#1009). The run the bilingual detection was designed on in #1007. |
| `corpus/mixed-heldout.txt`, `corpus/mixed-heldout.lang`, `runs/mixed-heldout.tsv` | 20 more mixed sentences, written before the bilingual replay first ran. Nothing is ever tuned on them: a change judged on this run needs a new held-out run. #1015's rules were changed after it was read, so for the bilingual check it is a second tuning run. |
| `corpus/mixed-heldout-2.txt`, `corpus/mixed-heldout-2.lang`, `runs/mixed-heldout-2.tsv` | 20 mixed sentences written for #1015 and committed before the bilingual check first typed them (`192f660d`). The held-out run of the check's final rules. |
| `corpus/mixed-device.txt`, `corpus/mixed-device.lang`, `runs/mixed-device.tsv` | Words Pierre typed on his iPhone on 2026-11-23 that the bilingual keyboard got wrong, replayed from the keys and offsets of the session's `TJ TAP` lines (times evened to 170 ms): `test bug`, which flipped a fresh French window to English, then `j'ai hâte` typed `jaihate`, `j'aihate` and `j'ainhate`, and `oui` typed `oji`; then `its` as a possessive and before a verb, typed on the key centres. Not in the default runs: `run.sh --pair fr,en --langs mixed-device`. |
| `corpus/en-its.txt`, `runs/en-its.tsv` | 8 English sentences with `its`, typed on the key centres: possessive ("the dog wagged its tail") and the contraction typed without its apostrophe before a word no possessive takes ("its raining", "its a good idea"), #1015. Not in the default runs: `run.sh --spatial --bilingual --langs en-its`. |
| `corpus/mixed-1071.txt`, `corpus/mixed-1071.lang`, `runs/mixed-1071.tsv` | 9 sentences for #1071, typed on the key centres (`its` for `it's`, no accent typed): a French word after English words that the English window split (`franchement` to `fra cement`, `probablement`, `magnifique`, `sinon`), English words after French words that the French window split (`notebook` to `note moi`, `rainbow`, `tonight`), and `its` at a sentence's start in a French window (`Ils`, not fixed by #1071). Not in the default runs: `run.sh --pair fr,en --langs mixed-1071`. |
| `corpus/mixed-1077.txt`, `corpus/mixed-1077.lang`, `runs/mixed-1077.tsv` | 13 sentences for #1077, typed on the key centres: a word of one language starting a sentence while the window is in the other (`its`, `letter`, `monday` after French sentences, `autrement`, `doucement`, `samedi` after English ones), which the window's language replaced by a commoner word of its own (`Ils`, `Lettre`, `Monde`, `Agreement`, `Document`, `Sales`). Not in the default runs: `run.sh --pair fr,en --langs mixed-1077`, and `--pair en,fr`. |
| `Bilingual.swift` + `score_pair.py` | The bilingual replay (`run.sh --pair fr,en`): the same taps through one engine per language and the DictusCore language detection, then its report. |
| `corpus/fr-pierre-device.txt`, `.keys`, `.cases` | The words Pierre typed on his iPhone on 2026-11-20 and 2026-11-21, each with the words before it (#996): what he meant, what he typed, and per case the accepted answers and whether today's keyboard gets it right (a guard) or wrong. `make_runs.py` types the `.keys` on the French page; `tools/keyboard-lm/compare.py --cases` scores them. |
| `run.sh --lm <model.gguf>` | The keyboard's local language model on (#996), at the engine's weight or swept over `--lm-weights`. Needs `tools/keyboard-lm/build-llama.sh`. Results: [`docs/research/996-llm-rerank/`](../../docs/research/996-llm-rerank/README.md). |

## Run

```bash
xcrun simctl boot <udid>                    # headless; your own simulator
mkdir -p build
tools/keyboard-bench/run.sh --udid <udid> > build/report.md
```

About two and a half minutes on a busy 8-core M1, most of it compiling. Writes `taps.tsv`, `commits.tsv`,
`texts.tsv` and `register.tsv` to `build/keyboard-bench/out/` and prints the report.

## The kept develop result

A before/after replays develop first, and develop has often not changed since the last
time. So on a **clean checkout of a develop commit**, `run.sh` keeps what it wrote, and the
next identical replay copies it back instead of compiling and typing again. Nothing to
turn on. The report's commit line says which it was:

- `(develop, replayed now, kept as 1a2b3c4d5e6f)`
- `(develop, kept result 1a2b3c4d5e6f of 2026-12-24 23:50, times not kept)`

**A branch is always replayed in full**, even once merged: only the first-parent history of
`origin/develop` counts as develop.

| | |
|---|---|
| In the key | the commit; the content of `DictusCore/Sources/DictusCore`, `DictusKeyboard` and this folder; the content of `--corpus` and `--runs`; every option; the simulator's model, iOS build, languages and keyboard settings; Xcode, SDK, compiler, macOS. One difference and develop is replayed. |
| Never kept, never served | a checkout with any change, a report written outside `build/` included; a replay that failed, is partial, or during which something changed; a result over 200 MB; `--no-build`, `--debug`, `--journal`, `--probe`, `--lm*`, `--key-pause-ms`, `--adaptive-load`, `--adaptive-save`; a `KB_*` or `SIMCTL_CHILD_*` variable set by the caller; an option `baseline_cache.py` does not know. |
| Not in a kept result | times and memory. They measure how busy the Mac was, not the code: the report prints `n/a`, the time columns are empty. To compare times, use `--fresh`, on both sides, one after the other. `compare_hits.py` and `tools/keyboard-lm/compare.py` print `n/a` for the side without times. |
| `--fresh` | replays develop anyway and keeps the new result. It warns if the result is not the one kept before. |
| Where | `~/Library/Caches/dictus-keyboard-bench` (or `DICTUS_BENCH_CACHE`), readable by your account only (a folder other accounts can open is not used: `chmod 700` one of your own), 60 results and 200 MB at most, one file each, the ones unused longest dropped first. It holds the text of the runs replayed, a private `--corpus` included. Deleting the folder is safe. |

A replay that may be kept writes to its own `.replay-…` folder in `--out`, then its files are
moved into `--out`: two replays sent to the same `--out` can never be kept as one. If the bench
stops half way, that folder stays there and can be deleted.

A kept result compiles nothing, so a `--no-build` replay after it may say there is no
binary: start with `--fresh` when the develop checkout is going to be used that way.

## Field and « . » key (#1148)

```bash
mkdir -p build
tools/keyboard-bench/run.sh --udid <udid> --spatial --field url > build/report.md
```

`--field` types the monolingual runs in a `standard` (default), `url`, `email` or `webSearch`
field. The letter page is then the keyboard's own (`KeyboardLayouts.withFieldPeriodKey`,
decided by `FieldPeriodKey.isShown`, no switch): the key right of a space bar one unit shorter
in an address field, today's row anywhere else. The runs aim at letters and the space bar only, so a run in an address field
measures what the shorter bar does to the space taps, not the key itself.

## Bilingual replay (#1009)

```bash
mkdir -p build
tools/keyboard-bench/run.sh --udid <udid> --pair fr,en > build/report.md
```

Replays `fr`, `en` on QWERTY, `en`, `mixed`, `mixed-heldout` and `mixed-heldout-2` (the layout is the
primary's, AZERTY here, unless `--langs` gives one as `en:qwerty`). Each run goes through
four keyboards on the same taps:

- `mono-fr` and `mono-en`: today's keyboard set to one language, one engine.
- `detect`: two engines, one per language, both loaded for the run's layout. At every
  space, `WordLanguageVote` scores the word, `LanguageWindow` decides the language, that
  language's engine corrects the word, and `BilingualKeepRule` may keep it as typed.
  Letters ask the window's language only. The window carries over from one sentence to
  the next and starts each run in the primary language.
- `check` (#1015): the keyboard's bilingual check, `BilingualKeyboard` in
  `DictusKeyboard/TextPrediction/BilingualAutocorrect.swift`, compiled as shipped. The same
  window, then `BilingualCheck` in DictusCore: the keep rules, Hex's fallback to the other
  language and its tie-break by the last four words. It reads the engines' own tries, not
  a second copy, and asks the full `correctionProposal` of each engine, so with
  `--spatial` both decoders read the same taps (the `mono-*` keyboards read them too;
  `detect` keeps #1010's spell check, without taps).

The keystroke work is the in-process replay's, through the same `replay`. The vote reads
a second trie per language, mounted from the same files as the engine's, which keeps its
own private. Writes `pair.tsv` (one row per committed word: gold and decided language,
intended, typed, final) and `pair-cost.tsv`, and prints the report: wrong words per run
and keyboard, the language decided per word, the words left wrong, and the time per
keystroke.

`--bilingual` types the monolingual runs (no `--pair`) on the bilingual check, the run's
language primary and the other of French and English its partner, as the keyboard's Debug
switch does: `run.sh --spatial --bilingual --langs fr,en` against `run.sh --spatial --langs fr,en`
is the check's monolingual guard, with `score.py`'s report. `KB_TRACE=1` before `run.sh`
prints each word the check commits on stderr: `TRACE <language> <rule> <typed> -> <written>`.

`--apple-dictionary` turns on Apple's dictionary in English (#1102: an English word the list
lacks is kept when `UITextChecker` knows it, `venmo` -> `Venmo`), as its Experiments switch
does, in every replay (monolingual, `--bilingual` and `--pair`). The checker is the
simulator runtime's: its answers can differ on a device. The report ignores case, so a
capital it adds counts as the same word.

`--contractions` turns on English contractions from the word pairs (#1104), as its
Experiments switch does, in every replay (monolingual, `--bilingual` and `--pair`): after the
engine, a word it keeps may take its contraction from the word before (`I think its` ->
`it's`), `wont` becomes `won't`, and the next word may revise the word before (`well see` ->
`we'll see`), in which case `commits.tsv` shows the revised word as that word's final text.
Without the flag the replay is develop's.

The report also counts, per run and keyboard, the words typed right (the letters that
reached the field are the intended word) that the keyboard changed, by the word's language:
French words broken by the English keyboard, and English words by the French one.

`--french-everyday` turns on everyday French words (#1078: slang the French list lacks is kept,
`kiffe` stays `kiffe`, and an unknown word of 5 letters or more is not replaced by a trie
correction costing 1.2 or more), as its Experiments switch does, in every replay. The
`fr-slang` run (`corpus/fr-slang.txt`, 14 sentences around the issue's words plus `livre` as a
control, typed on the key centres with `make_runs.py --langs fr-slang --sigma-x 0 --sigma-y 0`)
is not in the default runs: `run.sh --french-everyday --langs fr-slang`.

`--capital-i` turns on the English pronoun's capital (#1103: `i` -> `I`, `im` -> `I'm`), as
its Experiments switch does, in every replay. The report's « Capital I mid-sentence » section
counts it case-sensitively; the rest of the report ignores case.

`--elision-letter` turns on « Lettre avant l'apostrophe » (#1079: `k'experiéce` -> `l'expérience`,
`c'c'est` -> `c'est`, a glued contraction against the typos), as its Experiments switch does, in
every replay. `corpus/fr-elision-typos.txt` / `.keys` and `runs/fr-elision-typos.tsv` hold the
issue's cases and the elisions that must stay, typed on the key centres (not in the default runs:
`run.sh --elision-letter --langs fr-elision-typos`).

`--probe "word,previous|word"` prints what both dictionaries answer for single words
(log-frequency, expansions, correction, bigram) and the vote, without replaying. The
detection tests' dictionaries (`DictusCore/Tests/DictusCoreTests/LanguageDetectionStubs.swift`)
were read off it.

## What the replay runs

For each tap, `main.swift`:

1. places it on the letter page of the language's default layout
   (`KeyboardLayouts.current`), laid out as `GiellaKeyboardView` lays it out on a
   402 x 216 pt grid (iPhone 17 upright). The grid arithmetic is the one restated
   piece: the collection view itself cannot run outside a keyboard. Its key centres
   were checked against a screenshot of the real keyboard, within a pixel;
2. types the key it hits into a text buffer. The AZERTY accent key goes through
   `FrenchAdaptiveKey`, as in `DictusKeyboardBridge.handleAdaptiveAccentKey`;
3. on a letter, runs the suggestion work `SuggestionState.updateAsync` runs
   (`spellCheck` when a correction may be previewed, then `suggestions(for:)`), and
   times it;
4. on a space, runs what `DictusKeyboardBridge.autocorrectBeforeCursor` runs:
   `wordAtCursor`, `spellCheck` with the previous word and the sentence position,
   `AutocorrectRejectionMemory.commit`, `AutocorrectCountingSite.apply`, then the
   next-word prediction, and times it.

Everything in steps 2 to 4 is the shipping code, compiled from the repository.

Step 4 also records the next-word predictions the bar would show after the space, and
the report scores them against the word the typist types next.

## Languages

`run.sh --langs fr,en,es,de` replays the four languages on their default layouts:
AZERTY, QWERTY, QWERTY (the same page as English, no `ñ` key) and QWERTZ (with `ü`,
`ö`, `ä`, no `ß`). The typist types no accent or tilde, types the umlauts the QWERTZ
page has, and types `ss` for `ß`. `--langs en-typos,es-typos,de-typos` replays the typo
runs. The QWERTZ grid, whose first two rows hold 11 keys, has not been checked against
the real keyboard the way the French grid was.

Apple's keyboard autocorrects only in English on the simulator: the iOS 26.5, 27.0 and
27.2 simulator runtimes ship English language data (`RequiredAssets_en.bundle`, 97 MB)
and empty bundles for Spanish, German and French (4 KB each). For those three,
`sim_replay.py --keyboard apple` measures Apple's key choice only.

## Repeatability

Three replays in a row give byte-identical `taps.tsv` (time column aside),
`commits.tsv` and `texts.tsv`. Two things had to be pinned for that:

- **The hash seed.** Some corrections are ties the engine breaks in Swift's hash
  order, which changes with every process. Over six unseeded English replays, `boue`
  became `blue` four times and `bone` twice, and `meef` became `meer` four times and
  `meet` twice; the real keyboard on the simulator wrote `meer` where the seeded
  replay writes `meet`. `run.sh` sets `SWIFT_DETERMINISTIC_HASHING=1`. Unset it to see
  which words flip; on a device, every keyboard launch is a new draw.
- **The initial load.** The engine loads French when it is created; switching
  language before that load lands overlaps two loads. The replay waits for it.

## Checked against the real keyboard

`sim_replay.py --keyboard dictus` sends the replay's own tap points to the Dictus
keyboard in a simulator. On the French run, the 20 sentences the real keyboard wrote
are the 20 the replay wrote, autocorrections included (2026-11-15, iOS 26.5, iPhone 17).

Getting there corrected the grid once. The first version laid the keys out left to
right with no gap; the real flow layout spreads the row's leftover point between the
keys, which moves them up to 1 pt right. The drawn key centres settle it: they match
the spread layout to within a pixel.

Where the two still differ: `probe_boundaries.py` found 4 of the 9 top-row boundaries
swallowing taps in a 0.2 to 0.6 pt band. The replay has no such bands, so a replay tap
that lands in one types a letter that the real keyboard does not.

**Since the keys moved onto Apple's key plane** (`KeyPlaneGeometry` in DictusCore,
branch `fix/layout-apple-geometry`), `grid` lays a four-row page out with that table, as
the keyboard does: keycaps 6.5 pt in from each side, rows 8 pt below the grid's top on the
iPhone 17, targets that tile the grid with no gap (the flow layout's 1/9 pt gaps are gone
with the old arithmetic). A run's offsets are taken from the keycap's centre and the row
pitch. Both checks above were made on the old grid and need redoing on the new one;
they drive the keyboard with `axe`, which the machine that made the change did not have.
