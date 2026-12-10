# PR #1212 (#1148) — a « . » key next to the space bar in address fields

Evidence for [PR #1212](https://github.com/getdictus/dictus-ios/pull/1212). Nothing here is in the PR itself.

## Setup

- Simulator `feature/1148-period-key-url-email`: iPhone 17, iOS 27.2 (24B8117), Xcode 27.2,
  slimmed with simslim. Created for the run, deleted after it.
- **No taps anywhere.** This machine has no touch injection (`axe` is not installed, T3 device
  access is off). So:
  - Keyboards are set in the device's `.GlobalPreferences.plist` (`AppleKeyboards`) while it is
    shut down. With `com.pivi.dictus.keyboard` first in the list, iOS 27.2 raises the Dictus
    keyboard in a new field without the globe menu.
  - Fields come from a throwaway one-file UIKit probe app (not committed) that focuses one
    `UITextField` at launch, its `keyboardType` picked by a launch argument: `.default`
    (text), `.URL`, `.emailAddress`, `.webSearch` (with `returnKeyType = .go`, as Safari's bar).
  - Dictus settings are written into the App Group plist with `simctl spawn defaults write`:
    `dictus.language` (`fr` / `en`), `dictus.keyboard.fieldPeriodKey` (the new switch).
- Full Access is not granted, so the bar reads « Accès complet requis » / « Full access
  required ». It changes nothing below the bar: the keyboard reads the App Group in the
  simulator either way.
- French: device fr-FR, Apple AZERTY – Français, Dictus French (AZERTY). English: device en-US,
  Apple QWERTY, Dictus English (QWERTY).

## Apple (step 1)

`apple-<fr|en>-<text|url|email|websearch>.png`. French and English give the same rows, except the
URL domain key (`.fr` / `.com`). Keycap widths in points on the 402 pt screen:

| Field | Apple's bottom row | « . » next to space |
|---|---|---|
| text | `123` 93 · space 191 · return 93 | no |
| URL | `123` 93 · `.` 60 · `/` 60 · `.fr`/`.com` 60 · return 93 | « . » but **no space bar** |
| e-mail | `123` 93 · space 93 · `@` 43 · `.` 43 · return 93 | yes, after `@` |
| web search | `123` 93 · space 182 · `.` 33 · Go 63 | yes |

The emoji key and the mic sit below the row, outside it.

## Dictus, before and after

- `before-<lang>-<field>.png`: develop at `99ba10a1`, with the switch key already written (develop
  ignores it).
- `after-switch-on-<lang>-<field>.png`: the PR, switch on.
- `after-switch-off-<lang>-<field>.png`: the PR, switch never written (the default, off).
- `compare-fr.png`, `compare-en.png`: the keyboard only, three rows — Apple, Dictus before,
  Dictus after with the switch on — and four columns: text, URL, e-mail, web search.

Keycaps, switch on, in an address field: space bar 105–277 pt (172 pt, was 105–317, 211 pt),
« . » 283–317 pt (34 pt, Apple's web search « . » is 33 pt), return unchanged at 323–396 pt.
The left end of the space bar does not move (#877).

Pixel comparison of the key area (y 1922–2482 px, the home indicator excluded) against develop,
`magick compare -metric AE`:

| | text | URL | e-mail | web search |
|---|---:|---:|---:|---:|
| FR, switch on | 0 | 6905 | 6905 | 6905 |
| FR, switch off | 0 | 0 | 0 | 0 |
| EN, switch on | 0 | 6346 | 6346 | 6346 |
| EN, switch off | 0 | 0 | 0 | 0 |

A text field is pixel-identical to develop with the switch on or off; the switch off is
identical everywhere.

## The row follows the field without a rebuild

`swap-1-text-field.png` → `swap-2-url-field.png` → `swap-3-back-to-text.png`: the probe app with a
text field and a URL field, focus moved by code every 6 s, the keyboard never leaving. The
App Group log for that run, in order:

```
action=viewWillAppear_entry …                       (once, at launch)
action=heightRecalc_viewWillAppear details=old=268.0 new=268.0
action=fieldPeriodKey details=shown=true field=url swapped=true
action=fieldPeriodKey details=shown=false field=standard swapped=true
```

No second `viewWillAppear`, no `reloadLayout_*`, no height write between the swaps: the declared
height (#166) is never touched.

## Keyboard bench (#954)

`tools/keyboard-bench/run.sh --langs fr --spatial`, 20 sentences, 669 letter taps, 152 space taps:

| Run | Final text | Taps (key, point, resolved) |
|---|---|---|
| develop `99ba10a1` | 0 wrong words, 0 missed space | — |
| PR, text field, switch off | identical `commits.tsv` / `texts.tsv` | identical |
| PR, text field, switch on (`--period-key`) | identical | identical |
| PR, URL field, switch on (`--field url --period-key`) | identical | only the 152 space taps move, to the centre of the shorter bar |

The runs aim at the bar's centre, so the URL row says nothing about a thumb used to the longer
bar; that is on the iPhone test.

## Not shown here

- The Experiments switch on the settings page, the 123 and `#+=` pages in an address field, and
  a tap on the key: each needs a tap.
- A real thumb on the shorter space bar: iPhone only (`needs-physical-test`).
