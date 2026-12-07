# #1148 — Does Apple's French keyboard put « . » next to the space bar?

**No, not in a plain text field.** None of Apple's French keyboards does: France, Belgium,
Canada or Switzerland, in any layout, monolingual or paired with English. All 21 show
`123 | space | return`. Apple adds « . » only in web search, URL and e-mail fields, and the
bottom row there is the same for every keyboard.

## How this was captured

- Simulator `swipe-1148`: iPhone 17, iOS 27.2 (24B8117), Xcode 27.2, slimmed with simslim.
  It was created for the run and deleted after it. Device language fr-FR, region fr_FR.
- **Keyboards were set through the simulator's preferences plist, not through Settings.**
  This machine has no touch injection (`axe` is not installed, and T3 device access is off),
  so Settings › Général › Clavier › Claviers could not be driven. For each keyboard, the
  device was shut down, `AppleKeyboards` in `data/Library/Preferences/.GlobalPreferences.plist`
  was set to `[<input mode>, emoji]`, and the device was booted again.
- The layouts offered per region come from the iOS 27.2 runtime itself:
  `TextInput_fr.bundle/InputMode_fr.plist`, key `UIKeyboardSupportedInputModes › SWLayouts`
  (iPhone). Display names come from `KeyboardSettings.bundle/fr.lproj/KeyboardLayouts.strings`.
- **Fields.** Safari was tried first. It focuses an `autofocus` input but never raises the
  keyboard without a real tap. Instead, a throwaway one-file UIKit probe app (not committed,
  compiled with `swiftc` and installed only on this simulator) focuses one `UITextField` at
  launch, picked by a launch argument:
  - normal: `UIKeyboardType.default`
  - URL: `.URL`
  - web search: `.webSearch`, the type of Safari's address bar
  - e-mail: `.emailAddress`
- The slide-to-type intro was dismissed with `DidShowContinuousPathIntroduction` in
  `com.apple.keyboard.preferences`.
- Widths are in points, measured off the screenshots (3 px per pt). The key row is 387 pt
  wide on this 402 pt screen.

## Bottom row by field (identical on all 19 monolingual keyboards)

| Field | Bottom row, left to right | « . » next to space | Widths (pt) |
|---|---|---|---|
| Normal (`.default`) | `123` · space · return | **no** | 91 · 189 · 91 (space = 49% of the row) |
| Web search (`.webSearch`, Safari's bar) | `123` · space · `.` · Go | **yes** | 91 · 180 · 31 · 61 |
| E-mail (`.emailAddress`) | `123` · space · `@` · `.` · return | **yes** (after `@`) | 91 · 91 · 41 · 41 · 91 |
| URL (`.URL`) | `123` · `.` · `/` · `.fr` · return | no space bar at all | 91 · 58 · 58 · 58 · 91 |

The emoji key and the dictation mic sit below the row, outside it, as on every iPhone without
a Home button. Two notes:

- In web search, Apple takes most of the « . » from the return key: Go is 61 pt against 91,
  and the space bar loses only 9 pt.
- The URL row's domain key read `.fr` on every keyboard, the Canadian and Swiss ones included,
  although their bundles list `.com .ca` and `.com .ch`. It probably follows the device region
  (fr_FR); that was not tested further.

## Keyboards captured

`<id>-text.png` is the full screen in a normal field. `<id>-fields.png` is the keyboard in the
four fields side by side: normal, URL, web search, e-mail.

| Keyboard | Layout (as Settings names it) | Input mode set | Normal | URL | Web search | E-mail | Files |
|---|---|---|---|---|---|---|---|
| Français (France) | AZERTY – Français (default) | `fr_FR@sw=AZERTY-French` | no « . » | no space | « . » | `@` `.` | `frFR-azerty-fr-*` |
| Français (France) | AZERTY | `fr_FR@sw=AZERTY` | no | same | same | same | `frFR-azerty-*` |
| Français (France) | QWERTY – Français | `fr_FR@sw=QWERTY-Accents` | no | same | same | same | `frFR-qwerty-fr-*` |
| Français (France) | QWERTY | `fr_FR@sw=QWERTY` | no | same | same | same | `frFR-qwerty-*` |
| Français (France) | QWERTZ | `fr_FR@sw=QWERTZ` | no | same | same | same | `frFR-qwertz-*` |
| Français (Belgique) | AZERTY – Français (default) | `fr_BE@sw=AZERTY-French` | no | same | same | same | `frBE-azerty-fr-*` |
| Français (Belgique) | AZERTY | `fr_BE@sw=AZERTY` | no | same | same | same | `frBE-azerty-*` |
| Français (Belgique) | QWERTY – Français | `fr_BE@sw=QWERTY-Accents` | no | same | same | same | `frBE-qwerty-fr-*` |
| Français (Belgique) | QWERTY | `fr_BE@sw=QWERTY` | no | same | same | same | `frBE-qwerty-*` |
| Français (Belgique) | QWERTZ | `fr_BE@sw=QWERTZ` | no | same | same | same | `frBE-qwertz-*` |
| Français (Canada) | QWERTY – Français (default) | `fr_CA@sw=QWERTY-Accents` | no | same | same | same | `frCA-qwerty-fr-*` |
| Français (Canada) | QWERTY | `fr_CA@sw=QWERTY` | no | same | same | same | `frCA-qwerty-*` |
| Français (Canada) | AZERTY | `fr_CA@sw=AZERTY` | no | same | same | same | `frCA-azerty-*` |
| Français (Canada) | QWERTZ | `fr_CA@sw=QWERTZ` | no | same | same | same | `frCA-qwertz-*` |
| Français (Suisse) | QWERTZ – Français (default) | `fr_CH@sw=QWERTZ-Accents` | no | same | same | same | `frCH-qwertz-fr-*` |
| Français (Suisse) | QWERTZ | `fr_CH@sw=QWERTZ` | no | same | same | same | `frCH-qwertz-*` |
| Français (Suisse) | AZERTY | `fr_CH@sw=AZERTY` | no | same | same | same | `frCH-azerty-*` |
| Français (Suisse) | QWERTY – Français | `fr_CH@sw=QWERTY-Accents` | no | same | same | same | `frCH-qwerty-fr-*` |
| Français (Suisse) | QWERTY | `fr_CH@sw=QWERTY` | no | same | same | same | `frCH-qwerty-*` |
| French + English | AZERTY – Français | `fr_FR@sw=AZERTY-French` + `en_US@sw=AZERTY-French` | no; `123` `😀` space return | `123` `😀` `.` `/` `.fr` return | `123` `😀` space `.` Go | `123` `😀` space `@` `.` return | `ml-frFR-enUS-*` |
| French + English (Canada) | QWERTY – Français | `fr_CA@sw=QWERTY-Accents` + `en_CA@sw=QWERTY-Accents` | as above | as above | as above | as above | `ml-frCA-enCA-*` |

Every input mode ends with `;hw=Automatic`.

- **What the layouts show.** The screenshots prove the layout but not the region: the space
  bar carries no language label with a single keyboard, so the region is the one written to the
  plist. AZERTY – Français adds the `´` accent key on row 3. QWERTY – Français and
  QWERTZ – Français put it at the end of row 2.
- **The French + English rows.** iOS 27.2 offers « Clavier multilingue / bilingue » (strings in
  `KeyboardSettings.bundle`). How Settings stores that merge is not documented and could not be
  driven here, so these two rows are the two input modes on one layout. Their space bar reads
  `FR`, a globe appears under the keyboard, and the emoji key moves into the row (41 pt each for
  `123` and `😀`). The space bar stays 189 pt, and there is still no « . » in a normal field.

Also kept at full size: `frFR-azerty-fr-url.png`, `frFR-azerty-fr-websearch.png`,
`frFR-azerty-fr-email.png`, `ml-frFR-enUS-url.png`, `ml-frFR-enUS-email.png`.
