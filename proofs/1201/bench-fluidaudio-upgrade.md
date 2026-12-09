## WER (warm pass of the `cached` run)

| language | clips | nemotron@158 | nemotron@186 | parakeet-v3@158 | parakeet-v3@186 |
|---|---|---|---|---|---|
| fr | TTS short (4) | 16.0 % (8/50) | 16.0 % (8/50) | 10.0 % (5/50) | 10.0 % (5/50) |
| fr | TTS long (1) | 3.1 % (7/228) | 3.1 % (7/228) | 82.9 % (189/228) | 76.8 % (175/228) |
| fr | Pierre reading (real mic) (4) | 17.8 % (115/646) | 17.8 % (115/646) | 12.5 % (81/646) | 12.8 % (83/646) |
| fr | all (9) | 14.1 % (130/924) | 14.1 % (130/924) | 29.8 % (275/924) | 28.5 % (263/924) |
| en | TTS short (3) | 5.3 % (2/38) | 5.3 % (2/38) | 5.3 % (2/38) | 5.3 % (2/38) |
| en | TTS long (1) | 0.8 % (2/243) | 0.8 % (2/243) | 0.4 % (1/243) | 0.4 % (1/243) |
| en | all (4) | 1.4 % (4/281) | 1.4 % (4/281) | 1.1 % (3/281) | 1.1 % (3/281) |

## Load, speed, memory (Mac, not an iPhone)

| engine | run | model on disk | load s | footprint after load MB | peak during load MB | first decode RTFx | warm RTFx | warm s, shortest clip | warm s, longest clip | peak during a decode MB | process lifetime peak MB |
|---|---|---|---|---|---|---|---|---|---|---|---|
| nemotron@158 | cached | 665 MB | 2.42 | 58 | 58 | 86x | 91x | 0.07 (3.8 s audio) | 0.94 (85.2 s audio) | 99 | 99 |
| nemotron@186 | cached | 665 MB | 2.42 | 58 | 58 | 79x | 72x | 0.07 (3.8 s audio) | 1.04 (85.2 s audio) | 100 | 100 |
| parakeet-v3@158 | cached | 483 MB | 0.09 | 30 | 30 | 90x | 95x | 0.06 (3.8 s audio) | 1.29 (85.2 s audio) | 51 | 52 |
| parakeet-v3@186 | cached | 483 MB | 0.10 | 30 | 30 | 114x | 115x | 0.04 (3.8 s audio) | 1.17 (85.2 s audio) | 74 | 74 |
