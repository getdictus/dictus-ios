# Cohere Nano: clean transcript mode against verbatim (#1268)

**Issue:** [#1268](https://github.com/getdictus/dictus-ios/issues/1268). **Date:** 2026-12-18.
**Scope:** measurement only. No app code changes; the tool is
[`tools/stt-model-bench`](../../tools/stt-model-bench/README.md). Transcripts that can be
published: [`1268-cohere-clean-mode/transcripts.md`](1268-cohere-clean-mode/transcripts.md).

Where each figure comes from:

- **[Mac]**: measured for this study on an Apple M4 Pro, 24 GB, macOS 27.0, Core ML on the
  Neural Engine. Text is the model's on any device (same weights, same prompt); speed is a Mac's.
- No figure here was measured on an iPhone or a simulator.

## Decision

**Keep verbatim.** Clean loses words in French that are not fillers: on Pierre's 47
spontaneous dictations it dropped a self-correction's final word, the `ne` of three negations,
and garbled a product name verbatim got right (cases in section 3). The brief's bar was "no
content word lost, in French or English", so `CohereNanoEngine` keeps FluidAudio's default
(`.verbatim`) and nothing changes in the app.

What clean does well, for the record: it removes every hesitation sound (135 → 0 on the
spontaneous French), most stutters (106 → 12 immediate repeats), changes nothing on read or
synthetic speech (WER identical on all 13 reference clips), and decodes about 3 % faster.

## 1. Method

- **Engine:** Cohere Transcribe 2.0 Nano, FluidInference `q8`, the files the app downloads,
  `CoherePipeline.transcribeLong` with `CohereNanoCapRecovery` as in `CohereNanoEngine`, language
  forced. One process per mode: `--engine nano` (verbatim, what ships) and `--engine nano-clean`
  (`transcriptMode: .clean`, the `<|clean|>` prompt token). FluidAudio 0.18.6, the version
  DictusApp resolves. No window was capped and no decode loop was cut, in either mode.
- **Corpus 1, [dictus-test-voices](https://github.com/getdictus/dictus-test-voices) at `331b535`:**
  every French and English clip. With a reference: the 13 clips of #1164 (9 French, 4 English).
  Without one (`--unreferenced`): Pierre's 47 spontaneous French dictations, 0.9 to 107 s, 22.8
  minutes in all (8 of them "probable, to verify" in the corpus). **That is where the fillers are,
  and they have no reference**, so the content-word check compares the two outputs with each
  other rather than with a reference.
- **Corpus 2, scripted fillers** (`fillers/make-corpus.sh`): 9 French and 9 English sentences
  read by macOS `say`, with `euh`/`hum`/`um`/`uh`, stutters, false starts, and two traps: negations
  and a spoken self-correction (« deux, non, trois »). Each has what is said and a clean reference.
  English has no human recording in the corpus, so this is the only English speech with fillers.
  TTS fillers are not human hesitations: this set checks what clean removes, not how often.
- **Scoring** (`clean_vs_verbatim.py`): `tokens` of `tools/closing-phrase-bench/score.py`
  (lowercase, punctuation stripped). A deletion counts as a repeat only if the entire span
  matches the adjacent end or start of an unchanged alignment block. A word elsewhere in the
  sentence is insufficient. We read all remaining non-hesitation deletions and replacements
  in context. The 2026-12-19 recount used fresh decodes of the same corpus revision and
  regenerated scripted clips. The timing table retains the original measurements.

## 2. Results [Mac]

### WER against the reference

| language | clips | verbatim | clean |
|---|---|---|---|
| fr | TTS short (4) | 14.0 % | 14.0 % |
| fr | TTS long, franglais (1) | 1.8 % | 1.8 % |
| fr | Pierre reading (4) | 4.3 % | 4.3 % |
| fr | **all with a reference (9)** | **4.2 %** (39/924) | **4.2 %** (39/924) |
| en | **all with a reference (4)** | **1.4 %** (4/281) | **1.4 %** (4/281) |
| fr | scripted fillers (9), against the clean reference | 23.1 % (21/91) | 14.3 % (13/91) |
| en | scripted fillers (9), against the clean reference | 27.7 % (23/83) | 12.0 % (10/83) |

The 9 ElevenLabs clips give byte-identical text in both modes; Pierre's 4 readings differ by
4 words (2 hesitations, 1 stutter fragment `inter inter`), the same WER.

### Fillers removed

| corpus | hesitation sounds, verbatim → clean | immediate repeats, verbatim → clean | words, verbatim → clean |
|---|---|---|---|
| fr, Pierre spontaneous (47) | 135 → 0 | 106 → 12 | 4,446 → 4,143 |
| fr, scripted fillers (9) | 9 → 0 | 2 → 2 | 111 → 103 |
| en, scripted fillers (9) | 10 → 0 | 2 → 0 | 104 → 91 |

On the scripted set, clean keeps every negation and the spoken self-correction, keeps most
French false starts (« tu peux, tu peux »), and leaves the comma the filler sat between
(« est, décalée »). The model sometimes writes a French hesitation as the word `eux`.

### Words verbatim has and clean does not

The first four numeric columns count source tokens by alignment operation. The review column
includes mixed spans such as a hesitation followed by a restart. The final column is a manual
assessment of deletions and replacements together, not an additional set of tokens.

| corpus | hesitation-only deletions | adjacent repeats | other deletions to review | replaced | inserted | content lost or changed after review |
|---|---|---|---|---|---|---|
| fr, spontaneous (47) | 110 | 83 | 114 | 4 | 5 | **6 in 4 dictations** |
| fr, reading (4) | 2 | 0 | 2 | 0 | 0 | 0 |
| fr, ElevenLabs (5) | 0 | 0 | 0 | 0 | 0 | 0 |
| fr, scripted fillers (9) | 8 | 0 | 0 | 1 | 0 | 0 |
| en, ElevenLabs (4) | 0 | 0 | 0 | 0 | 0 | 0 |
| en, scripted fillers (9) | 10 | 2 | 1 | 0 | 0 | 0 |

On spontaneous French the old window test marked 191 tokens as repeats. Of those, 83
meet the stricter test. Reading the other 108 tokens in 41 spans found mixed hesitations,
multiple stutters and restarts, with no additional content loss. The old figure of 195
combined automatic and manual classifications and is superseded by the breakdown above.

Of the remaining six deletion tokens, two are a false start before “deuxième”, three form
the correction “que ça s'annonce” (one lost choice, “s'annonce”), and one is “ne”.
The four replaced tokens account for two more negation changes and the two words of the
product name (section 3). The reading drops two “inter” fragments. Scripted French changes
“euh” to “eux” and scripted English drops “ah” for a spoken “uh”.

### Decode time per dictation, warm pass

| corpus | clips | median verbatim | median clean | total verbatim | total clean |
|---|---|---|---|---|---|
| fr, dictus-test-voices | 56 | 0.386 s | 0.372 s | 43.9 s | 42.6 s |
| en, dictus-test-voices | 4 | 0.142 s | 0.141 s | 2.07 s | 2.06 s |
| fr, scripted fillers | 9 | 0.145 s | 0.137 s | 1.30 s | 1.23 s |
| en, scripted fillers | 9 | 0.133 s | 0.125 s | 1.21 s | 1.11 s |

Clean writes fewer tokens, so it is slightly faster; the difference is a few milliseconds per
dictation.

## 3. The failing cases

All French, all spontaneous speech. Short neutral excerpts; the recordings are in a private
repository.

| dictation | verbatim | clean | what is lost |
|---|---|---|---|
| `pierre/fr/fr-09-roadmap-update` (77 s) | « il y a moyen que ça s'avance que ça s'annonce plutôt bien » | « il y a moyen que ça s'avance plutôt bien » | The speaker's correction. Clean keeps the abandoned word (`s'avance`) and drops the one he chose (`s'annonce`). |
| `pierre/fr/fr-15-app-sounds-review` (53 s) | « le son il n'apparaît pas », twice | « le son il apparaît pas », twice | The `ne` of the negation. The meaning survives through `pas`, the word does not. |
| `pierre/a-verifier/fr/fr-09-release-plan` (72 s) | « parce que je ne sais pas quoi dire » | « parce que je sais pas quoi dire » | Same: `ne` dropped. |
| `pierre/fr/fr-43-keyboard-priority` (54 s) | « sur Dictus iOS » | « sur DictucyOS » | A product name verbatim got right, garbled. |

Which mode matches the audio on `ne` is not settled by text alone: verbatim may write a `ne`
the speaker swallowed. Either way clean is the one that changes the words between the two, and
Dictus's polish bar is that a word is never removed. The `s'annonce` and `Dictus iOS` cases
do not depend on that question.

Clean also **adds** words verbatim does not have, in 2 dictations: « ouais » (`fr-29`, 5 s),
« Voilà, » (`fr-42`), « qu'il faut aussi » (`fr-42`, which reads like a false start verbatim
left out). Without a reference, whether they were spoken is not known.

English: no content word lost, but on 13 clips that are all TTS, of which 9 carry scripted
fillers. That is no evidence about English spontaneous speech, which the corpus does not have.

## 4. Polish

### #1205 rules

The rules #1205 specifies (hesitation sounds `euh heu hum bah` / `um uh erm hmm`, then immediate
same-word stutters, from the [polish study](https://github.com/getdictus/dictus-ios/blob/0dc82ba073153be15a1afa5ec4080ab15f0ad8ba/docs/research/141-polish-study.md))
are not in the app yet (#1205 is open). Run on each output by `clean_vs_verbatim.py`:

| corpus | words the rules remove from verbatim | from clean | rules(verbatim) and clean differ by |
|---|---|---|---|
| fr, all of dictus-test-voices (56) | 258 | 13 | 86 words |
| fr, scripted fillers (9) | 11 | 2 | 3 words |
| en, scripted fillers (9) | 12 | 0 | 1 word |

On clean the rules have almost nothing left to remove (13 immediate repeats, no hesitation
sound), and they cannot add a word, so they bring nothing back. The 86-word gap is mostly
false starts that clean drops and a same-word rule cannot see (« je vais, je vais »).

### Natural polish (Apple Foundation Models)

The original raw logs were unavailable. We reran `polish-harness show` on 2026-12-19 with
the shipped pipeline and prompt, once per input. Each fixture ID matched a complete result
(60 + 18 in each mode). The parser preserves blank lines and continuation lines up to the
harness outcome marker. None of these 156 outputs contained a line break, so the parser
change alone made no difference on this run. A multiline regression test covers that case.

Counts compare each output with its own input. “Review” counts deleted tokens that are
neither hesitation-only spans nor exact adjacent repeats. It includes restarts and moved
words, so it cannot be read as a count of lost content. Changes count replaced source tokens.

| corpus | input | n | outcomes | hesitations in → out | hesitation-only deletions | adjacent repeats | changed | review | inserted |
|---|---|---|---|---|---|---|---|---|---|
| voices fr | verbatim | 56 | rejectedGuardrail 2, skipped 1, success 53 | 137 → 21 | 93 | 70 | 11 | **116** | 4 |
| voices fr | clean | 56 | rejectedGuardrail 2, success 54 | 0 → 0 | 0 | 0 | 4 | **19** | 1 |
| voices en | verbatim | 4 | success 4 | 0 → 0 | 0 | 0 | 2 | **0** | 0 |
| voices en | clean | 4 | success 4 | 0 → 0 | 0 | 0 | 2 | **0** | 0 |
| fillers fr | verbatim | 9 | success 9 | 9 → 2 | 5 | 4 | 2 | **3** | 0 |
| fillers fr | clean | 9 | rejectedGuardrail 1, success 8 | 0 → 0 | 0 | 6 | 1 | **0** | 0 |
| fillers en | verbatim | 9 | success 9 | 10 → 0 | 7 | 2 | 0 | **11** | 0 |
| fillers en | clean | 9 | success 9 | 0 → 0 | 0 | 6 | 0 | **0** | 0 |

On the same new French voice outputs the old classifier flagged 21 verbatim and 18 clean
tokens for review. The strict test moved another 95 and 1 respectively out of repeats.
The original run reported 23 and 18. Apple FM varies between runs.

No hesitation returned on clean input. On one French clip (`fr-04-smart-modes-thoughts`),
polish cut an eight-token clause from clean that it kept on verbatim. On another it moved
“pas”, counted as a deletion and insertion. On scripted English it dropped “no” in the
correction “two, no, three” on verbatim only. These observations do not establish that
either input mode makes polish safer.

## 5. What would reopen this

- A Cohere model update or a FluidAudio change to the clean prompt: rerun the two engines on the
  same corpus (commands in the bench README) and read the "other" list again.
- English spontaneous recordings in dictus-test-voices: the English half of the bar was met on
  TTS only.
- The fillers clean removes are what the #1205 rules target. The rules reach the hesitation
  sounds and the same-word stutters on verbatim without touching `ne` or a correction, which is
  the route this measurement leaves open.

Parity: the same model and the same prompt token are behind
[dictus-android#545](https://github.com/getdictus/dictus-android/issues/545) and
[dictus-desktop#128](https://github.com/getdictus/dictus-desktop/issues/128).
