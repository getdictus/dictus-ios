# A Pro accent colour, keyboard first (#1186)

Study only: no product code changes with it. Can a Dictus Pro subscriber pick the colour
that is today's brand blue (`#3D7EFF`), and how far should it go? Measured on develop
`0fc65c15`, 2026-12-08, Xcode 27.2, iPhone 17 simulator on iOS 26.5.

## Verdict

1. **Feasible, and cheap at the core.** The blue is four tokens in `DictusColors.swift`,
   used 230 times in code. 234 occurrences minus the 4 declarations (`inventory.csv`).
   Turning the four `static let` into `static var` backed by one `@Observable` value
   repaints every SwiftUI screen, keyboard included. Not one call site changes.
2. **The keyboard follows a change live.** `viewWillAppear` rereads the colour. A Darwin
   ping (the IPC the project already uses) repaints a keyboard that is on screen,
   within the second. Today's `static let` would never change in a keyboard process
   that stays alive, and the simulator showed it does stay alive across appearances.
3. **Memory: no measurable cost.** At rest the keyboard sits at 32.3–32.6 MiB on the
   shipped build and 32.2–32.3 MiB with the prototype, 3 runs each. Ten live colour
   changes moved it by 0.1 MiB at most. The keyboard binary grows by 40 KB
   ([Memory](#memory)).
4. **A short palette of 6 colours, not a free picker:** Bleu, Violet, Orchidée,
   Sarcelle, Or, Graphite. Each has its own light and dark values, checked for WCAG contrast.
   Rose, Ambre and Orange are rejected: they are too close to the recording red.
   Indigo is rejected: it is too close to the blue.
5. **Pre-existing finding:** today's blue fails 4.5:1 for text in light mode, at 3.34:1
   on the app background and 2.49:1 for the keyboard's tinted pills. In dark mode it
   passes on the app's backgrounds, and its keyboard pill is at 4.20:1.
6. **Lot 1 = the keyboard and every screen drawn in code**, behind a switch that is
   off by default. It is 4 PRs of 1–2 days each.
7. **Not in lot 1:** the Live Activity (hard-coded hex, a separate process), alternate
   app icons, and the bitmaps (the icon and the onboarding stills). Paywall and
   onboarding need no work: a non-Pro user always sees blue.

## 1. Inventory

`scripts/inventory.py` counts every whole-word occurrence of the four tokens in the
Swift sources of all five targets. It counts comments apart, and fails if a file has no
screen assigned. `inventory.csv` is its output, one row per file. Exact counts, on `0fc65c15`:

| Screen | Files | `dictusAccent` | `dictusAccentHighlight` | `dictusGradientStart` | `dictusGradientEnd` | Total in code | In comments |
|---|---:|---:|---:|---:|---:|---:|---:|
| Keyboard | 7 | 22 | 0 | 3 | 2 | 27 | 0 |
| Home | 6 | 18 | 2 | 1 | 2 | 23 | 0 |
| Recording | 2 | 7 | 0 | 1 | 0 | 8 | 0 |
| Settings | 2 | 6 | 0 | 0 | 0 | 6 | 0 |
| History | 2 | 5 | 0 | 0 | 0 | 5 | 1 |
| Models | 6 | 18 | 2 | 0 | 0 | 20 | 0 |
| Onboarding | 18 | 80 | 1 | 2 | 2 | 85 | 0 |
| Paywall | 4 | 20 | 5 | 2 | 2 | 29 | 0 |
| Pro hub | 2 | 8 | 1 | 1 | 1 | 11 | 0 |
| App-wide tint (`MainTabView`) | 1 | 1 | 0 | 0 | 0 | 1 | 0 |
| Share extension | 1 | 1 | 2 | 0 | 0 | 3 | 0 |
| Shared components (DictusCore) | 5 | 6 | 1 | 3 | 2 | 12 | 1 |
| Declaration (`DictusColors.swift`) | 1 | 1 | 1 | 1 | 1 | 4 | 0 |
| **All** | **57** | **193** | **15** | **14** | **12** | **234** | **2** |

The issue's "about 206" was an estimate. The exact figure is 234 occurrences in code,
of which 230 are uses. There are also 2 mentions in comments. The 7 keyboard files are
the ones the issue named. **Widgets:** the only widget is the Live Activity
(`DictusWidgetBundle` declares nothing else). It does not use the tokens, see below.

### What changes, per screen

**Keyboard** (Swipe), 7 files plus the shared mic:

| File | Uses | What is drawn in the accent |
|---|---:|---|
| `DictusKeyboard/Views/ToolbarView.swift` | 13 | Armed Smart Mode label (13 pt semibold), the "Annuler" dictation-undo pill, the open-app pill, the "Coller la transcription" pill (each: accent text on a 12 % accent capsule), ringed icon pills and their halo, the gradient pill fallback, the `UIPasteControl` background |
| `DictusKeyboard/Views/SuggestionBarView.swift` | 4 | Autocorrect undo chip: accent text, 12 % tint, 35 % pulse |
| `DictusKeyboard/Views/SmartModeFanView.swift` | 4 | Highlighted fan row (25 % tint, accent label), the fan's gradient mic |
| `DictusKeyboard/Views/RecordingOverlay.swift` | 2 | Armed Smart Mode label during recording, 14 % capsule |
| `DictusKeyboard/Views/VoiceNoteReaderView.swift` | 2 | Current page dot, the insert capsule |
| `DictusKeyboard/Views/KeyboardPanelView.swift` | 1 | Selected tile fill in the panel |
| `DictusKeyboard/Views/KeyboardWaveformView.swift` | 1 | Waveform bars (`dictusGradientStart`) |
| `DictusCore/.../AnimatedMicButton.swift` | 5 | The mic's resting fill, its halos, the recording highlight. Shared with Home and Recording |

**Home** (Iris): `HomeView` (the gradient mic, links), `HomeSmartModeRing` (the Smart
Mode ring and its mic face in `dictusGradientEnd`), `ProBannerView`, `SwipeUpHintView`,
and the voice-note cards and stack. Everything is drawn in code: it all follows.
`HomeView` also draws `DictusLogo`, which must not follow (below).

**Recording**: `RecordingView` (accent link, the mic, `BrandWaveform`) and
`SwipeBackOverlayView` (the return-to-app overlay: glow, arrow, waveform).

**Settings**: `SettingsView` (selected sidebar row, links) and `SmartModeListView` (pins).
`MainTabView` sets `.tint(.dictusAccent)` on the whole tab hierarchy, so every `Toggle`,
`Button`, `Link` and `ProgressView` that does not set its own tint follows as well.
These indirect users are not in the counts above.

**History, Models**: links, progress tints, the selected model card's 10 % fill and
60 % stroke, the gauges.

**Onboarding**: 18 files, 85 uses. Illustration scenes in code (Smart Modes,
Vocabulary, Voice notes, History, Stop standby), page CTAs, the keyboard-setup checklist.
`GlobeKeyTutorialPage` also sets a `UITextView` caret tint once.

**Paywall and Pro hub**: CTAs, the selected plan's stroke, feature icons, the trial
announcement's gradient gift. The prototype run showed the trial sheet in Sarcelle
without touching its file.

**Share extension**: `ShareStatusView`, 3 uses. It follows if it reads the same value
(it links DictusCore).

### What stays fixed

`outside-tokens.csv` lists every blue drawn outside the four tokens, with its line:

- **Logo and icon tile.** `DictusLogo` draws its centre bar with `dictusGradientStart/End`,
  and `DictusIconTile` its glow with `dictusAccent`. With a customisable token, **the logo
  would change colour**. PR 2 pins both to brand constants (the prototype does).
- **Bitmaps:** the app icon (light, dark and tinted PNGs) and the 12 onboarding intro
  stills (`intro-a/b/c-still`, light and dark, fr and en). They stay blue.
- **State colours:** `dictusRecording` `#EF4444` and `dictusSuccess` `#22C55E`. They are
  separate tokens, untouched. The palette is checked for distance from both (section 2).
- **Apple's look in the keyboard:** the acting return key (`UIColor.systemBlue`,
  `KeyView.swift:379`) and the long-press accent highlight (`Theme.swift`) imitate Apple's
  keyboard and stay system blue. So do `.accentColor` in `SoundSettingsView` and
  `DebugLogView` (there is no AccentColor asset, so it is system blue). And so does
  `VoiceNotesScene`'s drawing of iOS.
- **Live Activity:** `DictusLiveActivity.swift` writes the blue as literals: `0x3D7EFF`
  5 times, `0x6BA3FF` 6 times, `0x2563EB` once. It does not move unless rewritten (section 4).
- **Two UIKit spots that need care in the keyboard:** `SwipeTrailView.swift:75` rebuilds
  `#3D7EFF` at 42 % as RGB. `ToolbarView.swift:1162` copies the token into a
  `UIPasteControl` once, in `makeUIView`. Neither is a SwiftUI body, so neither repaints
  on its own. PR 3 covers both.

## 2. Palette

`scripts/palette.py` (standard library only) computes every value and ratio below. It
writes `palette.csv` (values) and `contrast.csv` (every pair checked).

### Method

- **Contrast** is WCAG 2.x: relative luminance of linearised sRGB, ratio
  `(L1 + 0.05) / (L2 + 0.05)`. A translucent pill is first composited over its background.
- **Backgrounds checked.** Light: app background `#F2F2F7` and surface `#FFFFFF`
  (`dictusBackground`, `dictusSurface`), keyboard backdrop `#DDDFE3`, the 12 % accent pill
  over that backdrop, and the key `#FFFFFF`. Dark: `#0A1628`, `#161C2C`, the grouped cell
  `#1C1C1E` (Settings' `List`), backdrop `#171717`, the pill, and the key `#3D3D3D`.
- **How the keyboard backdrop was measured.** The code leaves it transparent
  (`Theme.swift`: `.clear` dark, alpha 0 light), and the system draws its material
  behind it. So it was read from the shipped build's screenshots: the empty toolbar area
  of the Dictus keyboard, in a Reminders title. `scripts/sample_pixels.py` takes the
  median of a 5 × 5 pixel square. Light `#DDDFE3`, dark `#171717`. The same script reads
  the mic at exactly `#3D7EFF` and the keys at `#FFFFFF` and `#3D3D3D`, which checks it.
  The material is translucent. Over a host whose content is very dark or very light
  behind the keyboard it will shift a little, and one host was measured.
- **Thresholds**, as briefed: 4.5:1 for text, 3:1 for icons and graphics. The
  accent-coloured labels of the keyboard pills are 13 to 15 pt semibold. That is below
  WCAG's "large text" (14 pt bold is 18.7 px), so they are held to 4.5:1.
- **Why white on the accent is held to 3:1.** Everything white drawn on the accent is a
  glyph (the mic) or a label of 15 pt semibold or more (CTAs). In dark mode, 4.5:1 for
  white on the accent *and* 4.5:1 for the accent on `#0A1628` cannot both hold. The
  first needs the accent's luminance at or below 0.183, the second at or above 0.211.
  Today's blue sits at 3.73:1 for white on it.
- **Adjusting.** Each colour keeps its seed's OKLCH hue and chroma. Only its lightness
  moves, by the smallest step that passes every check of that appearance (bisection).
  The highlight and the two gradient stops are then derived with the offsets the shipped
  blue has between its four tokens. Each colour keeps the blue's internal relationship.
- **State colours and twins.** A candidate is rejected if its OKLCH hue is within 40° of
  the recording red or the success green, or its OKLab distance to either is below 0.12.
  It is also rejected if it lies within 0.08 of a colour already kept.

### Candidates

| Colour | Seed | Hue gap to red (°) | Hue gap to green (°) | ΔE to red | ΔE to green | Verdict |
|---|---|---:|---:|---:|---:|---|
| Bleu (shipped) | #3D7EFF | 123 | 113 | 0.362 | 0.344 | kept |
| Indigo | #6366F1 | 108 | 128 | 0.338 | 0.381 | rejected: too close to Bleu (ΔE 0.064) |
| Violet | #8B5CF6 | 93 | 143 | 0.310 | 0.407 | kept |
| Orchidée | #C026D3 | 62 | 173 | 0.249 | 0.467 | kept |
| Rose | #EC4899 | 31 | 155 | 0.114 | 0.400 | rejected: too close to recording red |
| Sarcelle | #0891B2 | 164 | 72 | 0.317 | 0.222 | kept |
| Ambre | #D97706 | 33 | 91 | 0.118 | 0.257 | rejected: too close to recording red |
| Orange | #F97316 | 22 | 102 | 0.104 | 0.295 | rejected: too close to recording red |
| Or | #CA8A04 | 51 | 74 | 0.167 | 0.209 | kept |
| Graphite | #64748B | 128 | 108 | 0.249 | 0.268 | kept |

The closest pair kept is Sarcelle and Graphite, at ΔE 0.098.

### Values

| Colour | Appearance | `dictusAccent` | ΔL (OKLCH) | `dictusAccentHighlight` | `dictusGradientStart` | `dictusGradientEnd` |
|---|---|---|---:|---|---|---|
| Bleu, as shipped | both | `#3D7EFF` | | `#6BA3FF` | `#6BA3FF` | `#2563EB` |
| Bleu, adjusted | light | `#0D4DCA` | −0.151 | `#3E74CB` | `#3E74CB` | `#0035AD` |
| Bleu, adjusted | dark | `#4886FF` | +0.019 | `#76AAFF` | `#76AAFF` | `#306CEB` |
| Violet | light | `#6932CC` | −0.121 | `#7B65D0` | `#7B65D0` | `#5700B5` |
| Violet | dark | `#9871FF` | +0.049 | `#AE9EFF` | `#AE9EFF` | `#8455EA` |
| Orchidée | light | `#9500A6` | −0.109 | `#A353B4` | `#A353B4` | `#760082` |
| Orchidée | dark | `#D945EC` | +0.072 | `#E585F8` | `#E585F8` | `#C40DD5` |
| Sarcelle | light | `#006078` | −0.154 | `#467A8A` | `#467A8A` | `#00495D` |
| Sarcelle | dark | `#1596B7` | +0.015 | `#67B1C7` | `#67B1C7` | `#007E9C` |
| Or | light | `#795000` | −0.215 | `#8E6E44` | `#8E6E44` | `#5E3E00` |
| Or | dark | `#C88800` | −0.005 | `#DCAA67` | `#DCAA67` | `#AA7400` |
| Graphite | light | `#4A5A6F` | −0.093 | `#687585` | `#687585` | `#35455B` |
| Graphite | dark | `#7C8DA4` | +0.083 | `#9DAABB` | `#9DAABB` | `#65768E` |

### Contrast, light appearance

| Colour | `dictusAccent` | Text on `#F2F2F7` | Text on `#FFFFFF` | Text on backdrop `#DDDFE3` | Text on its 12 % pill | Icon on key `#FFFFFF` | White on accent | White on `dictusGradientEnd` |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Bleu, as shipped | `#3D7EFF` | 3.34 ✗ | 3.73 ✗ | 2.80 ✗ | 2.49 ✗ | 3.73 | 3.73 | 5.17 |
| Bleu, adjusted | `#0D4DCA` | 6.42 | 7.16 | 5.37 | 4.50 | 7.16 | 7.16 | 9.94 |
| Violet | `#6932CC` | 6.43 | 7.17 | 5.37 | 4.51 | 7.17 | 7.17 | 10.13 |
| Orchidée | `#9500A6` | 6.65 | 7.42 | 5.56 | 4.51 | 7.42 | 7.42 | 10.04 |
| Sarcelle | `#006078` | 6.39 | 7.13 | 5.35 | 4.51 | 7.13 | 7.13 | 9.95 |
| Or | `#795000` | 6.36 | 7.09 | 5.32 | 4.51 | 7.09 | 7.09 | 9.70 |
| Graphite | `#4A5A6F` | 6.31 | 7.04 | 5.28 | 4.51 | 7.04 | 7.04 | 9.75 |

### Contrast, dark appearance

| Colour | `dictusAccent` | Text on `#0A1628` | Text on `#161C2C` | Text on `#1C1C1E` | Text on backdrop `#171717` | Text on its 12 % pill | Icon on key `#3D3D3D` | White on accent | White on `dictusGradientEnd` |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Bleu, as shipped | `#3D7EFF` | 4.86 | 4.55 | 4.56 | 4.80 | 4.20 ✗ | 2.91 ✗ | 3.73 | 5.17 |
| Bleu, adjusted | `#4886FF` | 5.29 | 4.96 | 4.97 | 5.23 | 4.52 | 3.17 | 3.43 | 4.70 |
| Violet | `#9871FF` | 5.30 | 4.97 | 4.98 | 5.24 | 4.52 | 3.18 | 3.42 | 4.70 |
| Orchidée | `#D945EC` | 5.19 | 4.86 | 4.87 | 5.13 | 4.51 | 3.11 | 3.49 | 4.81 |
| Sarcelle | `#1596B7` | 5.25 | 4.92 | 4.92 | 5.19 | 4.50 | 3.14 | 3.45 | 4.70 |
| Or | `#C88800` | 6.02 | 5.64 | 5.65 | 5.96 | 5.06 | 3.61 | 3.01 | 4.03 |
| Graphite | `#7C8DA4` | 5.36 | 5.02 | 5.03 | 5.30 | 4.53 | 3.21 | 3.39 | 4.63 |

### What the tables say

- **Today's blue, in light mode, fails every text check.** Worst is the keyboard's
  tinted pills, at 2.49:1: the undo chip, the paste pill and the Smart Mode label.
  This predates #1186 and is independent of it. Nothing about it is decided here: the
  palette keeps the shipped blue untouched as its default. The "Bleu, adjusted" rows say
  what the same rule would make of it, if Pierre and Iris want it.
- **The binding constraint in light mode is the keyboard pill.** The app's backgrounds
  alone would allow much lighter values: Bleu `#2867E6`, Violet `#804EE8`, Orchidée
  `#BB1DCE`, Sarcelle `#007996`, Or `#966500` and Graphite `#617087` pass on `#F2F2F7`
  and `#FFFFFF` (same script, keyboard pairs left out). Two ways to keep the colours
  lively in light mode: a stronger pill tint, or a separate darker token for accent
  text. Both are later choices. Lot 1 uses the values above, which pass everywhere.
- **Or** is the weakest swatch. At 4.5:1 in light mode it becomes a brown, `#795000`,
  and only its dark value reads as gold. It is in the palette because it is the only warm
  colour that clears the recording red. It is the first one to drop if Pierre finds the
  light value too dull.
- **Gradients are decorative:** waveform bars, the gift, the halos. The state they
  accompany is also given by text or by the mic. `contrast.csv` records their ratios on
  every background with `info` as the threshold. No threshold is applied.

## 3. On the simulator

### Setup, and two things that differ from `docs/agents/simulator.md`

One simulator, created for this study and named after the branch: iPhone 17, iOS 26.5,
slimmed with `simslim --keep com.apple.remindd`. Xcode 27.2. `axe` 1.8.0, run from a
downloaded release; it is not installed on this Mac. Dictus Release builds: the shipped
`0fc65c15`, and the prototype on top of it.

- **Under Xcode 27.2 with the iOS 26.5 runtime, Réglages › Général › Clavier and
  Réglages › Apps › Dictus render blank.** Settings logs `PreferencesExtended.PreferencesPluginError`.
  Slimmed or not, same result: it was retried with `simslim off`. So Full Access cannot
  be granted by tapping, as `simulator.md` section 8 describes.
- **Full Access is the simulated device's TCC service `kTCCServiceKeyboardNetwork`.** It
  was granted with a row in the device's own database
  (`<device>/data/Library/TCC/TCC.db`, written while the device was shut down:
  `insert into access (service, client, client_type, auth_value, auth_reason, auth_version, flags) values ('kTCCServiceKeyboardNetwork', 'com.pivi.dictus.keyboard', 0, 2, 3, 1, 0)`).
  The keyboard then logged `fullAccess=true`. This touches the simulator's database
  only, not macOS. It belongs in `simulator.md`, which this PR leaves alone (doc-only,
  research folder).

### The prototype

Local and thrown away. It was never committed and its diff is not in this PR. Five files:

- `DictusCore/.../AccentTheme.swift` (new): an `@Observable` singleton holding the
  palette read from the App Group key `dictus.proto.accentPalette`. Colours are cached
  per palette. `select(_:)` writes the key and posts the Darwin notification
  `com.pivi.dictus.proto.accentChanged`.
- `DictusColors.swift`: the four `static let` become `static var` returning
  `AccentTheme.shared` colours. `Color(light:dark:)` gives the per-appearance values.
  Blue returns today's fixed `Color(hex:)`.
- `DictusLogo.swift`, `DictusIconTile.swift`: pinned to brand literals.
- `KeyboardViewController.swift`: rereads at `viewWillAppear`, and observes the Darwin
  notification. A test key `dictus.proto.accentRefresh` chooses `none` (read once per
  process, like today's `static let`), `appear`, or `darwin`.
- `DictusApp.swift`: a `-protoAccent <id>` launch argument calls `select`.

Why it works without touching a single call site: SwiftUI's Observation (iOS 17, the
project's minimum) records every `@Observable` property read *during* a `body`, whatever
the path. `Color.dictusAccent` reads `AccentTheme.shared.palette`, so every view whose
body uses a token depends on the palette and redraws when it changes.

### Does a change reach a keyboard that is already open?

The change was written the way the app writes it: the App Group key, then a Darwin post.
It was sent from outside the keyboard (`simctl spawn … defaults write` and
`simctl spawn … notifyutil -p`), with the Dictus keyboard on screen in a Reminders
title. The result was read off the mic's pixels (`sample_pixels.py` at 360,560 pt). The
keyboard process was the same one throughout (pid 16020).

| Refresh mode | Change made while the keyboard is shown | Next appearance (same process) | Result |
|---|---|---|---|
| `none`: read once per process (today's `static let`) | stays `#3D7EFF` | stays `#3D7EFF` (`appearNoReload`) | **never**, until iOS ends the process |
| `appear`: reread at `viewWillAppear` | stays violet `#6932CC` | sarcelle `#006078` | **at the next appearance** |
| `darwin`: `appear` + Darwin observer | violet, then orchidée `#9500A6`, repainted in place | (not needed) | **immediate**: the log's `reload reason=darwin` has the post's second |
| Real flow: app launched with `-protoAccent sarcelle`, then back to Reminders | the keyboard, alive in the background, got the ping (`reason=darwin changed=true`) | `viewWillAppear` found it already sarcelle (`changed=false`) | correct on return |

What was seen repainting is the mic and its halo, the only accent on an idle keyboard.
The tinted pills were not on screen during the test. They are SwiftUI bodies reading the
same token, so Observation redraws them the same way, but that was not seen. The UIKit
spots do not repaint on their own: the paste control and the light-mode swipe trail.
PR 3 handles them.

**Mechanism to ship: both.** The Darwin ping covers a keyboard on screen, which is the
live preview in the app's Appearance page when it uses a real text field. The
`viewWillAppear` reread covers a keyboard process that iOS suspended, and so missed the
ping (Darwin notifications are payload-free and best-effort, `DarwinNotifications.swift`).
`voiceNoteResultReady` already uses this "ping plus reread on appearance" pattern.

One defect of the prototype that PR 3 must not repeat: the observer was registered in
`viewDidLoad`. `DarwinNotificationCenter.addObserver` calls `CFNotificationCenterAddObserver`
every time, so a process that had built several controllers received each post 2 to 3
times (`changed=false repeated=2` in the log). It is harmless, since the reread is
idempotent, but the observer belongs at process level, registered once.

### Memory

**No measurable cost.** Tool and method are #555's (`docs/research/555-keyboard-memory/`).
The figure is `phys_footprint` of the `DictusKeyboard` process, read on the Mac with
`footprint -p <pid> --noCategories -f bytes`, in MiB. That is the number jetsam judges.
The pid is found through the device's UDID, so no other simulator on the Mac is ever read.

Release builds, alternated base, prototype, base, prototype, base, prototype. Each run
starts from a fresh keyboard process. Reinstalling the build ends the extension: nothing
was killed by hand, and each run checks that the pid changed. Steps:

1. Shown once in a Reminders title, then 30 s idle.
2. Ten colour changes while shown (App Group write plus Darwin post, 3 s apart), then 30 s idle.
   The base build ignores them: it has no key to read.
3. Ten more appearances, then 30 s idle.

| Build | Shown once | Peak | After 10 colour changes | Peak | After 10 more appearances | Peak |
|---|---:|---:|---:|---:|---:|---:|
| Base `0fc65c15`, run 1 | 32.5 | 33.5 | 39.1 | 39.2 | 38.7 | 40.3 |
| Base, run 3 | 32.6 | 33.5 | 32.6 | 33.5 | 39.0 | 40.6 |
| Base, run 5 | 32.3 | 33.3 | 32.3 | 33.3 | 38.9 | 40.4 |
| Prototype, run 2 | 32.3 | 33.2 | 32.4 | 33.2 | 32.2 | 33.7 |
| Prototype, run 4 | 32.2 | 33.1 | 32.2 | 33.1 | 39.0 | 41.0 |
| Prototype, run 6 | 32.3 | 33.3 | 32.3 | 33.3 | 39.3 | 40.9 |

- At rest the two builds are within 0.4 MiB of each other, in both directions: base
  32.3 to 32.6, prototype 32.2 to 32.3.
- Ten live repaints moved the prototype by at most 0.1 MiB (32.3 to 32.4, run 2), with
  peaks of 33.1 to 33.3. The colour cache holds four `Color` values per palette.
- The jump to about 39 MiB happens in **both** builds, at a different step each run (base
  run 1 already after step 2, prototype run 2 not at all). This is the deferred allocator
  step #555 describes: about 5 to 6.5 MiB of Malloc Small counted again seconds or minutes
  after the first appearance, while the live heap barely grows. It is not the colour.
- The keyboard binary grows from 14 856 KB to 14 896 KB (`du -k`, Release, with the
  prototype's `AccentTheme` linked in from DictusCore).

As #555 and `simulator.md` say, simulator memory is not device memory. What this shows
is the *difference*, which is nil within noise. The absolute level on an iPhone belongs to
PR 3's `needs-physical-test`. Raw lines: `memory.tsv`.

## 4. Positions

- **Paywall: no work, follow the token.** A user without Pro always has the blue: the
  effective colour is the stored one only while Pro is active. So the paywall a
  prospect sees is the brand paywall. A subscriber who opens it (to switch to lifetime)
  sees their colour, which is consistent with the rest of their app. The palette picker
  shows a non-Pro user a preview drawn with explicit colours. It never changes the
  global token.
- **Onboarding: no work, follow the token.** It runs before any purchase, so it is blue
  for everyone who sees it the first time. A Pro user who replays it sees their colour in
  the scenes drawn in code. The intro stills stay blue. It is a mismatch on a path almost
  nobody takes, and it is not worth pinning 85 uses for.
- **Live Activity: lot 2.** The widget extension is a separate process that uses no
  token. Making it follow means reading the palette from the App Group at render time,
  dark values only: the Live Activity is always on a dark surface. It also means
  replacing 10 of its 12 literals and keeping the 2 of the logo's centre bar (line 720). ActivityKit redraws on each update,
  so there is no live-refresh problem. About half a day. The Live Activity is small and
  short-lived, so a blue island next to a violet keyboard is a minor gap.
- **Alternate app icons: not now, a separate decision.** `setAlternateIconName` needs every
  icon in the bundle, declared under `CFBundleAlternateIcons` and compiled with
  `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`. That is three 1024 PNGs per colour
  (light, dark, tinted), so 15 more for 5 colours, each to produce and check. iOS always
  shows its own "You have changed the icon" alert, and an app may not suppress it. It can
  only be called from the app, not the keyboard. App Review accepts alternate icons that
  stay recognisably the same app, which these would. iOS 18's tinted Home Screen already
  lets a user tint the icon themselves, and Dictus ships a tinted variant
  (`AppIcon-1024-tinted.png`). It is optional, separate, and the last thing to do if at all.
- **Share extension:** follows for free if it reads the same value. It is in PR 2.

**Lot 1:** the keyboard, Home, Settings, Recording, History, Models, Pro hub, paywall and
onboarding as they are, and the Share extension, all through the token. **Not in lot 1:**
the Live Activity, alternate icons, the bitmaps, and fixing today's blue in light mode
(a decision for Pierre and Iris).

## 5. Pull requests

All behind one switch, off by default, on the « Clavier iPad » model (#1178): an App Group
key, a switch shown in Debug builds only, and a rule in DictusCore that returns the blue
in a Release build whatever is stored, without reading the store. The effective colour is
`stored palette` only if the switch is on, the build is Debug, and
`ProStatusManager.isProActiveStatic` is true. Otherwise it is blue, and the stored choice
is kept for when Pro returns.

| PR | Content | Files | Risk | Owner |
|---|---|---|---|---|
| 1 | `AccentPalette` (the 6 colours, light and dark, from `palette.csv`) and `AccentSettings` (key, switch, the effective rule above). Tests: `swift test` recomputes every ratio of section 2 and fails under 4.5 or 3; the Release and non-Pro rules. No visual change. | `DictusCore/Sources/DictusCore/Design/AccentPalette.swift` (new), `AccentSettings.swift` (new), `SharedKeys.swift`, `DictusCore/Tests/…/AccentPaletteTests.swift` (new) | Low: nothing reads it yet | Iris (the token is shared; Swipe reviews) |
| 2 | Tokens become `static var` backed by an `@Observable` `AccentTheme`. `DictusLogo` and `DictusIconTile` pinned to new brand constants (`dictusBrandGradientStart/End`). Switch off means the same pixels as today: compare screenshots before and after. | `DictusColors.swift`, `AccentTheme.swift` (new), `DictusLogo.swift`, `DictusIconTile.swift` | Medium: every screen reads the tokens. Mitigation: values identical while off, screenshot diff of Home, keyboard, paywall | Iris, Swipe reviews |
| 3 | Keyboard: reread at `viewWillAppear`; one process-level Darwin observer (`accentChanged` in `DarwinNotificationName`); `UIPasteControl` recoloured in `updateUIView`; `SwipeTrailView` reads the token in light mode. `needs-physical-test`: memory, and a change seen while the keyboard is shown. | `KeyboardViewController.swift`, `DarwinNotifications.swift`, `ToolbarView.swift`, `SwipeTrailView.swift` | Low to medium: the keyboard lifecycle (#166 does not apply, the height is not touched) | Swipe |
| 4 | App: Réglages › Apparence (or the Pro hub). The six swatches, a live preview, a Pro badge for free users, `select` (write plus Darwin post). The Debug switch on the Experiments page. The verification map gets the new screen (`features/`, `screens.md`). | `DictusApp/Views/AppearanceSettingsView.swift` (new), `SettingsView.swift`, `KeyboardExperimentsView.swift`, `Localizable.xcstrings`, `.claude/skills/verify-dictus-ios/features/…` | Low: a new screen behind a Debug switch | Iris |
| 5 (lot 2) | Live Activity reads the palette (dark values), keeps its logo | `DictusWidgets/DictusLiveActivity.swift` | Low | Iris |
| (open) | Today's blue in light mode: adopt the adjusted values, or another fix of the pills | `DictusColors.swift` or the pill views | A visible change for every user | Pierre decides |

PR 1 comes first. PRs 2 and 3 can then go in parallel, and 4 needs 2. Each is a 1-2 day
PR. The switch stays off in Release until Pierre has seen it on TestFlight in a Debug
build and said yes.

## 6. Recommendation

1. Feasible. The blue is four tokens with 230 uses, and the uses do not need touching.
2. Cost: 4 PRs of 1–2 days each for lot 1, plus half a day for the Live Activity in lot 2.
3. Live: the keyboard repaints on screen with a Darwin ping plus a reread at `viewWillAppear`.
4. Memory: no measurable cost, 32.2–32.6 MiB at rest with or without the prototype.
5. Ship 6 colours, not a picker: Bleu, Violet, Orchidée, Sarcelle, Or, Graphite.
6. Each colour gets its own light and dark values, all at 4.5:1 for text and 3:1 for icons.
7. Go as far as everything drawn in code: keyboard and app together, one token, no split.
8. The logo, the icons, the bitmaps and the red and green state colours stay fixed.
9. The Live Activity is lot 2. Alternate icons are a separate decision, most likely not.
10. Decide separately what to do about today's blue, which fails text contrast in light mode.

## Mock-ups

On the branch [`proofs/1188`](https://github.com/getdictus/dictus-ios/tree/proofs/1188/docs/agents/evidence/1186),
in `docs/agents/evidence/1186/`. They are not in this PR. The prototype build ran on the
simulator above, the status bar was fixed at 09:41, and each capture was resized to
874 px high (`sips -Z 874`), like `docs/agents/screens/`. Keyboard: the Dictus keyboard
in a Reminders title. Home: Dictus Pro on (the 14-day trial), no model installed.

| | Bleu (shipped) | Violet | Sarcelle |
|---|---|---|---|
| Keyboard, light | [keyboard-blue-light](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/keyboard-blue-light.png) | [keyboard-violet-light](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/keyboard-violet-light.png) | [keyboard-sarcelle-light](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/keyboard-sarcelle-light.png) |
| Keyboard, dark | [keyboard-blue-dark](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/keyboard-blue-dark.png) | [keyboard-violet-dark](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/keyboard-violet-dark.png) | [keyboard-sarcelle-dark](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/keyboard-sarcelle-dark.png) |
| Home, light | [home-blue-light](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/home-blue-light.png) | [home-violet-light](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/home-violet-light.png) | [home-sarcelle-light](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/home-sarcelle-light.png) |
| Home, dark | [home-blue-dark](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/home-blue-dark.png) | [home-violet-dark](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/home-violet-dark.png) | [home-sarcelle-dark](https://github.com/getdictus/dictus-ios/blob/proofs/1188/docs/agents/evidence/1186/home-sarcelle-dark.png) |

Extras, same three colours in both appearances: `trial-sheet-<colour>-<appearance>.png`,
the Pro trial announcement. Its file was not touched, and it follows the token anyway.

What to look at:

- **Checked by pixel, not by eye.** The mic in each keyboard capture is exactly the palette's
  value for that appearance: blue `#3D7EFF` in both; violet `#6932CC` light, `#9871FF` dark;
  sarcelle `#006078` light, `#1596B7` dark. The download button on Home is the same value.
  The logo's centre bar is `#3775F1` in all six Home captures, pinned as section 1 requires.
- **Bleu (shipped)** is the prototype with the default palette. Its mic reads `#3D7EFF`,
  the shipped value: the default changes nothing.
- An idle keyboard shows the accent only on the mic and its halo. The tinted pills appear
  only in context (an undo, a paste, an armed Smart Mode). The pills are what drive the
  light-mode values (section 2).

## Files

- `inventory.csv`: one row per file: screen, the four counts, uses in code, mentions in comments.
- `outside-tokens.csv`: every blue outside the tokens, and what happens to it.
- `palette.csv`, `contrast.csv`: every value and every ratio checked.
- `memory.tsv`: the raw footprint readings.
- `scripts/inventory.py`, `scripts/palette.py`, `scripts/sample_pixels.py`: run from the
  repository root, Python 3 standard library only.
