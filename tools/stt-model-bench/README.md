# STT model bench (#1164)

**Study tool, never shipped.** Nothing in `Dictus.xcodeproj`, `DictusCore` or CI
references this directory. Findings: [`docs/research/1164-cohere-transcribe-2-nano.md`](../../docs/research/1164-cohere-transcribe-2-nano.md).

Decodes the French and English clips of dictus-test-voices that have a reference
transcript (13 clips, listed in the study) with one engine per process, and records
what the engine downloads, its load time, the process memory (`phys_footprint`,
sampled every 10 ms) and each decode's time. Each clip is decoded twice: `first`
right after the load, `warm` again. `score.py` scores the `warm` text and prints the
tables.

| `--engine` | build | what runs |
|---|---|---|
| `whisper-small` | either | WhisperKit 0.18.0, `openai_whisper-small`, `WhisperKitEngine.transcribe`'s options, language forced |
| `parakeet-v3` | `FLUIDAUDIO_VERSION=0.15.8` | FluidAudio 0.15.8 as in DictusApp, first pass of `ParakeetEngine.transcribe` (no #623 drift retry) |
| `nano` | default (FluidAudio 0.18.6) | Cohere Transcribe 2.0 Nano, FluidInference `q8`, `CoherePipeline.transcribeLong`, language forced |
| `nano-auto` | default | the same, language left to the model |

`--lid <tsv>` (Nano only) runs the language-slot probe on every clip of the corpus,
all languages.

## Run

```bash
cd tools/stt-model-bench
swift build -c release --scratch-path /tmp/stt-bench/spm-186
FLUIDAUDIO_VERSION=0.15.8 swift build -c release --scratch-path /tmp/stt-bench/spm-158
A=/tmp/stt-bench/spm-186/release/stt-model-bench
P=/tmp/stt-bench/spm-158/release/stt-model-bench
C=~/dev/dictus-test-voices; M=/tmp/stt-bench/models; O=/tmp/stt-bench/out; mkdir -p $M $O
# first-ever = download + first Core ML preparation; cached = a later launch
$A --engine nano --run first-ever --corpus $C --models $M --out $O/nano-first-ever.tsv
$A --engine nano --run cached --corpus $C --models $M --out $O/nano-cached.tsv --lid $O/nano-lid.tsv
$A --engine nano-auto --run cached --corpus $C --models $M --out $O/nano-auto-cached.tsv
$P --engine parakeet-v3 --run first-ever --corpus $C --models $M --out $O/parakeet-first-ever.tsv
$P --engine parakeet-v3 --run cached --corpus $C --models $M --out $O/parakeet-cached.tsv
$A --engine whisper-small --run first-ever --corpus $C --models $M --out $O/whisper-first-ever.tsv
$A --engine whisper-small --run cached --corpus $C --models $M --out $O/whisper-cached.tsv
python3 -I score.py $C $O/*-first-ever.tsv $O/*-cached.tsv --lid $O/nano-lid.tsv
rm -r /tmp/stt-bench   # ~1.5 GB of models
```

Models download into `--models`, never into FluidAudio's or WhisperKit's shared
caches. The corpus is read in place, never copied. Building writes a
`Package.resolved` for whichever FluidAudio version was built last; do not commit it.

## Limits

- macOS: memory and speed are a Mac's (M-series, Neural Engine), not an iPhone's. On
  a Mac the weights the Neural Engine holds are not in the process footprint.
- `first-ever` load time includes the download, so it depends on the network.
- TTS voices and one human speaker; 13 scored clips, 1,205 reference words.
