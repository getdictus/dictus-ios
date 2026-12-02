# Hex iOS English autocorrect: delta since `2f8c3b70` (#1101 study update)

## 0. What was read

- **Hex `dev` head:** `be0fe9fc6e2f6db44b1c3ee503b0c8bcda310bb1`, committed 2026-12-02 12:13:48 -0800 (#3316, "perf(meetings): …"). The clone was fresh, blob-filtered, and read only. Nothing in it was built or run.
- **Base:** `2f8c3b70` (2026-11-27 13:48 -0800), the commit the first study read. It is an ancestor of the head. There are 151 commits in `2f8c3b70..HEAD`, and 21 of them touch `ios/`.
- **Offline numbers:** some figures below were computed by `scratchpad/scripts/hex_probe.py`. That script is a Python restatement of Hex's gates. It reads the head's `ios/HEXKeyboard/TypingModel/en.hextm` (HXTM v3) with the parser from Dictus's `context_choice.py`. These figures are labelled **computed offline**. They are estimates of the rule, not runs of the keyboard: no taps, no UITextChecker, and no `mayOffer`/never-suggest.
- **Path abbreviations:**
  - `AE` = `ios/HEXShared/FullKeyboard/Autocorrect/AutocorrectEngine.swift`
  - `CTX` = `…/Autocorrect/AutocorrectEngine+Context.swift`
  - `DICT` = `…/Autocorrect/AutocorrectEngine+Dictionaries.swift`
  - `RWR` = `ios/HEXShared/FullKeyboard/RetroactiveWordRepair.swift`
  - `FKE` = `ios/HEXShared/FullKeyboard/Engine/FullKeyboardEngine.swift`
  - `TD` = `ios/HEXShared/FullKeyboard/TypingDecoder.swift`
  - `KL` = `ios/HEXShared/FullKeyboard/KeyboardLanguage.swift`
- All line numbers refer to the head.

---

## 1. What changed in iOS autocorrect since `2f8c3b70`

These are the iOS commits in the window that touch tap autocorrect, context, vocabulary or the decoder. The rest are UI, haptics, the iPhone Duo, dictation Cleanup, StoreKit, and swipe-only work.

| Commit | Date | What changed for English tap autocorrect |
|---|---|---|
| `b6766c2c` **#3136** "calibrate spatial autocorrect precision and backspace-retype undo" | 11-30 | See the list below this table. |
| `f5f73978` "rescue row-2 space slides and finish words on return" | 11-30 | Return now corrects the word before it, through `finishWord(ending: "")` (`FKE:814-821`), so the previous-word repair below also runs on Return. `shed` → `she'd` joins the suggest-only list (`DICT:16`). Adaptive key-centre means are clamped to ±0.25 pitch. |
| `b9e7c48c` **#3193** "repair previous word from next-word context …" | 12-01 | Adds `RWR` (768 lines, new). Rewrites the context scoring in `CTX`. **Adds `were`/`we're` to the context groups** (`CTX:10`). See §2. |
| `e1f334b4` #3196 "per-thumb adaptive touch offsets in 1.7 KB" | 12-01 | Labs Adaptive touch is now a 1,728-byte per-thumb hierarchical model. Personal centres are clamped to ±0.22 × ±0.24 pitch. The decoder gains optional per-key spreads (`TD` `Keys.perKeySpread`), which only swipe and Adaptive touch feed. |
| `b174c41f` **#3226** "modernize keyboard vocabulary and fit per-key swipe distributions" | 12-01 | Ships a new iOS `en.hextm`, a new iOS `en.valid` (additive validity list) and a new `en.hxkg` (swipe Gaussians only). See §7. |
| `5f779675` #3195, `08ab238c` #3138, `c66679de` | 11-30..12-01 | Swipe decoder only (`SwipeDecoder*`). There is no tap-autocorrect change. |
| `dd50a9f2` #3313 | 12-02 | Moves typing-journal saves off the keystroke path (performance). There is no behaviour change. |

What #3136 changed:

- **Literal cost of a valid word is capped.** A valid word of 4+ letters that sits in the model's rare tail is charged at most `unknownValidCost` (15 nats). English inflections of 5+ letters (`-s`, `-es`, `-ed`, `-ly`, `-er`, `-ing`) inherit a floor from their stem, at the stem's cost plus 1.4–1.8 nats (`calibratedLiteralLM`/`inflectedStemLM`, `TD:648-700`).
- **Near-tied rewrites need more evidence.** When the best two readings of a valid word are within 0.75 nats of each other, the valid margin rises from 7.0 to 7.75 (`TD:600-606`).
- **The strip completes longer prefixes.** Model completions now cover prefixes of up to 6 letters, up from 3 (`AE:844-849`). Only prefixes of ≤ 3 letters reserve a slot.
- **Backspace-retype undo.** Erasing an autocorrection with Backspace and retyping what you had typed keeps your word. It also suppresses the word for the session and records it as undone (`noteDeleteAcrossCorrection`/`consumeDismantledRetype`, `AE:393-452`, used at `AE:927` and `FKE:1051-1057`).
- **Dictation words count as known.** Words from dictation fixes (`learning.dictationWords`) now count as known words (`knowsAsTyped`, `AE:1057-1063`).
- **Context logic moved.** It now lives in `CTX`, and vocabulary terms are protected from it (`CTX:166`).

**Unchanged since the base, verified with `git diff`/`git blame`:**

- `shorthandAllowlist` and `unambiguousFixes` (`DICT`; the only edit to the file is `shed`).
- The bilingual code in `cautiousReplacement` (`AE:948-1007`; the last change was 2026-11-22).
- `KeyboardLanguageList.partner` (`KL:1065-1077`; the last change was #2104, 2026-11-20).
- Every decoder parameter (`TD:357-401`): σ 0.29/0.26, English `lmWeight` 1.5, margins 2.0/7.0, unknown costs 15/22.
- Spatial autocorrect is still **on by default**: `FullKeyboardSettings.swift:151-154`, `?? true`.

**What this means for Dictus's port (#1104/PR #1114, from `2f8c3b70`):** the head's context choice is not the one Dictus ported. The differences are listed in §2b.

---

## 2. #3193: previous-word ("t-1") repair

### 2a. When it runs

- **Trigger.** It runs in `finishWord`, i.e. on Space, on a closing mark (`, . ! ? ; : )`) and on Return. This happens after the current word's own correction is computed (`FKE:1085-1094`). The word being repaired is the one *before* the word just finished. **A word with nothing typed after it is never repaired.** So "in the cat" at the end of a message stays as typed. The period after "cat" can only revise "the".
- **Snapshot at the space after t-1** (`rememberFinishedWord`, `RWR:370-430`). Candidates are captured only when all of these hold (`RWR:408-423`):
  - the word was left as typed;
  - it has no apostrophe;
  - autocorrect is on, the field is `.text`, and `autocorrectionType != .no`;
  - there is one tap per letter.

  If so, `snapshotCandidates` (`RWR:139-274`) keeps up to 6 model words of the same length (`maxCandidates`, `RWR:51`), reached from the actual taps:
  1. **Substitutions** (`RWR:190-217`). Each tap's 4 cheapest keys are considered, each with a normalised Gaussian cost ≤ 4.5 nats. The candidate's total spatial cost may exceed the literal's by **≤ 3.6 nats**. Per the comment, "dead-center neighbor taps exceed 3.6 nats". With σx = 0.29, a horizontal neighbour costs (1 − 2a)·5.95 nats for a tap offset `a` pitches toward it. **The tap must therefore land at least ~0.2 key pitch toward the other key** (computed offline).
  2. **Adjacent transpositions** (`RWR:219-239`). Words of 4+ letters only, at spatial delta + 3.5 nats ("form" → "from").
  3. **One omitted letter** (`RWR:241-267`). Words of 5+ letters only, when the literal's spatial cost is ≤ 4.0, at a fixed 6.5 nats ("manger" → "manager").
- **Decision when word t commits** (`evaluateRetroactiveRevision`, `RWR:552-600`):
  1. **Safety gate first** (`canRewriteFinishedWord`, `RWR:458-550`).
  2. **Then the context revision** (`AutocorrectEngine.revision`, `CTX:227-240`). This covers the context groups, bilingual revision and accent revision.
  3. **Then the spatial candidates** (`chooseCandidate`, `RWR:286-336`). Here `calibratedLM` (`RWR:276-284`) is −ln P with backoff 0.92 + unigram, the unigram capped at 15 for 4+ letters, and 15 for a word the model lacks. The gates are:
     - `cand` must have a pair with `next` in the model (`RWR:310`). Neither `prev→cand` nor `cand→next` may be never-suggest.
     - If `prev→literal` is an attested pair, `prev→cand` must be one too (`RWR:313`).
     - `leftGain = LM(lit|prev) − LM(cand|prev)` must be ≥ −0.25.
     - `rightGain = LM(next|lit) − LM(next|cand)` must be ≥ 1.5. Alternatively it may be ≥ 1.0 with a total of ≥ 5.5 when `lit→next` is not an attested pair (`RWR:319-320`).
     - `net = 1.5 × (leftGain + rightGain) − deltaTouch`, and each kind has its own floor (`RWR:322-330`):
       - substitution: total ≥ 4.5 and net ≥ 5.5;
       - transposition: total ≥ 4.2 and net ≥ 2.75, plus `(!hasRightLit || previous != nil || rightGain >= 1.9)`;
       - omission: total ≥ 9.0 and net ≥ 6.5.
     - The best `net` wins. It then passes `mayOffer`, case matching, and `withoutAddedCapitals` (`RWR:589-596`).
  4. **Bilingual guard.** With a partner that knows t-1 as typed, and words that lean the partner's way, no spatial repair is made (`RWR:579-583`).

### Protected words

`isProtectedFromRetroactive` (`RWR:432-455`) protects:

- a word typed with an apostrophe;
- a pair suppressed this session;
- a word kept or rejected this session, learned, or in `shorthandAllowlist`;
- `UILexicon`, vocabulary terms and vocabulary spellings;
- ALL-CAPS and camelCase words;
- a mid-sentence capitalised word, except `I`/`I'…`.

### "Proxy safety", the 8-point gate (`canRewriteFinishedWord`, `RWR:458-550`)

1. **Field type.**
   - The field must be `.text`, not secure, with autocorrection allowed.
   - The ending must be space, empty, or one of `, . ! ? ; : )`.
   - The keyboard type must not be URL, email, web search or any number pad.
   - The content type must not be private, URL, email, username or nickname.
   - A word before `.` must not be a common TLD (`com`, `io`, `dev`…, `RWR:117-119`).
2. **No change around the cursor.** No selection, no Korean composition in progress, and the text after the cursor unchanged.
3. **Same moment and place.** Same document identifier, no cursor move (`selectionEpoch`), and **≤ 5 s** since t-1's space (`maxAgeSeconds`, `RWR:49`).
4. **Not protected,** per the list above. The text must also equal "t-1 + space + t".
5. **The host's text matches exactly.**
   - The host must not be lagging.
   - The span "t-1 t" must match the host's text exactly as UTF-8 and as UTF-16, be ≤ 24 UTF-16 units, and hold no astral scalars, emoji, object-replacement characters (U+FFFC) or combining marks.
   - The 64 units before it must equal what Hex saw when t-1 was committed (WebView drift check).
6. **Safe left boundary.** The character before t-1 must be space, newline or one of `( [ { " '` or a curly quote. There must be no U+FFFC in the 4 characters before, and the number of backticks before must be even (not inside inline code).

Only then does it delete. It deletes only the part that differs, keeping the shared ASCII prefix: "well see" → "we'll see" deletes 6 characters, not 8 (`RWR:662-666`).

### Undo (`RWR:717-767`; `FKE:883`; `FullKeyboardEngine+Revert.swift:44`)

- **How to undo.**
  - **Backspace pressed right after the repair** restores "t-1 t" as typed.
  - **The strip's revert pill** does the same.
  - Either one works only while the host's text still matches (`isRetroactiveUndoIntact`). Any other insert clears it (`FKE:1212`).
- **What undo does.**
  - It suppresses that `(wrong, right)` pair for the session: at most 16 pairs, cleared on a language switch (`RWR:48`, `RWR:68-72`).
  - It records `.undone` for learning.
  - It offers a **re-apply** suggestion in the strip (`reapplyRetroactiveRepairIfNeeded`).
- **Asserted by test** (`ios/HEXMobileTests/RetroactiveRepairTests.swift:389-438`, read, not run).

### Hex's own benchmark (read, not run)

`RetroactiveRepairTests.swift:132-296` asserts:

- **Positives: ≥ 95% recall** on 71 cases (`RetroactiveRepairTests.swift:144-219`). They include:
  - `were going` → `we're going`;
  - `form the` → `from the`;
  - `the untied states`;
  - `dose not`;
  - `product manger at`;
  - with taps drifted 0.36–0.38 pitch toward the neighbouring key: `thus morning` → `this morning`, `fir the` → `for the`, `get put of` → `get out of`, `we live this` → `we love this`.
- **Zero false flips** on 124 clean phrases (the test requires ≥ 120). They include `they were going`, `were you`, `hell no`, `till hell freezes`, `its battery lasts`, `its tail wagged`, `the id in`, `sing a song`, `put the keys`.

### 2b. Context choice at the head vs the base (what Dictus ported)

- **Groups.** `["were","we're"]` is now a group (`CTX:10`), with `"we're": [["we","are"]]` (`CTX:19`). The base's comment saying `were` was deliberately left out was deleted in #3193.
- **Cost.** `calibratedPairCost` (`CTX:68-76`) replaces `model.cost`. It applies the 15-nat unigram cap for 4+ letters and charges 15 for a missing word.
- **Margins once the next word is known.** Apostrophe-only changes now need **3.0** (it was 1.5); letter changes still need 3.0 (`CTX:29-30`). Undoing a contraction (`it's` → `its`) needs 1.5 (`CTX:181-182`). On space (previous word only) the margins are unchanged at 3.0 and 6.0.
- **New gates on the contraction candidate** (`CTX:114-136`):
  - Blocked after `leftContractionBlockers`: `in on at of with by from … the a an my your his her our their its these those` (`CTX:56-60`).
  - `were` → `we're` is blocked at a sentence start before `wereQuestionFollowers` (`you they we there these those the your their his her my our any both some many two three`, `CTX:42-45`).
  - `well` → `we'll` is blocked at a sentence start before `wellDiscourseFollowers` (`yes no yeah … though`, `CTX:49-52`).
  - Blocked when the next word is an inverted subject (`i you he she we they`), unless the contraction ends in `is`/`has` (`CTX:126`).
  - A left pair is required (`prev→u1`, or a sentence start), and a right pair is required (`u2→next`), or, for a non-rich follower, a cheaper `next|u2` than `next|lit` (`CTX:127-131`).
  - For `well`/`hell`, the right-side gain must be ≥ 1.35 (`CTX:132-136`).
  - Missing-follower +5 (`CTX:143-145`) and sentence start −3 (`CTX:146-148`) are kept.
- **On space** (`CTX:191-213`):
  - `were`, `well`, `hell`, `wed` and `shell` with no previous word wait for the next word (`CTX:193`).
  - **`were` is never changed on space** (`CTX:194`).
  - A contraction candidate needs an attested `prev→u1` pair (`CTX:202-204`).

### 2c. Would it fix the real-word slips? (computed offline on the head's `en.hextm`; spatial part as a formula)

The examples use substitution candidates only. Each needs the slip tap to land at least the stated fraction of a pitch toward the meant key, **and** a following word.

| Example | Result | Why |
|---|---|---|
| "in the **cat**" (end of message) | **No** | No next word, so no repair (§2a). |
| "the cat **keys**" | **Yes**, if the t tap is ≥ ~0.20 pitch toward r | `car keys`: leftGain 1.75, rightGain 6.42, total 8.17. |
| "the cat **and**", "the cat **is**", "the cat **was**" | **No** | rightGain 0.62 / −0.12 / 0.5 < 1.5, and total < 4.5. |
| "the cat **yesterday**" | **No** | No `car yesterday` pair. |
| "feed the dig" (end) | **No** | No next word. |
| "the dig **food**", "the dig **barked**", "the dig **is**" | **Yes**, if the i tap is ≥ 0.20 / 0.20 / 0.23 pitch toward o | totals 8.59 / 11.96 / 5.84. |
| "the dig **and**" | **No** | rightGain 1.04 (`dig and` is not an attested pair, but the total 5.09 < 5.5). |
| "the dig **before**" | **No** | No `dog before` pair. |
| "call me **of you** can" | **No** | leftGain −1.08 (`me of` beats `me if`); total 3.46 < 4.5. |
| "on **out way**" | **Yes**, if the t tap is ≥ ~0.31 pitch toward r | leftGain 2.04, rightGain 3.17, total 5.21, max deltaTouch 2.32. |
| "Out way…" at a sentence start | **No** | total 2.92. |
| `were` → `we're`, context path, no taps needed | **Yes**, at a sentence start or after a non-subject | `Were going` gain 3.12 ≥ 3.0; `i think were going` 3.67; `if were going` 3.79. Stays after `they`/`we`/`you` (no `they we` left pair) and before `you`/`the`/… (`were you` stays). `were late` stays: no `are late` pair, and `late|are` is not cheaper than `late|were`. |

**Dead-centre taps never qualify** for a substitution: a dead-centre neighbour costs 5.95 nats, more than the 3.6 cap. A clean-but-wrong word typed on purpose therefore stays.

---

## 3. Slang and shorthand that is never rewritten

- **The list.** `AutocorrectEngine.shorthandAllowlist`, `DICT:27-35`, has **65 entries**. It is unchanged since `2f8c3b70` (the first study's "about 70" was approximate):

  `ok okay ty thx pls plz tmrw tbh idk imo imho lol lmao omg brb btw afaik fyi nvm rn irl jk np yw smh ikr ngl fr gg dm pr prs ci ui ux ios macos api apis url urls json sql ssh cli gpu cpu ram sdk hex wisp seer rune kit gonna wanna gotta kinda sorta yeah yep nope nah hey yo`

- **What it contains** (verified):
  - **Yes:** `tbh`, `idk`, `ngl`, `brb`, `lol`, `omg`, `gonna`, `wanna`, `gotta`.
  - **No:** `bet`, `boba`. Also absent: `lmk`, `omw`, `wyd`, `hbu`, `ttyl`, `u`, `ur`.
- **Where it applies.**
  - On space it is checked before any correction, in every language mode, bilingual included (`AE:934`).
  - In the strip's auto-fix (`AE:758-763`).
  - In `knowsAsTyped`, so it also makes the decoder treat the word as valid (`AE:1059`, `AE:1292`).
  - **New:** it also protects the word from the previous-word repair (`RWR:440`).
  - Text replacements still come first (`AE:920-923`).
- **The model (#3226).** In the head's `en.hextm` (computed offline):
  - `tbh` and `idk` cost 10.375 nats (12.0 before); `ngl` and `brb` 10.75; `lmk` 10.625; `omw` 10.75.
  - `wyd`, `hbu` and `ttyl` are still 12.0. `bet` costs 11.125.
  - `boba` and `ur` are absent.

## 4. Bilingual

- **How the partner is chosen.** `KeyboardLanguageList.partner(available:)` (`KL:1065-1077`, unchanged since #2104) returns the **first other language the user chose** in Hex's own *Settings › Keyboard › Languages* that:
  - is written in Latin letters;
  - has a different base language (French and Canadian French count as one);
  - has an iOS spelling dictionary (`UITextChecker.availableLanguages`).

  It returns nil for Cyrillic, or when only one language is chosen. It is set at `ios/HEXShared/FullKeyboard/View/FullKeyboardView.swift:539`.
- **Defaults.** The partner comes **from the user's chosen languages only. There is no fixed default such as French for English.**
  - With nothing chosen ("Automatic"), the list is one language, the dictation language's (`KL:1012-1025`), so there is **no partner**.
  - **There is no separate on/off setting.** A grep of `HEXMobile` and `FullKeyboardSettings.swift` finds none. Bilingual autocorrect is active exactly when two or more qualifying languages are chosen (`ios/docs/keyboard.md:538-…`).
- **Guards in `cautiousReplacement`** (`AE:948-1007`, unchanged), in order:
  1. A text replacement, a vocabulary term and this language's own accent restoration decide first (`AE:949-963`).
  2. **The shorthand allowlist** is checked earlier still, in `replacementOnSpace` (`AE:934`). It stops `tbh` → `tu`, `idk` → `ici`, `ngl` → `nul` and `brb` → `ben` outright, whatever the partner.
  3. **A word the partner knows as typed** (2+ letters, with a vowel) stays as typed (`AE:971-989`). There are two exceptions:
     - a sure fix of this language's (`unambiguousFixes` or 2 letters, `AE:1035-1037`), when the words before lean this language (`lean < 0`);
     - a decoder rewrite on the **valid-word** margin, never an accents-only change, never a word that has an `unambiguousFixes` entry, and only when the lean is ≤ 0 (`AE:980-988`).
  4. **A word this language knows as typed is never handed to the partner.** The partner's fix is used only if `!knowsAsTyped(token)` (`AE:992`). `texted` is valid for UITextChecker en_US (measured in the first study, README §"Measured for the fixes"), so `texted` → `textes` cannot come from the partner path. It could only come from English's own decoder, which needs 7 nats.
  5. The partner's guess is never a name (`AE:992-993`, `isName`).
  6. When both languages have a fix, the one whose language the words before lean to wins, else the cheaper key slip by more than 0.2 (`AE:1001-1006`, `prefersPartner` `AE:1108-1116`). The lean comes from the last 4 words that only one dictionary knows, or, from 3 letters, those that only one language's model counts as common (`AE:1078-1093`).
- **Gap (verified in code).** When English does **not** know the token **and** has no fix of its own, the partner's fix is applied **whatever the lean** (`AE:997-999`: `return own ?? theirs`). An English word unknown to the model, `en.valid` and UITextChecker, and not in the allowlist, can therefore take the partner's correction. This is guarded only by the partner's own confidence gates and the name check.
- **The previous-word repair** also yields to the partner when the partner knows t-1 and the words lean its way (`RWR:579-583`).

## 5. Single letters

All verified in code, unchanged except where noted.

- **The decoder** needs **≥ 2 letters** (`AE:1284`).
- **Other rules.**
  - The two-letter neighbour rule needs exactly 2 letters (`AE:1189-1192`), and with the decoder on (the default) it is never reached, because the decoder's decision returns first (`AE:1163-1185`).
  - The UITextChecker path needs ≥ 3 letters (`AE:1205`).
  - The context revision needs ≥ 2 letters (`CTX:228`).
  - The previous-word repair needs ≥ 2 letters (`RWR:149`).
- **So a lone `t`, `n`, `f` or `o` is never auto-corrected.**
  - The strip shows the model's completions of the letter after the previous word (`AE:844-849`). This can offer `to` for `t` and `on`/`of` for `o`, but never `in` for `n` or `of` for `f`, since completions start with the typed letter.
- **`i` → `I`** comes from `unambiguousFixes["i"] = "I"` (`DICT:40`, applied at `AE:1155-1158`).
  - It is suppressed when Auto-Capitalization is off (`withoutAddedCapitals`, `AE:1248-1252`; doc at `AE:273-279`).
  - With a bilingual partner, a one-letter token skips the partner branch (`AE:971` and `AE:992` both need ≥ 2 letters) and gets English's own fix, so `i` → `I` holds there too (`AE:969-970` comment).
  - `i'm`/`i'll`/`i've`/`i'd` typed with an apostrophe become `I'm`… through `pronounCapital` (`DICT:208-219`).

## 6. `its` at a sentence start, `hell`, `were` (computed offline with the head's rules and model)

- **`Its battery died`.**
  - On space, with no previous word and a sentence start: `its` 7.42 vs `it's` 4.67, a gain of 2.75 < 3.0, so it **stays `Its`**.
  - When `battery` follows, the `it's` candidate is rejected: no `is battery` pair, and `battery|is` is not cheaper than `battery|its`. It stays.
  - Hex asserts `its battery lasts`, `its name was`, `its own weight` and `its first flight` as zero-flip traps (`RetroactiveRepairTests.swift:252-253`).
  - Contrast: `Its raining` → `It's raining` (gain 7.42), and `i think its broken` → `it's` (gain 7.96, and 3.17 already on space).
- **`Hell yeah`.**
  - On space, `hell` with no previous word waits (`CTX:193`).
  - With `yeah` next, `he'll` needs a `will yeah` pair (`will` is a rich follower). The pair is absent, so it **stays `Hell`**. `Hell no` and `Hell yes` stay too.
  - `Hell be` → `He'll be` (gain 12.29).
- **`were`/`we're`.** It is never changed on space (`CTX:194`). The next word decides it, as in the §2c table.

## 7. #3226 vocabulary: files, sizes, sources, licences, memory

| File (iOS) | Bytes | What | Built from |
|---|---:|---|---|
| `ios/HEXKeyboard/TypingModel/en.hextm` | **3,594,473** (was 3,599,997) | HXTM v3. 100,357 words (unchanged count), 370,647 pairs. SHA-256 `77d9d93d…72cd`. **It now differs from Android's** `98c8da8f…` | `ios/scripts/build-modern-hextm.py` (762 lines, see below) |
| `ios/HEXKeyboard/TypingModel/en.valid` | **81,913** (8,057 words) | **New on iOS.** Sorted lowercase words outside the model, *additive* to UITextChecker | The same script: a subset of Android's `en.valid` |
| `ios/HEXKeyboard/TypingModel/en.hxkg` | **608** | Per-key 2D swipe Gaussians (HXKG v1, 128 B header + 40 × 12 B). **Used by the swipe decoder only** (`SwipeDecoder+Kinematics.swift:105-108`, `SwipeDecoder.swift:222`), not by tap autocorrect | `ios/scripts/fit-swipe-gaussians.py` |

Byte counts are asserted at `ios/HEXMobileTests/ModernVocabularyAndGaussiansTests.swift:25-28,212`.

### How `en.hextm` was rebuilt (`build-modern-hextm.py`)

- **Input** is Android's `en.hextm` (`:382`), the #2408/#2973 model. Its sources are Google Books Ngram v3, SCOWL ≤ 70, Leipzig news and Hex's `en-extra-words.tsv`, as in the first study §12.
- **1,200 words were evicted** (`:533-570`):
  - a hand-written archaic list (`CURATED_ARCHAIC`, `:24-55`), including `thou`, `unto`, `hath`, `-eth`/`-est` verb forms, but also `alchemist`, `apothecary`, `righteousness`, `blasphemy`, `harlot`;
  - then the costliest rare book-tail words of 7+ letters.
- **Protected from eviction:** words of the held-out Tatoeba benchmark, critical cases, `en-extra-words.tsv` and never-suggest (`:355-377`).
- **1,200 words were added, and 468 existing ones re-costed** (computed offline by diffing the two models):
  - **`MODERN_DEV_TIERS`** (`:71-281`): a hand-written table of dev, Slack, cloud, ML and chat words at 9.4–12.8 nats (`lgtm`, `worktree`, `kubectl`, `tbh` 10.4, `idk` 10.4, `brb` 10.8…). Inflections of tech stems are added at 12.2 (`:393-501`).
  - **Filler words** to reach exactly 1,200: words from Android's `en.valid` (SCOWL) with "modern" prefixes or suffixes, at 13.5 nats (`:503-529`).
  - **`MODERN_BIGRAMS`**: about 70 hand-written pairs (`:290-311`).
  - Pairs are pruned to stay under 3,600,000 B (`:598-604`).
- **`en.valid`** (`:653-688`): Android `en.valid` words (SCOWL ≤ 70, per `android/benchmark/typing/build-valid-words.py:13,71`) that are not in the new model, 4–18 letters, ranked by stem, capitals and length heuristics, and cut at about 81,920 B.

### Licences

Each was checked on the source's own page on 2026-12-02 (by fetch).

- **Hand-written tables in `build-modern-hextm.py`** (`MODERN_DEV_TIERS`, `MODERN_BIGRAMS`, `CURATED_ARCHAIC`): Hex's own code, **MIT** (repo `LICENSE`). The script header claims no third-party source.
- **SCOWL** (source of `en.valid` and the filler words). Its notice reads: "Permission to use, copy, modify, distribute and sell these word lists, the associated scripts … is hereby granted without fee, provided that the above copyright notice appears in all copies and that both that copyright notice and this permission notice appear in supporting documentation." <https://raw.githubusercontent.com/en-wl/wordlist/master/scowl/Copyright> (verified). Component notices apply: WordNet and the Ispell BSD-style notice. UKACD applies only above size 70, which is not used here.
- **Google Books Ngram v3** (the inherited counts): CC BY 3.0. **Leipzig news** (the inherited news words): CC BY. Both are as verified in the first study §12. The new script adds no new corpus.
- **`en.hxkg` sources** (swipe only):
  - **FUTO swipe dataset**, <https://huggingface.co/datasets/futo-org/swipe.futo.org>. The card's licence field is `mit`. The LICENSE (<https://huggingface.co/datasets/futo-org/swipe.futo.org/blob/main/LICENSE>) reads "MIT License … Copyright (c) 2025 FUTO", "Permission is hereby granted, free of charge, to any person obtaining a copy…", and "The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software." Verified.
  - **How We Swipe** (Leiva et al., MobileHCI 2021), OSF <https://osf.io/sj67f>. The OSF API (<https://api.osf.io/v2/nodes/sj67f/>, licence <https://api.osf.io/v2/licenses/563c1cf88c5e4a3877f9e972/>) gives **"MIT License"**, copyright 2021 L. A. Leiva, S. Kim, W. Cui, X. Bi and A. Oulasvirta. Verified through the API; the HTML page needs JavaScript.
  - Hex's `ios/HEXMobile/AcknowledgementsView.swift` credits neither FUTO nor How We Swipe (grep). Its entries are Google Books, SCOWL, Leipzig, LDNOOBW and others. This is an observation, not a legal assessment: the 608 B file is fitted statistics, not a copy of the data.
- **Memory.** No measured number is stated for #3226.
  - `en.valid` is memory-mapped read-only and searched by bisection, "so a 5 MB list costs only the clean pages its lookups touch, which iOS can drop under pressure" (`ios/HEXShared/Spelling/HexWordList.swift:3-10`).
  - `en.hextm` is memory-mapped as before.
  - The script's own budget is ≤ 3,600,000 B for the model and about 80 KB for `en.valid` (`build-modern-hextm.py:2-8,20`).

## 8. Unknown-word protection

**What counts as a word** (verified in code; new in #3226 for English):

- With Spatial autocorrect on (the default), `useOwnWords` (`HexWordList.swift:147-154`) gives `SystemTextChecker` an `ownWords` made of the model plus `en.valid`. `HexWordList.bundled("en")` now exists; before #3226 it returned nil, so English used UITextChecker alone.
- For English, `capitals == nil`, so the list is **additive** (`TextChecking.swift:28-36,77-94`): a word is valid if the model or `en.valid` knows it, **or** UITextChecker does. A lowercase word that UITextChecker knows only capitalised is still a name (`monday` is invalid, `Monday` valid; test `ModernVocabularyAndGaussiansTests.swift:71-72`).
- On top of that, `knowsAsTyped` adds the allowlist, learned words, `UILexicon` and dictation words (`AE:1057-1063`).

**What stops a rewrite:**

- **A valid word** needs the decoder's 7.0-nat margin (7.75 when near-tied), with its literal LM capped at 15 nats for 4+ letters (§1).
- **With the decoder off**, the UITextChecker path never rewrites a valid word. A non-word of 3+ letters is fixed only by a one-edit guess at keyboard cost ≤ 1.35 (`AE:1205-1222`).
- **A word nothing knows** is priced at `unknownCost` 22 nats × 1.5 = 33, and only the **2.0-nat** auto margin protects it. **There is no length gate, no "unknown word" keep rule, and no cost floor beyond that margin.**
- The decoder's reach is bounded by `maxEdits` 1 (one insertion, deletion or transposition; substitutions are spatial and free of the edit count) and the beam (`TD:374-375`).

**Estimates** (computed offline; dead-centre taps, no previous word):

- **`boba`.** If UITextChecker rejects it, readings such as `bob` (deletion 7 + 1.5 × 11.42 ≈ 24.1) or `bona` (spatial 5.95 + 1.5 × 13.17 ≈ 25.7) beat 33 by more than 2, so **it would be rewritten**. If UITextChecker accepts it, the literal costs 22.5 and it stays. Whether iOS's en_US dictionary knows `boba` was **not measured**.
- **`airfryer`.** `hairdryer` needs an insertion plus an f→d slip (≈ 7 + 5.95 + 1.5 × 17.05 ≈ 38.5). `air fryer` needs a space omission (6 + 1.5 × (9.17 + 15.05) ≈ 42.3; there is no `air fryer` pair). Neither beats 33 − 2, so it would likely **stay** even if unknown. This is an estimate of the formula; the full beam was not run.
- **What the user can do:** words kept twice, `UILexicon` and the vocabulary become valid. A rewrite undone by revert or by backspace-retype is suppressed for the session (§1, #3136).
