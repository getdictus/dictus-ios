# Suggestion bar dead zones

Not product code. Tap maps of the keyboard's suggestion bar before and after the fix on
`fix/suggestion-bar-dead-zones`. Before = `develop` `768c86b6`, after = `873b7db6`, Debug
simulator builds (`build-*.txt` is each keyboard bundle's `DictusBuildInfo.plist`).
`873b7db6` has the same tree as the pushed head `c7582b85`: only the commit message changed.
iPhone 17 Pro simulator, iOS 27.2, French, light mode, 2026-12-10.

## How the maps were made

One tap per grid point, from the Mac (`tools/hosttapd.m`, the SimulatorKit HID route of
`proofs/1160`'s `hosttap`). After each tap the host app (`tools/kbprobe.swift`) reports its
text; the field is put back by the host and the last letter retyped on the keyboard, so the
keyboard recomputes the same suggestions before the next tap. A tap that keeps the typed word
teaches it to the keyboard (`UserDictionary.learn`), which would switch the bar from
corrections to completions mid-map: after such a tap the learned words are deleted and the
keyboard is made to reappear (it reloads them in `viewWillAppear`). Driver: `tools/tapmap.py`,
drawing: `tools/drawmap.swift`. Raw results: `data/*.json`.

Colours: one green per slot (the suggestion taken), red = nothing happened, grey = a key was
typed, blue = the mic, not tapped (a tap there starts a dictation and leaves the host app).

| Map | Look, state | Grid | Before | After |
| --- | --- | --- | --- | --- |
| `capsules-*.png` | capsules (default, and Release), corrections for « bonj » | 4 × 4 pt | 29 % of the bar | 100 % |
| `classic-*.png` | classic (Debug switch off), same state | 8 × 4 pt | 11 % | 100 % |
| `predictions-*.png` | capsules, predictions after « Bonjour » | 8 × 4 pt | 18 % | 100 % |
| `apple.png` | Apple's French keyboard, « bonj » | 8 × 4 pt | 100 % of its bar (y 546–588) | |

`sheet-*.png` stack each pair (and Apple's bar under the capsule pair). `shots/` holds the
screenshots the maps are drawn on, `data/` the raw results, `tools/` the throwaway tools.

"The bar" is Dictus's toolbar band, y 531–583 pt on screen, left of the mic.

## What the maps show

- **Before**: a slot takes a tap only where something is drawn — the glyphs of its word,
  and the capsule's fill (its rounded ends included). Everything else in the bar is dead:
  above and below the word, between words, the dividers, the margins.
- **After**: three zones, full height and full width, dividers and margins included, from
  the screen's left edge to the mic, as on Apple's keyboard (`apple.png`).
- **Not the bar's**: the 17 pt band at the top of the keyboard (y 514–530) is dead before
  and after. It is outside the extension's view: Dictus's input view is 268 pt (52 bar + 216
  keys, `layoutSnapshot` in the keyboard log) inside a 360 pt keyboard frame
  (`keyboardDidChangeFrame`). Only rows 514–526 of the capsule map before were tapped there.

## Cause

iOS hands a keyboard extension only the touches that land on a pixel the extension draws. The
slots' `.contentShape(Rectangle())` (`DictusKeyboard/Views/SuggestionBarView.swift`, classic
look and capsule look) acts inside SwiftUI, which a touch on a clear pixel never reaches. The
keys (`KeyView`, `UIColor(white: 0.001, alpha: 0.001)`), the emoji panel
(`UIColor.keyboardTouchFill`, #503) and the voice note reader already work around it with an
invisible fill; the suggestion bar did not.

The slots were also smaller than the bar: 36 pt tall (`slotHeight`) in a 48 pt row, under the
toolbar's 4 pt top padding, after its 12 pt side margin, and 8 pt short of the mic. With the
fill alone those bands would have stayed dead.

## The fix

Each slot fills the bar's height and draws the invisible fill over the area it owns, which is
also its content shape: its own frame, the divider beside it, and for the outer slots the top
padding, the side margin and the gap before the mic (`SlotHitArea`, `touchTarget` in
`SuggestionBarView.swift`, `suggestionHitOutsets` in `ToolbarView.swift`). Nothing drawn moves:
the screenshots before and after are the same pixels.

Not checked here: a physical device (the simulator delivers touches through the same
extension boundary, but this is a touch behaviour), the iPad bar, dark mode, the undo chip.
