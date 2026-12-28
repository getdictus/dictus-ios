# Proofs for #1431: Wikimedia credit in the Licenses screen

Not product code, not for merge.

- **Head built:** `f348bb9c767faff78c8b2798c38b908e28eb2f85` (`fix/1430-wikimedia-licenses`), Debug, unmodified. The app's and the keyboard's `DictusBuildInfo.plist` both read `f348bb9c7`.
- **Simulator:** iPhone 17, iOS 26.5 (23F77), French, Xcode 27.3.
- **Screen:** Réglages > Licences, scrolled to the end. The status bar is a fixed override.

| | Light | Dark |
|---|---|---|
| 1. Whole "Wikidata" entry, start of "Wikimedia projects" | ![](1431/light-1-wikidata.png) | ![](1431/dark-1-wikidata.png) |
| 2. End of "Wikidata", whole "Wikimedia projects" entry, down to "in the Dictus repository." | ![](1431/light-2-wikimedia-projects.png) | ![](1431/dark-2-wikimedia-projects.png) |

In image 1 the tab bar covers part of the last lines; image 2 shows those lines in full.

## The 21 entries, in screen order

Read from the running app's accessibility tree (title, author, link text):

```
1 | DeviceKit | Dennis Weissmann | https://github.com/devicekit/DeviceKit
2 | Dictus | PIVI Solutions | https://github.com/getdictus/dictus-ios
3 | DM Sans | The DM Sans Project Authors | https://github.com/googlefonts/dm-fonts
4 | English word frequencies (count_1w.txt) | Peter Norvig | https://norvig.com/ngrams/
5 | FluidAudio | NVIDIA Corporation | https://github.com/FluidInference/FluidAudio
6 | FrequencyWords | Hermit Dave | https://github.com/hermitdave/FrequencyWords
7 | German wordlist | Markus Enzenberger and contributors | https://github.com/enz/german-wordlist
8 | giellakbd-ios | UiT The Arctic University of Norway | https://github.com/divvun/giellakbd-ios
9 | Google Books Ngram | Google | https://storage.googleapis.com/books/ngrams/books/datasetsv3.html
10 | Google Books Ngram Corpus | Google Books / orgtre frequency extracts | https://github.com/orgtre/google-books-ngram-frequency
11 | Grammalecte (dictionnaire français) | Olivier R. and contributors | https://grammalecte.net
12 | Hex | Christopher Langton | https://github.com/anomalyco/hex
13 | Lexique 3.83 | Boris New and Christophe Pallier | http://www.lexique.org
14 | Nemotron 3.5 ASR | NVIDIA Corporation | https://huggingface.co/nvidia/nemotron-3.5-asr-streaming-0.6b
15 | RLA-ES (diccionario español) | Santiago Bosio and contributors | https://github.com/sbosio/rla-es
16 | SCOWL | Kevin Atkinson | http://wordlist.aspell.net
17 | Unicode emoji data and CLDR | Unicode, Inc. | https://cldr.unicode.org
18 | VivaDicta | Anton Novoselov | https://github.com/n0an/VivaDicta
19 | WhisperKit | Argmax, Inc. | https://github.com/argmaxinc/WhisperKit
20 | Wikidata | Wikidata contributors | https://www.wikidata.org
21 | Wikimedia projects | Wikimedia contributors | https://dumps.wikimedia.org/other/cirrussearch/
```
