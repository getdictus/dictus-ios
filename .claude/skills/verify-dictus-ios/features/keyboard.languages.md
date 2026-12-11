# Keyboard languages and layouts

- **ID:** `keyboard.languages`
- **Tier:** Gratuit (Free)
- **Targets:** DictusKeyboard + DictusApp + DictusCore
- **Screens:** `kbd.panel`, `kbd.numbers`, `kbd.symbols`, `app.settings` — see [screens.md](screens.md)

## Sub-features

- `keyboard.language-switch`: Français, English, Español, Deutsch, switched from the keyboard panel (☰ held).
- `keyboard.layout`: AZERTY / QWERTY / QWERTZ per language.
- `keyboard.number-row`: « Rangée de chiffres » above the letters.
- `keyboard.default-page`: **retired (#888).** Was the « Page par défaut » ABC / 123 choice in Réglages; the setting is gone and the keyboard always opens on the letters. The ID stays retired, never reused.
- `keyboard.reopen-letters`: the keyboard always opens on the letters, even when it was hidden on 123 or `#+=` (#889; Android uses the same ID, #291).
- `keyboard.transcription-language`: Transcription language: « Suivre la langue du clavier » or fixed.
- `keyboard.open-app`: The panel's gear opens Dictus.
- `keyboard.return-key-type`: the return key follows the field's `returnKeyType`, as Apple's keyboard draws it (#1023): blue → in Safari's address bar (Go), blue magnifier in a search field, blue ↑ for Send, ✓ for Done, › for Next and Continue, plain ↵ elsewhere. Greyed, and a tap does nothing, while the field is empty and the host sets `enablesReturnKeyAutomatically` (Safari's address bar does). The words (« accéder », « rechercher »…) are VoiceOver labels in the keyboard's language, as on Apple's keyboard.
- `keyboard.hide-ipad`: on an iPad only, a hide-keyboard key (Apple's `keyboard.chevron.compact.down` glyph) ends the bottom row after return, on every page, as on Apple's iPad keyboard (#934). A tap, or a hold released, hides the keyboard (`UIInputViewController.dismissKeyboard()`, no Full Access needed); tapping the field brings it back. VoiceOver: « Masquer le clavier » / « Hide keyboard ». Shown when the hardware identifier starts with `iPad` (`HideKeyboardKey`, DictusCore), so in compatibility mode too, where the idiom reads `.phone`. Its unit comes out of the space bar: no other key moves, and an iPhone's row is unchanged.

## How to get to it (user POV)

1. In the Dictus keyboard, hold ☰ (top left).
2. Choose a language and a layout in the panel, close with ✕.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh full-access && .claude/skills/verify-dictus-ios/scripts/drive.sh select-keyboard
.claude/skills/verify-dictus-ios/scripts/drive.sh kbd menu-hold
.claude/skills/verify-dictus-ios/scripts/evidence.sh panel
.claude/skills/verify-dictus-ios/scripts/drive.sh kbd menu                                   # ✕ sits where ☰ was
```

The 123 and `#+=` pages: `drive.sh kbd abc` on the letters page presses the bottom-left key, which reads 123 there (`kbd.numbers`); `#+=` is the first key of the third row, at (+30, +187) pt from `inputView`'s origin (`kbd.symbols`); `kbd abc` goes back to the letters.

The bottom row is the same on the letters, 123 and `#+=` pages, in units of a 10-unit row: 123/ABC 1.25, emoji 1.25, space 5.5, return 2.0 (#877). On a 402 pt wide keyboard held upright the keys are laid out on Apple's key plane (`KeyPlaneGeometry`): the keycaps start 6.5 pt in from each side with 6 pt between them, and the outer keys' touch targets run to the screen edges, so the targets are 123/ABC 0 to 52.9 pt, emoji 52.9 to 102.25, space 102.25 to 319.5, return 319.5 to 402; `kbd abc` (+22), `kbd emoji` (+90) and `space` (+220) tap inside those cells. Rows sit where Apple's do: the letters' keycaps start 8 pt below the toolbar on a 54 pt pitch (iPhone 17), and turned, the keys are Apple's smaller ones (27.3 pt on a 35.3 pt pitch) at the bottom of the same grid. On the iPhone Duo the plane comes from `UIScreen.main`, the cover, so every pose gets the iPhone SE's plane; a Debug build's Réglages → Clavier → « Disposition iPhone Duo » (`settings.keyboard.duoKeyPlane`, App Group key `dictus.keyboard.duoKeyPlane`, off by default, off in Release whatever is stored; launch argument `-DictusDebugDuoKeyPlane YES`, #1157) reads the screen the keyboard is on instead: folded, Apple's 45 pt keys on a 56 pt pitch; open, Apple's rows (39 pt on 51.7 pt upright, 46 pt on 59.7 pt turned) need the Duo heights, and without them the keyboard draws its even grid there. The heights are a second Debug switch, « Hauteurs iPhone Duo » (`settings.keyboard.duoGridHeights`, App Group key `dictus.keyboard.duoGridHeights`, off by default, off in Release whatever is stored; launch argument `-DictusDebugDuoGridHeights YES`, #1158): on the Duo only, the grid is 216 pt folded (unchanged), 199 pt open and upright, 229 pt open and turned (286.25 pt with the number row), plus the 52 pt toolbar, so iOS reports a 305, 274 and 356 pt keyboard where Apple's is 304, 264 and 350; folded and turned keeps 170 pt. A fold, an unfold, a rotation or the switch rebuilds the grid when the posture moves: the log has `orientationMismatchReload … duoPosture=cover>openTurned` and `KeyboardHeightProvider action=duoGridHeight posture=… base=…`. Ordinary iPhones never read the switch. Folded and turned keeps the SE's turned plane. Ordinary iPhones keep their plane with the switch on. The keyboard reads the switch each time it lays out its keys (a page change, a new size). With the globe key (home-button iPhones) the row is globe 1.0, 123/ABC 1.5, emoji 1.5, space 4.0, return 2.0. On an iPad (globe included) it is globe 1.0, 123/ABC 1.5, emoji 1.5, space 3.0, return 2.0, hide 1.0 (#934, `KeyboardBottomRowWidths`).

On the AZERTY letters page the apostrophe key sits over the left end of return, and their targets meet halfway down the gap between the rows, as Apple's do. One exception (#1080, `ApostropheReturnBorder` in DictusCore): a tap in the top quarter row pitch of return's target (its half of the gap and the top 8 pt of its keycap), under the apostrophe's column, types the apostrophe when the word before the cursor is one French elides (c, d, j, l, m, n, s, t, qu, and the words ending in qu such as jusqu), in any case. Anywhere else, and after any other word, return stays return. To check it in a search field (iPhone 17, grid top 583.2 pt): tap c (161.5, 720.7), then (320.7, 752.0) or (331.4, 749.9), Pierre's two device taps. Expect `C'` in the field; after `bonjour` the same points run the search. Apple's French AZERTY on the iOS 26.5 simulator types return at both points in both contexts.

A space typed on either page after a digit or symbol also goes back to the letters, as Apple's keyboard does (#504). A space typed before any character stays on the page, and so does Return. To check it: `kbd abc`, tap `2` (second key of the first row), tap the space bar, and expect the letters page, its bottom-left key reading 123 again.

Reopen on letters (#889): `kbd abc` (123 page), then hide the keyboard with Safari's ✕ next to the address bar (`drive.sh tap-id CancelBarItemButton`, label « Fermer »), then tap the address bar again (`drive.sh tap-id TabBarItemTitle`). Expect the letters page, bottom-left key reading 123, and `<KBD> … action=registeredAppearance` in the log after the reopen. Same with `#+=`. On iOS the reset runs on each appearance only: moving to another field with the keyboard up does not trigger it (Android resets there too).

App side: `.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages`, `axe swipe --start-x 201 --start-y 600 --end-x 201 --end-y 350 --duration 0.4 --udid <udid>` (at rest the row sits under the floating tab bar, and a tap there switches to Modèles), then `.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Disposition, AZERTY"`.

Return key type (#1023): `drive.sh tap-id TabBarItemTitle` in Safari, select the Dictus keyboard, screenshot: the return key (bottom right) is grey with a faint →. Type one letter by coordinate: it turns blue with a white →. A field with the default type (Rappels, a new reminder's title) shows the plain grey ↵. The glyphs are drawn inside the keyboard's remote view, so `describe-ui` does not list them: the screenshot is the evidence.

## Gotchas

- `keyboard.hide-ipad` needs an iPad simulator (`iPad-mini-A17-Pro` on iOS 27.2 for #934): in Safari, a `data:text/html,<textarea>` page gives a field; select Dictus from the globe menu (« Clavier suivant », held). The key is in the accessibility tree as « Masquer le clavier » (iPad mini portrait: 668.5, 1033.5, 74.5 × 79.5 pt). `axe` was not on the machine for #934; the captures (portrait, landscape, dismissed, iPhone develop/branch) are on the `proofs/` branch named in its PR, not in the repo. A floating iPad keyboard, Stage Manager and a hardware keyboard were not tried.
- `keyboard.number-row` across a rotation (#982): with the keyboard up, the grid follows the orientation both ways, the row included. Row off, a hot portrait → landscape rotation gives the landscape height (iPhone 17: 175/227 pt), as a fresh landscape keyboard does; before #982 it kept the portrait 216/268 with a gap under the toolbar. The page stays as it was, as on Apple's keyboard: 123, `#+=`, caps lock and a single shift survive a rotation, fold or unfold, row on or off (an appearance still opens on the letters, #889). The log has `viewWillTransition to=…`, then `orientationMismatchReload` (row off) or `numberRowMismatchReload trigger=rotation` (row on), `reloadLayout_begin rebuild=transition keptPage=symbols1|symbols2|capslock|shifted|normal`, and `computeKbHeight … orientSource=scene|lastScene|screen`. To rotate: the general iOS 27.2 runtime ignores Device Hub's orientation event, so #982 turned the host app's scene with `requestGeometryUpdate` instead; without `axe`, its taps went through SimulatorKit's HID client from the Mac (the inner panel only on the Duo; tools on `proofs/1160`). On the iPhone Duo runtime (24B91016s), use the hinge helper of `docs/research/785-keyboard-iphone-duo/` (Appendix A) for folds and rotations. The declared height across a real rotation is checked on the iPhone (`kbd.keys`).
- `keyboard.return-key-type` in third-party apps (WhatsApp, Telegram, Google search, a bank's form) is checked on the iPhone: the simulator has only Apple's apps. Messages uses the default type and sends from its own button, so its return key stays ↵ with Apple's keyboard too.

- `keyboard.reopen-letters` cannot be told apart from the old behaviour in the simulator: there, iOS creates a new `KeyboardViewController` for every appearance (new `instanceID` at each `registeredAppearance`, measured on iOS 26.5 for a Safari hide/show and a Home round trip, #889), and a new controller starts on the letters anyway. The kept-controller case, where the page used to survive, is checked on the iPhone.
- Panel rows are inside the keyboard: tap them by coordinate from the screenshot (`kbd.panel`), then check the log (`presentAreaMode`).
- The gear's `intent=settings` URL has no route in the app: it only brings Dictus forward, and raises the openurl confirmation in the simulator.
