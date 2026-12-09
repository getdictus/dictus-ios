## WER (warm pass of the `cached` run)

| language | clips | nano | parakeet-v3 | whisper-turbo |
|---|---|---|---|---|
| fr | TTS short (4) | 14.0 % (7/50) | 10.0 % (5/50) | 14.0 % (7/50) |
| fr | TTS long (1) | 1.8 % (4/228) | 76.8 % (175/228) | 0.9 % (2/228) |
| fr | Pierre reading (real mic) (4) | 4.3 % (28/646) | 12.8 % (83/646) | 8.8 % (57/646) |
| fr | all (9) | 4.2 % (39/924) | 28.5 % (263/924) | 7.1 % (66/924) |
| en | TTS short (3) | 7.9 % (3/38) | 5.3 % (2/38) | 2.6 % (1/38) |
| en | TTS long (1) | 0.4 % (1/243) | 0.4 % (1/243) | 0.4 % (1/243) |
| en | all (4) | 1.4 % (4/281) | 1.1 % (3/281) | 0.7 % (2/281) |

## Load, speed, memory (Mac, not an iPhone)

| engine | run | model on disk | load s | footprint after load MB | peak during load MB | first decode RTFx | warm RTFx | warm s, shortest clip | warm s, longest clip | peak during a decode MB | process lifetime peak MB |
|---|---|---|---|---|---|---|---|---|---|---|---|
| nano | cached | 530 MB | 1.10 | 21 | 34 | 45x | 45x | 0.13 (3.8 s audio) | 1.74 (85.2 s audio) | 195 | 195 |
| nano | first-ever | 530 MB | 75.38 | 35 | 76 | 44x | 45x | 0.13 (3.8 s audio) | 1.75 (85.2 s audio) | 218 | 218 |
| parakeet-v3 | cached | 483 MB | 0.10 | 30 | 30 | 114x | 115x | 0.04 (3.8 s audio) | 1.17 (85.2 s audio) | 74 | 74 |
| parakeet-v3 | first-ever | 483 MB | 97.14 | 46 | 75 | 95x | 86x | 0.12 (3.8 s audio) | 1.38 (85.2 s audio) | 62 | 75 |
| whisper-turbo | cached | 646 MB | 5.60 | 35 | 161 | 17x | 17x | 0.47 (3.8 s audio) | 4.89 (85.2 s audio) | 355 | 355 |
| whisper-turbo | first-ever | 646 MB | 198.18 | 289 | 760 | 18x | 20x | 0.48 (3.8 s audio) | 4.40 (85.2 s audio) | 595 | 760 |
