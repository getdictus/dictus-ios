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
  (lowercase, punctuation stripped). Every word verbatim has and clean does not is sorted into
  a hesitation sound, a repeat (each of its words is also said right before or after, so the
  text keeps it: stutters, false starts), a changed word, or **other**: a candidate content word
  lost. Every "other" and "changed" case was then read in context; the counts below are after
  that reading.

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
(« est, décalée »). A hesitation the model mishears as a word (`eux`, twice in French) stays
in both modes.

### Words verbatim has and clean does not, after reading each case

| language | corpus | hesitation sounds | repeats, false starts | **content words lost or changed** | words clean adds |
|---|---|---|---|---|---|
| fr | Pierre spontaneous (47) | 110 | 195 ¹ | **6, in 4 dictations** | 5, in 2 dictations |
| fr | Pierre reading (4) | 2 | 2 ¹ | 0 | 0 |
| fr | TTS, ElevenLabs (5) | 0 | 0 | 0 | 0 |
| fr | scripted fillers (9) | 8 | 0 | 0 (`euh` read as `eux` once) | 0 |
| en | TTS, ElevenLabs (4) | 0 | 0 | 0 | 0 |
| en | scripted fillers (9) | 11 ² | 2 | 0 | 0 |

¹ Includes the script's "other" cases that are stutters on reading: `inter inter interopérabilité`,
`un deux un deuxième`. ² One is `ah`, the model's spelling of a scripted `uh`.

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

`polish-harness show` (DictusCore), the shipped pipeline and prompt, per-language path, one run
per input. "Removed" is against the polish's own input.

| input | language | inputs | outcomes | hesitations in → out | content words polish removed | words polish added |
|---|---|---|---|---|---|---|
| verbatim | fr | 56 | 52 success, 3 guardrail, 1 skipped | 137 → 23 | 23 | 3 |
| clean | fr | 56 | 55 success, 1 guardrail | 0 → 0 | 18 | 1 |
| verbatim | en | 4 | 4 success | 0 → 0 | 0 | 0 |
| clean | en | 4 | 4 success | 0 → 0 | 0 | 0 |
| verbatim | fr + en, scripted fillers | 18 | 18 success | 19 → 3 | 4 ³ | 0 |
| clean | fr + en, scripted fillers | 18 | 17 success, 1 guardrail | 0 → 0 | 0 | 0 |

³ All on English: « I don't ah » before « I don't want » (a false start and a hesitation the script
counts together), and the « no » of « add two, no, three rows », which the polish dropped from
verbatim and kept from clean.

On clean input the polish brings no hesitation back and removes fewer content words in total.
It is not uniformly safer: on `pierre/fr/fr-04-smart-modes-thoughts` it cut a 7-word clause
from the clean transcript that it kept from verbatim. Apple FM is not deterministic and this is
one run, so that case says the polish's own risk is unchanged by clean, not that clean causes it.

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
