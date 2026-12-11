# PR #1212 (#1148) — no switch (flow of 2026-12-11)

Since the 2026-12-11 flow, a small visible change ships without a switch, as Apple's keyboard
does. The « . » key in URL, e-mail and web search fields is now always on. Evidence for
[PR #1212](https://github.com/getdictus/dictus-ios/pull/1212) at `9ba25505` (develop `803f9451`
merged in). The folder above was taken with the old switch.

## Setup

Same method as the [parent README](../README.md): simulator `feature/1148-period-key-url-email`
(iPhone 17, iOS 27.2, slimmed with simslim, deleted after the run), Dictus first in
`AppleKeyboards`, a throwaway one-file probe app that focuses one `UITextField` of the given
`keyboardType` at launch, no taps. French, AZERTY.

**Nothing turned on.** The App Group holds only `dictus.hasCompletedOnboarding` and
`dictus.language`; there is no `dictus.keyboard.fieldPeriodKey` key any more, and no launch
argument.

## Captures

`no-switch-fr-<field>.png`:

- [URL](no-switch-fr-url.png), [e-mail](no-switch-fr-email.png),
  [web search](no-switch-fr-websearch.png): `123` · emoji · a shorter space bar · « . » · return.
- [text](no-switch-fr-text.png): the whole space bar, unchanged.

Pixel comparison of the key area (y 1922–2482 px, home indicator excluded),
`magick compare -metric AE`:

| Field | vs develop (`../before-fr-*.png`) | vs the old switch on (`../after-switch-on-fr-*.png`) |
|---|---:|---:|
| text | 0 | 0 |
| URL | 6905 | 0 |
| e-mail | 6905 | 0 |
| web search | 6905 | 0 |

A text field is pixel-identical to develop; the address fields are pixel-identical to what the
switch used to turn on.

App Group log, one launch per field:

```
action=fieldPeriodKey details=shown=true field=url swapped=true
action=fieldPeriodKey details=shown=true field=email swapped=true
action=fieldPeriodKey details=shown=true field=webSearch swapped=true
```

The text field logs nothing: its row has no key, so there is nothing to swap.

## Keyboard bench (#954)

`tools/keyboard-bench/run.sh --langs fr --spatial [--field <kind>]`, 20 sentences, 669 letter
taps, 152 space taps. Develop `803f9451` against the PR (timing columns of `taps.tsv` left out):

| Run | `commits.tsv`, `texts.tsv` | Taps (key, resolved, point) |
|---|---|---|
| `--field standard` (the default) | identical | identical |
| `--field url` | identical | only the 152 space taps move (x 207.42 → 187.67, the shorter bar's centre) |
| `--field email` | identical | same |
| `--field webSearch` | identical | same |

0 wrong words and 0 missed space in every run.

## Not shown here

The 123 and `#+=` pages in an address field and a tap on the key (no touch injection on this
machine), and a real thumb on the shorter bar (iPhone, `needs-physical-test`).
