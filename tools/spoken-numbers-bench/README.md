# Spoken-numbers bench (#1068)

Runs `SpokenNumbers` (DictusCore) on what Parakeet v3 and Nemotron 3.5 actually write for
the French and English clips of `dictus-test-voices`, and counts the clips it changed,
improved and damaged. The goal it checks: no Parakeet output damaged.

## Run

```bash
cd tools/spoken-numbers-bench
swift build -c release --scratch-path /tmp/spoken-numbers-bench/spm
B=/tmp/spoken-numbers-bench/spm/release/spoken-numbers-bench
$B transcribe --corpus ~/dev/dictus-test-voices --engine parakeet-v3 --out /tmp/spoken-numbers-bench/parakeet.tsv
$B transcribe --corpus ~/dev/dictus-test-voices --engine nemotron --out /tmp/spoken-numbers-bench/nemotron.tsv
$B score --verdicts verdicts.tsv --changes /tmp/spoken-numbers-bench/changes.tsv \
    /tmp/spoken-numbers-bench/parakeet.tsv /tmp/spoken-numbers-bench/nemotron.tsv
```

`transcribe` takes under a minute per engine on an M-series Mac, model load included. It
reads FluidAudio's model cache and never downloads Nemotron. `score` takes well under a
second and prints the summary table. `--changes` writes one row per changed clip, with the
changed words only ("quatorze → 14").

Keep the transcripts outside the repository. Most of the corpus is Pierre's own voice, and
`verdicts.tsv` keys each verdict by a hash of the converted text for the same reason. A
verdict whose hash no longer matches counts as `unjudged`: any change to the pass that
changes an output has to be judged again.

## What it runs

- FluidAudio 0.15.8, the version DictusApp resolves.
- Parakeet: the first pass of `ParakeetEngine.transcribe`. The drift retry (#623) is not run.
- Nemotron: the session of `NemotronEngine.transcribe` (reset, forced language prompt,
  process, finish). It loads `nemotron-multilingual/multilingual/2240ms` when cached and
  falls back to `latin/2240ms`, logging the path. The first capture used `latin`, the only
  one cached on that Mac; the app ships `multilingual`.
- Every text goes through `NonSpeechMarkers.spokenText`, as in `TranscriptionService`, then
  through `SpokenNumbers.converted(_:languageCode:)` with the clip's language.

## Verdicts

`improved`: the converted words read as the written form of what was said (the clip's
reference text when it has one). `damaged`: a word that should have stayed a word, or a
wrong value. `neutral`: neither.

## Limits

- 60 clips, 56 French. Four English clips is too few to say anything about English.
- Parakeet already writes almost every number in digits, so on its outputs the bench mostly
  checks that the pass leaves them alone.
- TTS clips and read texts have more numbers than everyday dictation.
