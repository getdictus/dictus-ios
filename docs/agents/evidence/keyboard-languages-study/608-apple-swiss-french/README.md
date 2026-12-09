# Apple's French (Switzerland) QWERTZ keyboard, measured on iOS 27.2 (#608)

Study only, no code. Recorded on 2026-12-09 for #608, as the reference that Dictus's Swiss-French QWERTZ layout should match.

## Setup

- **Runtime:** iOS 27.2, build `24B8117` (`com.apple.CoreSimulator.SimRuntime.iOS-27-2`), on an iPhone 17 Pro simulator (402 × 874 pt), French (France) system language. The simulator was not slimmed.
- **Keyboard identifier:** `fr_CH@sw=QWERTZ-Accents;hw=Automatic`. The test host read it back from `UITextInputMode` (`mode=` on every capture).
- **There is no `QWERTZ-French` layout.** For `fr_CH`, `InputMode_fr.plist` lists these software layouts: `QWERTZ-Accents` (default), `QWERTZ`, `AZERTY`, `QWERTY-Accents`, `QWERTY`. "Français (Suisse)" in Settings is `QWERTZ-Accents`.
- **Enabling it:** `AppleKeyboards = [fr_CH@sw=QWERTZ-Accents;hw=Automatic, emoji@sw=Emoji]` and `AppleKeyboardsExpanded = 1`, written into the device's `.GlobalPreferences.plist` before boot (see `docs/agents/simulator.md`). A first attempt that also listed `en_US` was rewritten by iOS into a multilingual pair (`fr_CH@…;ml=2`, `en_US@ml=2`), so `en_US` was dropped.
- **Text field:** KbProbe (`study.kbprobe`, #785), a `UITextView` with default traits that takes focus on launch. Its text starts as `Bonjour tout le mon`.
- **Taps:** `hosttap` from `proofs/1160`. Long presses and slides used two scratch variants that were not committed:
  - a hold time in place of the fixed 60 ms;
  - a slide: touch down, hold, move to a second point, release there.

## Files read

All paths are inside the runtime root, on this machine:

```
/private/var/run/com.apple.security.cryptexd/mnt/com.apple.iPhoneOS.SimulatorRuntime-v24.2.8117.0.NMX9oz/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 27.2.simruntime/Contents/Resources/RuntimeRoot
```

| File (relative to the runtime root) | What it gives |
|---|---|
| `System/Library/TextInput/TextInput_fr.bundle/InputMode_fr.plist` | `UIKeyboardSupportedInputModes.fr_CH.SWLayouts`: the layout names above |
| `System/Library/TextInput/TextInput_fr.bundle/Keyboard-fr.plist` | `Roman-Accent-<key>` long-press lists for French (`Direction`, `Keycaps`, `Strings`) |
| `System/Library/TextInput/TextInput_fr.bundle/Keyboard-fr_CH.plist` | Swiss overrides: `Roman-Accent-ä/ö/ü` (`à ä`, `é ö`, `è ü`), currency (`€`, then `$ £ ¥`), `.ch` domain. No `ä`, `ö` or `ü` key appears in the `QWERTZ-Accents` keyplanes captured here. |
| `System/Library/PrivateFrameworks/TextInputUI.framework/KBLayouts_iPhone.dat` | The keyplanes themselves (`iPhone-Portrait-QWERTZ-Accents`, …), in a binary format that was not decoded. The rows below come from the captures. |

**The screen does not use the file's order.** On iOS 27.2 the base letter sits at the key, is pre-selected, and the other variants spread out from it. `ª` and `º` go to the far end, and near the screen edge the strip wraps to the other side. The table gives both orders, and the screen order is the one to copy.

## Letter rows

Lowercase ([capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/01-letters-lowercase.png)):

| Row | Keys, left to right |
|---|---|
| 1 | `q w e r t z u i o p` (10) |
| 2 | `a s d f g h j k l ’` (10: the 10th key is the apostrophe/accent key) |
| 3 | `⇧`, `y x c v b n m` (7), `⌫` |
| 4 | `123`, space bar, return `⏎` |
| Under the keyboard | emoji key (left), dictation mic (right) |

Shift ([capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/02-letters-shift.png)): the same rows in capitals, `Q W E R T Z U I O P` / `A S D F G H J K L ’` / `Y X C V B N M`. The 10th key of row 2 still shows `’`.

## Bottom row

- **Letters page:** `123` | space | `⏎`. **There is no comma and no period on the letters page.** They are only on the `123` and `#+=` pages.
- The space bar has no label. The return key is the `⏎` glyph, not a word.
- The emoji key sits under the keyboard because the only other keyboard enabled is Emoji. With more keyboards it would become the globe (not tested here).

## The apostrophe key: a contextual accent key

The 10th key of row 2 (to the right of `l`, the same width as a letter) is not a plain apostrophe. Its keycap and its tap depend on the character before the caret. It applies an accent to the vowel before it in place, and does not insert a character. Measured by tapping it up to four times after each letter ([capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/10-accent-key-taps.png)):

| Character before the caret | Keycap | Tap 1 | Tap 2 | Next taps |
|---|---|---|---|---|
| a space (or a fresh field) | `´` | — | — | — |
| `e` | `´` | `e` → `é` | appends `’` | append `´` |
| `a` | `` ` `` | `a` → `à` | appends `’` | append `´` |
| `u` | `ˆ` | `u` → `û` | appends `’` | append `´` |
| `o` | `ˆ` | `o` → `ô` | appends `’` | append `´` |
| `i` | `ˆ` | `i` → `î` | appends `’` | append `´` |
| consonant (`c`, `n`, `t`) or `y` | `’` | appends `’` | appends `´` | append `´` |

- No accent cycles: tapping again after `é` gives `é’`, not `è`. `è`, `ù`, `ê`, `â` and the rest come from the letter's long press.
- The tap after a space was not measured.
- `´` here is how the inserted glyph renders, a spacing acute. Code points were not read.

**Long press while the key shows `’`** (after a consonant) ([capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-apostrophe.png)):

- **On screen, left to right:** `` ` ‘ ’ ' ``, with the straight `'` pre-selected, at the key.
- **Identification:** each variant was slid to and inserted after an `n`, then compared with the `’` that a tap inserts ([capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/11-apostrophe-variants-inserted.png): `n` + grave, `n‘`, `n’`, `n'`). This was done by glyph, not by code point.
- **Source:** this list is not in `Keyboard-fr.plist`. The nearest entry there, `Roman-Accent-.'`, is `" … ’ ‘ `` ` ``, which belongs to the combined `.'` key of other layouts.

**Long press while the key shows an accent** (after a space, `e`, `a` or `o`) ([capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/12-accent-key-longpress-in-context.png)):

| Context | On screen, left to right | Pre-selected | Release result |
|---|---|---|---|
| after a space | `¨ ˆ ˋ ´` | `´` | inserts `´` |
| after `e` | `¨ ˆ ˋ ´` | `´` | `e` → `é` |
| after `a` (keycap `` ` ``) | `¨ ˆ ˋ ´` | `´` | `a` → `á` |
| after `o` (keycap `ˆ`) | `¨ ˋ ˆ ´` | `´` | `o` → `ó` |

`Keyboard-fr.plist` has `Roman-Accent-´` = `´ ˋ ˆ ¨` with direction `left`. Read from the key outwards, that is the screen order after a space, `e` or `a`.

## Long presses on the letter keys

These were captured on lowercase keys. Capitals come from the file only, in the same order (`Roman-Accent-E`, …).

- **"On screen"** is the callout read left to right, with the pre-selected key in brackets.
- **"Opens"** is the file's `Direction`.
- **"File order"** is `Strings` in `Keyboard-fr.plist`.

| Key | On screen, left to right | Opens | File order (`Keyboard-fr.plist`) | Capture |
|---|---|---|---|---|
| `e` | **[e]** é è ê ë ę ė ē | right | é è ê ë e ę ė ē | [longpress-e](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-e.png) |
| `a` | **[a]** à â æ á ä ã å ā ª | right | à â ª a æ á ä ã å ā | [longpress-a](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-a.png) |
| `u` | ū ú ü ù û **[u]** | left | û ù u ü ú ū | [longpress-u](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-u.png) |
| `i` | ī į í ì ï î **[i]** | left | î ï i ì í į ī | [longpress-i](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-i.png) |
| `o` | º ō ø õ ó ò œ ô **[o]** ö | left (wraps: `ö` lands right of the key) | ô œ º o ö ò ó õ ø ō | [longpress-o](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-o.png) |
| `c` | **[c]** ç ć č | right | ç c ć č | [longpress-c](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-c.png) |
| `n` | ń ñ **[n]** | left | n ñ ń | [longpress-n](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-n.png) |
| `y` | ÿ **[y]** | left | y ÿ | [longpress-y](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-y.png) |
| `’` (after a consonant) | `` ` `` ‘ ’ **[']** | left | not in the file | [longpress-apostrophe](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-apostrophe.png) |

These keys have no variants; a long press shows only the key's own pop-up:

- **Row 1:** `q w r t z p`;
- **Row 2:** `s d f g h j k l`;
- **Row 3:** `x v b m`.

So there is no `ß` on `s`, no `ł` on `l` and no `ž` on `z`.

Captures with no variants:

- **Row 1:** [q](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-q.png), [w](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-w.png), [r](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-r.png), [t](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-t.png), [z](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-z.png), [p](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-p.png)
- **Row 2:** [s](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-s.png), [d](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-d.png), [f](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-f.png), [g](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-g.png), [h](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-h.png), [j](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-j.png), [k](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-k.png), [l](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-l.png)
- **Row 3:** [x](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-x.png), [v](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-v.png), [b](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-b.png), [m](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/longpress-m.png)

Long presses on the `123` and `#+=` pages were not captured. `Keyboard-fr.plist` lists `Roman-Accent-"` = `» « ” “ „ "` and `Roman-Accent-.` = `. ·`.

## Page 123

[Capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/03-page-123.png)

| Row | Keys, left to right |
|---|---|
| 1 | `1 2 3 4 5 6 7 8 9 0` |
| 2 | `- / : ; ( ) € & @ ”` |
| 3 | `#+=`, `. , ? ! ’` (5 wide keys), `⌫` |
| 4 | `ABC`, space, `⏎` |

The currency key is `€`, which `Keyboard-fr_CH.plist` sets as `UI-PrimaryCurrencySign`. The last key of row 2 renders as a curly closing `”`.

## Page #+=

[Capture](https://raw.githubusercontent.com/getdictus/dictus-ios/proofs/keyboard-languages-study/docs/agents/evidence/keyboard-languages-study/608-apple-swiss-french/captures/04-page-symbols.png)

| Row | Keys, left to right |
|---|---|
| 1 | `[ ] { } # % ^ * + =` |
| 2 | `_ \ \| ~ < > $ £ ¥ •` |
| 3 | `123`, `. , ? ! ’` (5 wide keys), `⌫` |
| 4 | `ABC`, space, `⏎` |

`$ £ ¥` are `UI-AlternateCurrencySign-1/2/3` in `Keyboard-fr_CH.plist`.

## What this means for #608

- **Rows:** 10 / 10 / 7. The 10th key of row 2 is the only departure from a German-style QWERTZ, and it is Apple's French accent key, not `ä`/`ö`/`ü`.
- **The `’` key is contextual:**
  - its tap applies `´` to `e`, `` ` `` to `a` and `ˆ` to `u`/`o`/`i` in place;
  - after a consonant, its tap types `’`.

  Dictus would need to decide whether to copy that behaviour or ship a plain `’` key with the accents on long press.
- **Long-press lists:** use the screen order, base letter first. The file order puts the base letter in the middle.
- **Punctuation:** none on the letters page. `.` and `,` live on the `123` page (row 3).

## Not covered

- Landscape, the iPad, and dark mode.
- Long presses on capitals (taken from the file).
- Long presses on the `123` and `#+=` pages.
- The tap on the accent key right after a space.
- Code points: the inserted glyphs were compared visually, never read as code points.
- A physical iPhone.
