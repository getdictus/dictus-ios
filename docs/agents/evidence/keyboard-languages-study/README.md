# Keyboard languages and on-device autocorrect model: study (2026-12-09)

Study only, no code. Requested by Titus with Pierre's go-ahead (2026-12-09), for work after 2.2.
Issues read: #631, #632, #608, #996, #1011, #1009, #1015.

Snapshots read:

- Hex `dev` @ [`b4d16780`](https://github.com/anomalyco/hex/tree/b4d167802098db1c8cd91184900fb88ff6d7e1a0) (MIT)
- FluidVoice `main` (GPL-3.0, ideas only)
- Dictus `develop` @ `768c86b6`

Starting point: Titus's reading notes, `pilotage/etudes/hex-fluidvoice-0912.md`, which are not repeated here. This study checks the points those notes left unverified, then plans the work for Dictus.

## TL;DR

- **Hex keyboard:** 21 languages, 3 more letter layouts per language and 8 bundled typing models. Its `.hextm` files are the same format as ours (HXTM v3, byte-checked), so `it`, `pt`, `pl` and `nb` drop in as they are, with attribution.
- **Hex layouts are Swift code, not data:** they must be ported by hand. That is easy: rows plus long-press lists.
- **FluidVoice:** no keyboard, no layouts, no word lists. Its "dictionary" is custom dictation vocabulary.
- **Cost of a new language:** a Latin language with Hex data costs about **3–5 dev days**. A Cyrillic language costs about **8–12 days**. In both cases a native-speaker check sets the pace (estimates, see §2).
- **Proposed order:**
  1. Swiss-French QWERTZ (#608), a layout only;
  2. Italian;
  3. Portuguese (BR);
  4. Russian, with Ukrainian behind it (#632);
  5. Polish;
  6. Dutch.
- **Hex's new model is `HexTypingLM-38M`:**
  - 37.4 M parameters, Core ML int8 at 34.8 MB (fp16 at 69.5 MB);
  - 23 languages, **French included** (8 % of training);
  - trained from scratch on permissively licensed data only.
- **What it changes:** it is a better first candidate for #996 than Qwen2.5-0.5B (491 MB) or SmolLM2-135M. #1011's port should be refreshed with Hex's decoder fixes from the last two weeks.

## 1. Hex and FluidVoice: languages, layouts, word data

### 1.1 Hex: 21 keyboard languages

The list is in [`KeyboardLanguage.swift`](https://github.com/anomalyco/hex/blob/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/HEXShared/FullKeyboard/KeyboardLanguage.swift).

| Language | Layout(s) | Typing model bundled | Word validity / spelling | Source and licence of the word data |
|---|---|---|---|---|
| en | QWERTY | `en.hextm` + `.names`, `.spellings`, `.valid`, `.hxkg` | SCOWL + Hex lists | Google Books Ngram v3 (CC BY 3.0), SCOWL (permissive notice), Leipzig news 2023–25 (CC BY 4.0) |
| fr, fr-CA, fr-CH | AZERTY, Canadian QWERTY, Swiss QWERTZ | `fr.hextm`, `fr.valid`, `fr.capitals` | Hex's own (#2404), not the phone's | Google Books Ngram v3 (CC BY 3.0) only |
| es | QWERTY | `es.hextm` | RLA-ES Hunspell | Google Books (CC BY 3.0) + RLA-ES (MPL 1.1) |
| de | QWERTZ | `de.hextm`, `de.capitals` | — | Google Books (CC BY 3.0); spatial autocorrect off by default (#2161) |
| it | QWERTY | `it.hextm`, `it.valid`, `it.capitals` | Hex's own | Google Books (CC BY 3.0) only |
| pt (BR first) | QWERTY | `pt.hextm`, `pt.valid`, `pt.capitals` | Hex's own | Leipzig news/web corpora + ParlaIbero BR/PT (both CC BY 4.0 per Hex) |
| pl | QWERTY | `pl.hextm`, `pl.validb`, `pl.capitals` | Hex's own (#2423) | NKJP n-grams (CC BY, no version), ParlaMint 5.0 (CC BY 4.0), PoliMorf (BSD-2) |
| nb | QWERTY (Norwegian) | `nb.hextm`, `nb.valid` | Norsk ordbank | Nasjonalbiblioteket n-grams (CC0) + Norsk ordbank (CC BY 4.0) |
| sv, nl, cs, sk, hu, ro, el, sr-Latn | Apple's grid for each | **none** | **the iPhone's `UITextChecker` dictionary** | none shipped |
| ru, uk | ЙЦУКЕН (Apple's; Ukrainian follows the iOS version's rows) | **none** | iPhone dictionary | none shipped |
| ko | Dubeolsik + Hangul composer | none | none (Labs) | — |

Notes:

- Users can pick QWERTY, QWERTZ, AZERTY or Dvorak per language (#2172).
- Accents sit on long-press keys, in `AccentCatalog`. Per-language typing rules live in their own files: `FrenchTyping`, `CzechTyping`, `GreekTyping`, `GermanCapitals`.

**Format:**

- **Layouts are Swift.** `letterRows(_:)` returns `[[String]]` per language and letter layout, alongside the long-press lists, two-letter word lists and spell-check locale chains. No separate data file.
- **Word data is binary and memory-mapped:**
  - `.hextm` (HXTM v3): words, frequencies and informative word pairs, about 3.6 MB each;
  - `.valid` (sorted NFC lines);
  - `.capitals` (word, then capital share).
- **Builders:** `ios/scripts/build-typing-model.py`, `build-german-capitals.py`, `pack-valid-words.py`, and `android/benchmark/typing/build-valid-words.py`.
- **Attributions:** [`ios/docs/acknowledgements.md`](https://github.com/anomalyco/hex/blob/b4d167802098db1c8cd91184900fb88ff6d7e1a0/ios/docs/acknowledgements.md).

**Key point:** Hex has real typing data for 8 languages only. For the 10 others it relies on the iPhone's own spell checker: no spatial model, no word pairs. Dictus already reads that checker (`AppleDictionaryWords`), so this cheap path is also open to us.

### 1.2 FluidVoice: no keyboard

- `altic-dev/FluidVoice` (GPL-3.0, 1,773 files) has no keyboard, layout or word list.
- Its "Dictionary" files (`DictionaryCorrection*`, `BuiltInDictionary`) are custom dictation vocabulary, learned from audio.
- Its languages are the speech engines' languages, in `VoiceEngineLanguageCatalog.swift`: Apple Speech, Whisper, Parakeet, Nemotron, Cohere.
- The iOS app is TestFlight only, with no public code.
- **Nothing to reuse for the keyboard.**

### 1.3 Can Dictus take Hex's layouts and dictionaries as they are?

| Asset | As is? | Why |
|---|---|---|
| `it.hextm`, `pt.hextm`, `pl.hextm`, `nb.hextm` | **Yes** | Same HXTM v3 header as ours (`48 58 54 4d 03 00 00 00`, checked on all 8 Hex files and our 4); our `SpatialDecoder` reads them unchanged, as `es.hextm` already proves (#1074) |
| `it.capitals`, `pt.capitals`, `pl.capitals`, `fr.capitals` | Yes, with a reader | Same format as our `de.capitals`; Dictus reads it for German only today |
| `it.valid`, `pt.valid`, `fr.valid` | Yes, with a small port | Needs Hex's `HexWordList` reader (#2404), MIT |
| `pl.validb` | Port needed | Packed format (`pack-valid-words.py`) |
| Layouts (rows, long presses) | **Port by hand** | Swift inside Hex's own types. The content is small and copyable with the MIT notice; our `KeyboardLayoutData` / `KeyboardLayouts.swift` have their own shape |
| Licences | Attribution required | CC BY 3.0 / 4.0 entries go in Réglages › Licences, as done for es/de. No new MPL file for it/pt/pl/nb. Leipzig's CC BY 4.0 is as Hex states it; not re-checked on Leipzig's site (JS page) |

**Side finding:** our `en.hextm` (`14370569…`) is an older copy of Hex's (now `77d9d93d…`). Hex has since added contractions, chat and tech words (#2408), plus names, days and newer words (#2973). Refreshing it is a one-file change.

## 2. What adding a language takes in Dictus, and the cost

The pipeline is [`docs/agents/language-onboarding.md`](https://github.com/getdictus/dictus-ios/blob/develop/docs/agents/language-onboarding.md) plus `tools/onboard_language.py`. Each step's cost is an estimate from the German (#109, #1075) and Spanish (#1074) launches, not a measurement.

| Piece | What | Latin, Hex data exists (it, pt, pl) | Latin, no Hex data (nl) | Cyrillic (ru, uk) |
|---|---|---|---|---|
| `SupportedLanguage` + `Languages/<Lang>.swift` | Profile: names, accent map, contractions; overrides empty (ADR 0001) | 0.5 d | 0.5 d | 1 d (е/ё decision) |
| Layout | Grid, long presses, proximity table, #954 geometry | 0.5 d (QWERTY + accents) | 0.5 d | 2 d (new ЙЦУКЕН grid, 11–12 keys per row, width on the smallest iPhone) |
| Frequency JSON + spellcheck trie | `curate_<code>_dictionary.py` → `dict_builder.py` | 1 d | 1 d | 1.5 d (pipeline never run on Cyrillic) |
| N-grams | `ngram_builder.py` (OpenSubtitles, Google Books, Wikimedia) | 0.5 d | 1 d | 1.5 d |
| Spatial + swipe model `.hextm` | Copy Hex's, or `build-typing-model.py` | 0.1 d (copy) | 1–2 d (Leipzig/other counts; Google Books v3 has no Dutch) | 1.5 d (Google Books v3 has Russian; needs a permissive word list) |
| Bench corpus (#954/#978) | Typed run and typo run | 1 d | 1 d | 1 d |
| Dictation | Language already in the models (table below) | 0 | 0 | 0 |
| Polish prompts (Natural + Repair) | Iris's area; only where Apple FM supports the language | Iris | Iris | Iris (Apple FM support for ru: not verified) |
| Licences screen, smoke test, CI | | 0.5 d | 0.5 d | 0.5 d |
| **Total, keyboard side** | | **≈ 3–4 d** | **≈ 5–6 d** | **≈ 9–10 d** |
| Native-speaker validation | Required before shipping (ADR 0001, #631) | external | external | external |

Other costs per language:

- **App bundle:** about **+12 MB**. German today: `de_*` json, trie and n-grams + `.hextm` + `.capitals`. The files are memory-mapped, so this is not resident memory.
- **App UI translation:** optional and separate. The German + Spanish app localization (#898) was about 9k lines.

**Dictation coverage today** (`ModelLanguageSupport.swift`, `CohereNanoLanguage.swift`):

| Language | Parakeet v3 (25) | Nemotron 3.5 (28) | Cohere nano (14) | Whisper (~99) |
|---|---|---|---|---|
| it | ✓ | ✓ | ✓ | ✓ |
| pt | ✓ | ✓ | ✓ | ✓ |
| pl | ✓ | ✓ | ✓ | ✓ |
| nl | ✓ | ✓ | ✓ | ✓ |
| ru | ✓ | ✓ | — | ✓ |
| uk | ✓ | ✓ | — | ✓ |
| fa (#633) | — | — | — | ✓ (limited tier) |

## 3. Proposed order

| # | Language | Demand received | Dictation | Hex data | Effort | Why here |
|---|---|---|---|---|---|---|
| 1 | **Swiss French QWERTZ (#608)** | Yes: one user, with a screenshot | n/a (French) | Layout `fr-CH` (Apple's French Suisse) | ≈ 1–2 d | Layout only, French engine unchanged; Hex's `fr-CH` rows are the reference |
| 2 | **Italian** | None recorded | 4/4 models | `it.hextm` + `.valid` + `.capitals` (CC BY 3.0) | ≈ 3 d | QWERTY, all data free and drop-in, large market, in Apple FM and HexTypingLM |
| 3 | **Portuguese (BR, then PT)** | None recorded | 4/4 | `pt.*` (CC BY 4.0) | ≈ 3–4 d | Same as Italian; BR/PT spelling split already handled by Hex's data |
| 4 | **Russian, then Ukrainian (#632)** | Yes: TestFlight 1.9.0 | Parakeet, Nemotron, Whisper | Layout only, no typing model | ≈ 9–10 d, then +3 d for uk | Only real non-French demand. Blocked first on #631's open decision: can a language ship without polish (Apple FM ru: not verified)? Needs a native validator |
| 5 | Polish | None | 4/4 | `pl.*` (CC BY, BSD-2) | ≈ 4 d | Cheap data, but no demand and no polish |
| 6 | Dutch | None | 4/4 | none (iPhone dictionary only) | ≈ 5–6 d | No Google Books data |
| — | Persian (#633), CJK, Korean | #633: one email | Whisper only | — | separate project | RTL or an input method |

**Note on demand:** the only language requests on record are Russian (#632, TestFlight), Persian (#633, email) and Swiss-French QWERTZ (#608). Spanish and German are already shipped. Ranks 2, 3, 5 and 6 rest on market size, model coverage and effort, not on received requests.

## 4. Autocorrect: Hex's last two months and its local model

### 4.1 What changed in Hex (2026-10-09 → 2026-12-09, merged)

| PR | Date | What | For Dictus |
|---|---|---|---|
| [#3499](https://github.com/anomalyco/hex/pull/3499) | 12-06 | Labs › Smart context autocorrect: HexTypingLM-38M reranks readings at space; replaces a real word only past the decoder margin **and** 3.0 nats of model preference; fixes the previous word once the next is in | Design reference for #996 |
| [#3531](https://github.com/anomalyco/hex/pull/3531) | 12-07 | Model **on by default** for new users in 1.0.6 (≥ 5 GB RAM, Full Access), Wi-Fi-only auto-download in the app | Shows Hex trusts it in production |
| [#3587](https://github.com/anomalyco/hex/pull/3587) | 12-09 | Neural next-word in the 3-slot strip, from logits computed once per word boundary (no per-key Core ML call) | #996's next-word target |
| [#3532](https://github.com/anomalyco/hex/pull/3532) | 12-07 | Sentence-aware swipe with the same model | Later, for #948 |
| [#3488](https://github.com/anomalyco/hex/pull/3488) | 12-06 | Policy "H1": **−71 % clean false autocorrections**; URLs, handles and code untouched; context-relaxed margin 5.5 vs 7.0 nats | Port into our `SpatialDecoder` policy (#1011 follow-up) |
| [#3489](https://github.com/anomalyco/hex/pull/3489) | 12-06 | Shared `no_std` Rust decoder + JSONL oracle: 650 blind cases, 79.2 % → 92.9 % exact sentences | Their eval suite could feed our #954 bench |
| [#3485](https://github.com/anomalyco/hex/pull/3485) | 12-06 | One-shot keep, async suggestions, per-key tap Gaussians | Decoder refresh |
| [#3626](https://github.com/anomalyco/hex/pull/3626) | 12-08 | Short words stay correctable (`js`, `jt`, `jn`): `UITextChecker` accepts any capitalised 2-letter pair, so Hex stopped trusting it | Same root cause as the 17 pairs found at 23595b70 (`zq` → `Zq`) |
| [#3664](https://github.com/anomalyco/hex/pull/3664) | 12-09 | Strip flashing, cross-row autocorrect restored, mid-word hardening | Decoder refresh |
| [#3136](https://github.com/anomalyco/hex/pull/3136), [#3415](https://github.com/anomalyco/hex/pull/3415), [#3407](https://github.com/anomalyco/hex/pull/3407) | 12-01 → 12-04 | Precision calibration, backspace-retype undo, keyboard memory hardening | Decoder refresh |
| [#2404](https://github.com/anomalyco/hex/pull/2404), [#2387](https://github.com/anomalyco/hex/pull/2387) | 11-22 | French on Hex's own word list + capitals: fewer errors than raw 35.95 % → 76.62 %, accents 86 % | Compare to our French |
| [#2104](https://github.com/anomalyco/hex/pull/2104), [#2186](https://github.com/anomalyco/hex/pull/2186) | 11-20/21 | Several languages on the space bar, bilingual autocorrect | Already studied (#1009, #1015) |

### 4.2 HexTypingLM-38M: the facts that were open

Checked from the release [`ios-typing-lm-v1`](https://github.com/anomalyco/hex/releases/tag/ios-typing-lm-v1), the archive's `LICENSES.md` and `metadata.json`, and `TypingLMModelStore.swift`.

| | |
|---|---|
| Architecture | Llama-style GQA, 37,365,120 params, 12 layers, hidden 384, vocab 48,128 byte-level BPE, input window 32 tokens |
| Files | int8 per-channel Core ML **34.8 MB** (`HexTypingLM-38M-v1.zip`); fp16 **69.5 MB** (the one the app pins today) |
| Runtime | `.cpuAndNeuralEngine` (never GPU), iOS 18+, compiled in the app, loaded by the keyboard about 13 MB resident; needs ≥ 48 MB headroom to load, unloads on memory warning; only on iPhones with ≥ 5 GB RAM |
| Languages | 23: en, es, **fr**, de, pt, it, pl, tr, nl, cs, sv, da, nb, hu, ro, ru, uk, el, fi, id, sk, hi-en, es-en |
| French | **Yes**: FineWeb-2 `fra_Latn`, **8 %** of training. Hex publishes no per-language score; French quality is unmeasured |
| Training data | From scratch, no base or teacher model. FineWeb / FineWeb-Edu / FineWeb-2 (**ODC-By 1.0**), OpenAssistant oasst1/2 and Aya (**Apache-2.0**). Wikipedia, OpenSubtitles, Reddit and LLM-generated data explicitly rejected |
| Weights licence | **Not stated separately.** The weights ship as a release of the MIT repository and the archive's `LICENSES.md` covers the data. Reasonable reading: MIT + ODC-By attribution. Worth one question to Hex before shipping |

### 4.3 What this changes for #996 and #1011

**#996 (rerank + next word):**

| | Qwen2.5-0.5B Q4 (#996 spike) | SmolLM2-135M Q4 | **HexTypingLM-38M int8** |
|---|---|---|---|
| File | 491 MB | 106 MB | **34.8 MB** |
| Added memory (sim) | +34 / +41 MB | +18 / +22 MB | ≈ 13 MB (Hex's figure, device) |
| Runtime | llama.cpp CPU | llama.cpp CPU | Core ML, Neural Engine, no new dependency |
| Languages | multilingual, good fr | weak fr | 23 incl. fr, de, es, it, pt, ru… |
| Licence | Apache-2.0 | Apache-2.0 | MIT repo + permissive data (see above) |
| Integration done by someone | no | no | **yes**: Hex's rerank policy, next-word strip and memory budget are MIT code |

Proposal for #996:

- Make HexTypingLM-38M the first candidate.
- Measure it on our #954 fr/en runs (next word in top 3 ≥ 35 %, 0 broken words) before llama.cpp.
- Keep Qwen as the fallback if French scores fall short.
- Keep the iPhone ≥ 5 GB gate and the app-side download.
- This also covers future languages (it, pt, ru) for free.

**#1011 (spatial decoder):**

- The port (#1013, merged 2026-11-24) predates Hex's decoder policy work: H1 policy (#3488), tap Gaussians (#3485), short words (#3626), precision calibration (#3136).
- A "refresh from Hex" PR is worth more now than new rules of our own: the −71 % false-autocorrection figure is on English.
- Hex's 650-case blind eval suite (#3489, CC0 cases) can be added to our bench.

## 5. Open points for Titus / Pierre

1. #631's decision: may a language ship as keyboard + dictation **without polish** (Russian)? This gates rank 4.
2. Where do we find native validators for it, pt, ru?
3. Should we ask Hex to state the weights licence of HexTypingLM-38M explicitly?
4. Refreshing `en.hextm` and porting `fr.valid` / `fr.capitals` from Hex would be small French and English wins, independent of new languages.
