# STT model bench (#1164, #1268)

**Study tool, never shipped.** Nothing in `Dictus.xcodeproj`, `DictusCore` or CI
references this directory. Findings: [`docs/research/1164-cohere-transcribe-2-nano.md`](../../docs/research/1164-cohere-transcribe-2-nano.md),
[`docs/research/1268-cohere-clean-mode.md`](../../docs/research/1268-cohere-clean-mode.md).

Decodes the French and English clips of dictus-test-voices that have a reference
transcript (13 clips, listed in the study) with one engine per process, and records
what the engine downloads, its load time, the process memory (`phys_footprint`,
sampled every 10 ms) and each decode's time. Each clip is decoded twice: `first`
right after the load, `warm` again. `score.py` scores the `warm` text and prints the
tables.

| `--engine` | build | what runs |
|---|---|---|
| `whisper-small` | either | WhisperKit 0.18.0, `openai_whisper-small`, `WhisperKitEngine.transcribe`'s options, language forced |
| `whisper-turbo` | either | the same, `openai_whisper-large-v3-v20240930_turbo_632MB` (the app's Turbo) |
| `parakeet-v3` | either | first pass of `ParakeetEngine.transcribe` (no #623 drift retry) |
| `nemotron` | either | `NemotronEngine`'s session (reset, language forced, process, finish), multilingual 2240 ms |
| `nano` | default (FluidAudio 0.18.6) | Cohere Transcribe 2.0 Nano, FluidInference `q8`, the files the app downloads, `CoherePipeline.transcribeLong`, language forced |
| `nano-auto` | default | the same, language left to the model |
| `nano-raw` | default | FluidAudio's text untouched, without `CohereNanoCapRecovery` or its `DecodeLoopGuard`: a capped window keeps its dropped tail, a loop stays visible |
| `nano-clean` | default | `nano` with Cohere's clean transcript mode (`transcriptMode: .clean`) instead of the verbatim default the app uses (#1268) |

`nano` and `nano-auto` decode as `CohereNanoEngine` does: a dictation whose 35 s windows
ran out of decode budget is decoded again in shorter pause-aligned pieces
(`CohereNanoCapRecovery`, DictusCore). Each decode prints `capped raw=… firstPass=… left=…
decodes=… loopCuts=…` on stderr; `raw` counts every capped window FluidAudio reported, and
is the only figure `nano-raw` prints.

Parakeet v3 and Nemotron run on both builds: FluidAudio 0.15.8 is what DictusApp resolved
before #1164 (pin `upToNextMinorVersion` from 0.15.7, whose latest release is 0.15.8),
0.18.6 what it resolves since. The two runs are the upgrade's regression check, and are
scored as separate columns.

`--lid <tsv>` (Nano only) runs the language-slot probe on every clip of the corpus,
all languages.

`--unreferenced` (#1268) also decodes the French and English clips without a reference
transcript (Pierre's spontaneous dictations, where the fillers are). `score.py` leaves them out
of the WER; `clean_vs_verbatim.py` compares two runs on them word by word.

## Run

```bash
cd tools/stt-model-bench
swift build -c release --scratch-path /tmp/stt-bench/spm-186
FLUIDAUDIO_VERSION=0.15.8 swift build -c release --scratch-path /tmp/stt-bench/spm-158
A=/tmp/stt-bench/spm-186/release/stt-model-bench
P=/tmp/stt-bench/spm-158/release/stt-model-bench
C=~/dev/dictus-test-voices; M=/tmp/stt-bench/models; O=/tmp/stt-bench/out; mkdir -p $M $O
# first-ever = download + first Core ML preparation; cached = a later launch.
# Every engine runs first-ever before cached, so no cached load includes a download.
$A --engine nano --run first-ever --corpus $C --models $M --out $O/nano-first-ever.tsv
$A --engine nano --run cached --corpus $C --models $M --out $O/nano-cached.tsv --lid $O/nano-lid.tsv
$A --engine nano-auto --run cached --corpus $C --models $M --out $O/nano-auto-cached.tsv
$A --engine whisper-small --run first-ever --corpus $C --models $M --out $O/whisper-first-ever.tsv
$A --engine whisper-small --run cached --corpus $C --models $M --out $O/whisper-cached.tsv
$A --engine whisper-turbo --run first-ever --corpus $C --models $M --out $O/turbo-first-ever.tsv
$A --engine whisper-turbo --run cached --corpus $C --models $M --out $O/turbo-cached.tsv
python3 -I score.py $C $O/*-first-ever.tsv $O/*-cached.tsv --lid $O/nano-lid.tsv

# Upgrade check. The same model files serve both builds; the first-ever runs download them.
$P --engine parakeet-v3 --run first-ever --corpus $C --models $M --out $O/up-parakeet-first-ever.tsv
$P --engine nemotron --run first-ever --corpus $C --models $M --out $O/up-nemotron-first-ever.tsv
$P --engine parakeet-v3 --run cached --corpus $C --models $M --out $O/up-parakeet-158.tsv
$A --engine parakeet-v3 --run cached --corpus $C --models $M --out $O/up-parakeet-186.tsv
$P --engine nemotron --run cached --corpus $C --models $M --out $O/up-nemotron-158.tsv
$A --engine nemotron --run cached --corpus $C --models $M --out $O/up-nemotron-186.tsv
# `@<label>` keeps each build in its own column instead of pooling them.
python3 -I score.py $C $O/up-parakeet-158.tsv@0.15.8 $O/up-parakeet-186.tsv@0.18.6 \
  $O/up-nemotron-158.tsv@0.15.8 $O/up-nemotron-186.tsv@0.18.6

# Capped windows: a 71 s dense French dictation, decoded without and with the recovery.
D=/tmp/stt-bench/dense; dense/make-corpus.sh $D
$A --engine nano-raw --run cached --corpus $D --models $M --out $O/dense-raw.tsv
$A --engine nano --run cached --corpus $D --models $M --out $O/dense-nano.tsv
python3 -I score.py $D $O/dense-raw.tsv $O/dense-nano.tsv
# Clean vs verbatim (#1268): the same clips in both modes, plus a scripted filler set.
F=/tmp/stt-bench/fillers; fillers/make-corpus.sh $F
$A --engine nano --run cached --corpus $C --models $M --out $O/voices-nano.tsv --unreferenced
$A --engine nano-clean --run cached --corpus $C --models $M --out $O/voices-nano-clean.tsv --unreferenced
$A --engine nano --run cached --corpus $F --models $M --out $O/fillers-nano.tsv
$A --engine nano-clean --run cached --corpus $F --models $M --out $O/fillers-nano-clean.tsv
python3 -I clean_vs_verbatim.py report $C $O/voices-nano.tsv $O/voices-nano-clean.tsv --label voices
python3 -I clean_vs_verbatim.py report $F $O/fillers-nano.tsv $O/fillers-nano-clean.tsv --label fillers
# The shipped Natural polish on both outputs (Apple Intelligence on, from DictusCore/).
(cd ../../DictusCore && swift build -c release --product polish-harness --scratch-path /tmp/stt-bench/dc)
for name in voices fillers; do
  corpus=$C
  if [ "$name" = fillers ]; then corpus=$F; fi
  fx=$O/fx-$name
  python3 -I clean_vs_verbatim.py fixtures "$corpus" "$O/$name-nano.tsv" "$O/$name-nano-clean.tsv" "$fx"
  for mode in verbatim clean; do
    /tmp/stt-bench/dc/release/polish-harness show "$fx/$mode.json" > "$fx/show-$mode.txt"
  done
  python3 -I clean_vs_verbatim.py polish "$corpus" "$O/$name-nano.tsv" "$O/$name-nano-clean.tsv" \
    "$fx/show-verbatim.txt" "$fx/show-clean.txt"
done
rm -r /tmp/stt-bench   # ~4 GB of models
```

Models download into `--models`, never into FluidAudio's or WhisperKit's shared
caches. The corpus is read in place, never copied. Building writes a
`Package.resolved` for whichever FluidAudio version was built last; do not commit it.

## Limits

- macOS: memory and speed are a Mac's (M-series, Neural Engine), not an iPhone's. On
  a Mac the weights the Neural Engine holds are not in the process footprint.
- `first-ever` load time includes the download, so it depends on the network.
- TTS voices and one human speaker; 13 scored clips, 1,205 reference words. No English
  human recording, so English fillers exist only in the scripted `say` set (#1268). The dense
  clip is a TTS voice read faster than people speak, to reach the cap on purpose.
