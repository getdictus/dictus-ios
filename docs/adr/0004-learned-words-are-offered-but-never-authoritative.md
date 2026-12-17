# 0004 — Learned words are offered but never authoritative

- **Date:** 2026-08-13
- **Status:** Accepted; amended 2026-11-17 by #498, which makes a learned word an autocorrect target (L3) under the rule below, 2026-11-26 by #1090, which lets swipe typing read a learned word under the same rule, and 2026-12-17 by #1297, which lets the bar question a word learned by repetition alone
- **Context:** Issue #346, decided in the grilling session of 2026-08-13. Implements decision 5 of the #287 session of 2026-08-11, which established the L1/L2/L3 vocabulary. Depends on #287 block A (PR #347), which is what makes the learned set small enough to be worth offering.

## Decision

A learned word is **offered** in the suggestion bar (L1) and **immune** to autocorrect (L2). It was never an **autocorrect target** (L3) until #498, which grants L3 under the narrow rule in "Amendment (#498)" below, and only through that rule.

The offering is implemented by reading `UserDictionary` at query time and merging its prefix matches into `.completions`, in a pure function in DictusCore called from `TextPredictionEngine.suggestions(for:)`. At most one learned word appears, in the first slot, tie-broken by the `lastUsed` timestamp shipped in #305.

## Why the categorical rule is affordable here

`docs/research/287-user-dictionary-learning.md` §5.4 established that no keyboard in the field implements "suggestable but never an autocorrect target" as a category. Everywhere it is probabilistic, enforced by a unified scoring function that Dictus does not have. That reads as a reason to be careful, and it was — until the two code paths were traced.

On space, only `spellCheck` can apply anything (`DictusKeyboardBridge.handleSpace`). Every suggestion mode other than `.corrections` is tap-only. So a candidate that reaches the bar through `.completions` and never through `spellCheck` is structurally incapable of being auto-applied. The categorical rule is not a gate anyone has to write and defend — it is a property of keeping the two sources apart.

This is the load-bearing fact of the whole decision, and it is the thing to re-check before any change that lets a learned word reach `spellCheck`, the trie, or `.corrections`.

## Considered options

**Inject learned words into the trie** (`injectUserWord`, the hook that already existed and did nothing). Rejected: a trie entry is by construction an autocorrect target, so this ships L3 as a side effect of shipping L1. Separately, trie frequencies are log-normalized (#326), so "insert at a low frequency" does not behave the way the number suggests. The hook is deleted rather than left in place, since a function named after the feature that does not implement it is what made #287 look solved.

**Call `UITextChecker.learnWord(_:)`** and let the system checker return learned words for free. The cheapest option by a distance, and rejected on ownership: a word pushed into that store cannot be listed, cleared, or migrated by us. #287 decision 6 made "Reset learned words" the only exit from the dictionary, and this route creates an exit-less second copy. The research could not establish whether that store is device-global or extension-local (§"What could not be established", point 2), so the blast radius is unknown in principle, not merely unmeasured.

## Consequences

- **No language filter.** The store has no language tag, so a word learned in German is offered while typing French. Accepted: the cost is one slot on a prefix the user typed, and L2 immunity already crosses languages invisibly. Tagging is a schema change that #103 (iCloud KVS) builds its merge strategy against; if it becomes necessary, #288 will make it necessary first.
- **A fully typed learned word leaves the bar empty** until space is pressed. There is nothing longer to complete, and echoing the word back costs a slot for a tap that changes nothing. Predictions after the space are unaffected.
- **Autocorrect disabled still offers previously learned words.** #287 decision 8 blocks *learning* in that configuration because nothing vets a new word there; an existing entry was vetted when it was learned, and the bar imposes nothing.
- **Casing is reconstructed from the typed prefix**, not stored. `UserDictionary` lowercases its keys, and the same rule already governs the accent path in `spellCheck`. (Still true of tap typing. Since #1090 the store also keeps the form each learned word is typed in, for swipe typing only: see the amendment below.)

## Amendment (#498): a learned word is an autocorrect target, by a separate rule

Typed with a typo, a learned word used to be corrected toward a dictionary word (`dictuq` → `rictus`), the opposite of what learning it was for. #498 makes it a target. It does not compete in the trie's ranking: the trie's frequencies are log-normalized and a learned word only has a usage count, the same reason the offering above takes a reserved slot instead of a rank. It wins by a rule of its own, `LearnedWordCorrection` in DictusCore, called from `TextPredictionEngine.spellCheck`:

1. **The typed word is not in the dictionary.** A correctly typed dictionary word is never rewritten into a learned one. `spellCheck` asks after its dictionary check, and the rule checks again.
2. **It is after the accent, contraction and proper-noun steps, before the split pass and the trie.** The exact transformations keep priority, a capitalized unknown word mid-sentence stays a likely name (#199), and the fuzzy passes no longer get to pick a dictionary word for a word the user taught.
3. **One edit away, at least three letters typed.** The same floor the bigram path uses: a shorter word has too many neighbours.
4. **Used at least twice.** What stops a mistyped word that got learned from becoming a target. A single refusal learns a word at one use, and that word is often the typo itself (#872). It stays immune (L2) but is a target only once the user types it again. A word learned by repetition reaches two uses as it is learned.
5. **Between learned words, more uses wins**, then the word itself, so the answer never depends on hash order.
6. **The bigram rerank keeps it.** A learned word has no bigrams, so `spellCheck(_:previousWord:)` returns it before the rerank, as it does for the language overrides.

On space, slot 1 of the corrections row previews it like any other correction, so the user sees it before it is applied and can refuse it the usual way. Measured with the keyboard bench (#954): no change on the `fr` and `en` runs, and the `fr-learned` / `en-learned` runs correct the four mistyped learned words they contain toward the learned word, with no correctly typed word broken. The PR for #498 carries the table.

## Amendment (#1090): swipe typing reads an adopted learned word, in its casing

Swipe typing (#948) types its best reading on lift, with no tap: on this ADR's terms it is a second route by which something reaches the document without the user choosing it, beside `spellCheck`. Until #1090 it read no learned word at all. It now reads them, under #498's rule and through the same store, so the two ways of typing agree:

1. **The source is `UserDictionary`.** No second list: `SwipeOwnWords.words` reads `allLearnedWords`, as `LearnedWordCorrection` does.
2. **Only an adopted word: used at least twice** (`LearnedWordCorrection.isAdopted`, the one predicate both paths call). A word learned on one refusal, often the typo itself (#872), is still offered (L1) and immune (L2), and no swipe reads it, even one drawn exactly through its keys. The unit test `SwipeOwnWordsTests.testATypoLearnedOnceNeverWinsASwipeAndAnAdoptedWordDoes` holds the line.
3. **A model word keeps the model's cost.** A learned word the swipe model already has is not read a second time; the others are read beside the model at Hex's cost of an own word (`SwipeDecoder.ownWordCost`, about a word ranked 20,000th), so a common word on the same path still wins. Measured with the swipe bench (#1090, `tools/swipe-bench/README.md`): fourteen adopted typos, most drawn on the very path of a common word (« realy », « tambien », « vieleicht », « quil »), took the first reading of a dictionary word 5 times in 201,876 swipes, all with sloppy fingers, and never with clean, neat or typical ones; the six typos learned once were read 0 times.
4. **The casing is stored.** A swipe has no typed letters to copy a capital from, so `UserDictionary` now keeps, under a parallel key (`dictus.userDictionary.casing`, as `lastUsed` is), the form each learned word is typed in, by `LearnedWordCasing`'s rule: a capital past the first letter or an all-lowercase form is the user's, a capital first letter alone may be the sentence's and counts only when nothing better is known. An adopted word is written so mid-sentence (« Apple », « WisprFlow »); the sentence's capital still applies to a lowercase one. Tap typing reads none of it.
5. **Contacts and text replacements** (`SupplementaryLexicon`, #873) are read too, and written by the lexicon's own decision, the one a tapped word gets. They are the user's writing, not something learned, so no adoption applies, as on tap. A text replacement's shortcut is not expanded by a swipe.

All of it lives behind the swipe switch (Expériences): with it off there is no swipe controller and nothing reads the casings. The store keeps them either way, so a word learned before the switch is turned on comes out in its casing.

## Amendment (#1297): a word learned by repetition alone may be offered its correction

A learned word was immune (L2) without exception. A typo the corrector had nothing for, typed twice (`bonjuor`), was therefore learned by repetition and kept for good: the space bar left it, and the bar offered nothing for it either. Its only exit was the « Mots appris » screen (#820). #1297 narrows L2, for one kind of learned word only:

1. **The store keeps where a word comes from.** Beside each word, under a parallel key (`dictus.userDictionary.origin`, as `lastUsed` and the casings are), `LearnedWordOrigin`: `repetition` when it was learned on its second plain use, `choice` when the user said they mean it — Undo, the typed word tapped in the bar (`learn()`), or the word typed again where its correction was erased (#1264, `noteInsistence`; the one place that decides it is `UserDictionary.insistedWordOrigin`). A refusal made while the word is still pending is remembered, and the word is learned as a choice. `dictus.userDictionary` keeps its `[String: Int]` shape, so an older build, and #103's merge, read the store unchanged.
2. **Only a word learned by repetition alone is questioned**, and only when the « Mots appris » screen flags it: `LearnedWordReview`'s rule (#820), the same function, not a second rule. A word the user chose, and a word learned before origins were kept (it has none), stay immune.
3. **Offered, never applied.** `checkWord` returns the common word as a `CorrectionProposal.suggest`: the bar's candidates row (`bonjuor | bonjour`), which no space ever writes. The categorical argument above still holds: nothing new reaches `spellCheck`'s autocorrection, the trie or `.corrections`. Every other reader of `isLearned` (the spatial decoder, the contraction and elision rules, the bilingual check, the bigram rerank) still sees a learned word, so no path replaces it on space.
4. **Picked twice, forgotten.** Tapping the offered correction is counted (`dictus.userDictionary.correctionPicks`); at the second pick the word is forgotten with everything kept beside it, and the corrector takes it as before. One pick keeps it. A later choice (Undo, a tap on the typed word, a refusal) makes it immune and drops its picks.
5. **Still used, still kept.** A space does not count a word the bar offers corrections for (#993), so a questioned word is stamped as used without its count moving, and does not age out (`staleAfterDays`) while the user keeps typing it.
6. **What it costs the keyboard.** The screen holds the four shipped lists for its check; the keyboard does not. It reuses the 10,000 most common words it already keeps for its language (the rule's 5,000 are the first of them), and looks a word up in the shipped lists (mapped, scanned one at a time, nothing kept) only when it is near a common word. The check runs on a utility queue; a word not checked yet stays immune until it is. `LearnedWordDoubtsTests` holds that the keyboard's answers are the screen's on the shipped lists, and prints the delay and memory the PR for #1297 reports.

Not changed: a questioned word is still learned, so it is still offered as a completion (L1) and, used at least twice, still an autocorrect target for a neighbouring typo under #498's rule, and swipe typing still reads it under #1090's. Whether a questioned word should lose L3 too is left open (#1297's PR).
