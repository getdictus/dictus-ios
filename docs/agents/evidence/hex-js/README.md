# Hex "js" → "Js": repro on Dictus (study, no code change)

**Not reproduced for `js`.** On `develop` at `23595b7043d3adb17509e89497aa7210ee5a74e6`, Dictus's English keyboard keeps "hello js" + space as `Hello js `. The rule in question (`AppleDictionaryWords.verdict`) is never consulted for `js`: the engine first finds `js` in Dictus's own English list and skips the word (`AUTOCORRECT-SKIP word="js" reason=already-valid`).

**The mechanism does fire, on two-letter words missing from Dictus's list.** `zq` → `Zq` and `jq` → `Jq`, branch `apple-dictionary`. iOS's `UITextChecker` (en_US) accepts *any* two letters with a capital first letter (`Qz`, `Xj`, `Zq`, `Jq` are all "valid"), so a two-letter word the trie lacks gets capitalised. Only 17 two-letter pairs are missing from `en_frequency.json` and the rule's shorthand list, and none of them is a real word: `jq oq qk qo qy vq wq xq yq yv zg zj zk zl zq zv zw`. Three-letter words are not affected the same way: `Npm`, `Nyc` and `Ios` come back misspelled.

## Setup

| | |
| --- | --- |
| Commit | `23595b70` (`origin/develop` on 2026-12-09), Debug build, simulator. `build.txt` is the keyboard bundle's `DictusBuildInfo.plist` |
| Simulator | iPhone 17, iOS 27.2 (24B8117), Xcode 27.2, created for this run and deleted afterwards |
| Device language | en-US. Keyboards: Dictus, English (US), Emoji |
| Dictus | `dictus.language = en`, layout `qwerty`, Full Access granted. Every switch at its default: Apple's dictionary on, spatial on, bilingual on (`TJ SWITCHES` in the journal) |
| Host field | `HexProbe` (`tools/hexprobe.swift`): one `UITextView` with `.sentences` capitalisation and autocorrection on, which logs its full text. The `text=` values below come from that log |
| Input | "hello ⟨word⟩", one screenshot (`1-before`), space, one screenshot (`2-after`). Taps come from #1160's `hosttap` (`proofs/1160`, `docs/agents/evidence/1160/keep-page/tools/hosttap.m`), unmodified, target 0x32, screen points 402×874 |

## Results

`UITextChecker` is the en_US checker on the same simulator (`textchecker-ios27.2.txt`, from `docs/research/1101-english-autocorrect/textchecker_probe.swift`). "In Dictus's list" means `en_frequency.json` holds the word; at run time it is `reason=already-valid`.

| Word | `UITextChecker` lower / Capital | In Dictus's list | Dictus after space | Apple after space |
| --- | --- | --- | --- | --- |
| js | misspelled / valid | yes | **`js`** (kept) | `is` |
| ts | misspelled / valid | yes | `ts` (kept) | `to` |
| ny | misspelled / valid | yes | `by` (branch `spatial`) | `my` |
| ig | misspelled / valid | yes | `ig` (kept) | `if` |
| rb | misspelled / valid | yes | `rb` (kept) | `rob` |
| py | misspelled / valid | yes | `py` (kept) | `pay` |
| tx | misspelled / valid | yes | `tx` (kept) | `to` |
| mf | misspelled / valid | yes | `mf` (kept) | `Mr` |
| ux | misspelled / valid | yes, and in the rule's shorthand | `ux` (kept) | `I’d` |
| ios | misspelled / misspelled | yes, and in the rule's shorthand | `ios` (kept) | `iOS` |
| qz | misspelled / valid | yes | `qz` (kept) | `we` |
| xj | misspelled / valid | yes | `xj` (kept) | `check` |
| zq | misspelled / valid | **no** | **`Zq`** (branch `apple-dictionary`) | `so` |
| jq | misspelled / valid | **no** | **`Jq`** (branch `apple-dictionary`) | `Jo` |

`ok`, `ai`, `id`, `tv`, `pr` and `ui` are valid in lowercase for `UITextChecker`, so the rule keeps them before it gets anywhere near a capital. They were not typed.

Apple's keyboard never wrote `Js`: it corrected `js` to `is`, twice. Rerunning gave the same result.

## Files

- `dictus/⟨word⟩-1-before.png`, `dictus/⟨word⟩-2-after.png`: Dictus, before and after the space.
- `apple/⟨word⟩-1-before.png`, `apple/⟨word⟩-2-after.png`: Apple's English (US) keyboard, the same sentence.
- `dictus-typing-journal.txt`: the keyboard's `TJ WORD` / `TJ WHY` lines for the run (debug autocorrect log). Each word shows its outcome and the branch that decided it.
- `textchecker-ios27.2.txt`: `UITextChecker` en_US for each word, lowercase and then capitalised, plus the guesses it makes.
- `tools/`: the host app (`hexprobe.swift`), `type.sh` (key centres for both keyboards) and `shot.sh`.

## Note on driving the simulator

`hosttap` taps were dropped while the simulator was slimmed with `simslim on <udid> --keep com.apple.remindd` (iOS 27.2, Xcode 27.2). `backboardd` logged nothing, and neither the keyboard nor Settings reacted. After `simslim off`, the same unmodified binary tapped correctly on the first try. All the captures above were taken unslimmed.
