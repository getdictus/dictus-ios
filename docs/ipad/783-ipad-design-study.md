# iPad app design study (#783)

The design phase that the iPad plan of #783 skipped. The structure already merged (readable width #1172, sidebar #1175, Settings columns #1177) is the plumbing; this study says what the app should look like on an iPad, then how that carries over to the iPhone Duo, so Pierre can validate it before the next PRs. Tracking issue: #1182. Documentation only; the keyboard (iPad and Duo) is Swipe's (#785) and appears only where the app meets it.

## Choices to validate

| # | Choice | Recommendation | Alternative | See |
| --- | --- | --- | --- | --- |
| 1 | Navigation shell | `TabView` with `.sidebarAdaptable`: sidebar (280 pt) in landscape, floating tab bar at the top in portrait, the same code giving the side rail on the Duo and the bottom bar on iPhone. Replaces the root `NavigationSplitView` of #1175; #1177's Settings columns stay, inside the Réglages tab | Keep #1175: a `NavigationSplitView` with a sidebar in every regular-width window | [Home](#home-with-the-mic) |
| 2 | History | A destination of its own on iPad (sidebar item, tab in portrait): list and detail side by side, search in the list, ⌘F | Keep the swipe-up sheet over Home, as on iPhone | [History](#history) |
| 3 | Home | The mic on the axis of the content area, model, language and mode as chips above it, the last dictations next to it (a 320 to 360 pt column in landscape, a two-column grid under the mic in portrait). The « Modèle actif » and « Dictus Pro » cards leave Home (chips, sidebar) | iPhone Home at reading width: logo, two cards, mic, nothing else | [Home](#home-with-the-mic) |
| 4 | Recording | In place: Home's stage becomes the recording surface (timer, waveform, cancel and stop on the mic's axis), navigation stays on screen. ⌘N starts, Space stops, Esc cancels | iPhone's full-screen cover (Voice Memos and Just Press Record record full screen) | [Recording](#recording) |
| 5 | Models | Adaptive grid of cards: two columns on iPad mini and 11", three on 13" in landscape; installed models first | One column of cards at reading width | [Models](#models) |
| 6 | Pro hub and paywall | Hub as a sidebar destination (2 × 2 feature grid, button capped at 380 pt); paywall as a form sheet with its close button top-trailing, away from the window controls | Today's full-screen covers, close button top-leading (the audit's window-control conflict) | [Pro](#pro-hub-and-paywall) |
| 7 | Onboarding | A card centred on the brand background: 540 pt wide in portrait, 880 × 540 pt split illustration / text in landscape; Return continues | Full-screen pages, text at reading width | [Onboarding](#onboarding) |
| 8 | Duo, open | The inner display gets the iPad layout (it is regular × regular). A single centred column gets a leading margin equal to the system column on the right (84 pt), so the mic sits on the screen's axis; two-pane screens use the whole safe area | Centre in the safe area, as today: the mic lands 42 pt left of the screen's centre | [Duo](#iphone-duo) |
| 9 | Duo, half folded | Use the fold (`UIView.reservedRegions(kind: .division)`, a 40 pt band): book posture, mic left of the fold and the last dictations right of it; tabletop, text above the fold, mic below | Ignore the posture (Apple calls posture layouts optional) and show the open layout | [Duo](#iphone-duo) |
| 10 | "Wide" rule | Wide = horizontal **and** vertical size class regular. That covers iPad windows and the Duo's inner display, and still excludes a Pro Max in landscape (regular × compact) | Keep `AdaptiveLayout.isWide` (#1168): regular width **and** `.pad` idiom, which leaves the Duo's inner display on the iPhone layout | [Principles](#what-makes-an-app-pleasant-on-ipad) |
| 11 | Swipe-back screen (#1185) | One adaptive screen: the drawn device takes the window's real shape (size, per-corner radius, camera, the Duo's column) and shows the real recording stage scaled down, with the real `BrandWaveform`. Rendering: option A, a drawn device body with a thin bezel | Option B, the same screen with an outline only; or today's fixed iPhone with an imitation waveform | [Swipe-back screen](#swipe-back-screen) |
| 12 | Duo, closed (#1185) | Centred objects (logo, titles, mic, waveform, stop, onboarding illustration and button) on the **screen's** axis (233 pt), capped at 266 pt so they end 16 pt before the column; cards and lists stay in the safe area. Nothing passes under the time, the camera or the tabs (measured) | Today's centring in the safe area (axis at 191 pt, 42 pt left of the screen's centre) | [Closed Duo](#closed-duo-the-screen-axis) |

## How it was made

- **Mock-ups** are screenshots of a throwaway SwiftUI prototype, not drawings: real `TabView`, `NavigationSplitView`, sheets, Liquid Glass and system bars, at the devices' real point sizes. It was compiled outside the repository (`swiftc`, no Xcode project, no change to `Dictus.xcodeproj`, nothing pushed but its source on the proofs branch, [`prototype/`](https://github.com/getdictus/dictus-ios/tree/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/prototype)). Its data is invented and nothing in it records or transcribes. Copy is French, as in the app.
- **Devices:** simulators created for the study and deleted after it, iOS 27.2, light mode, status bar at 09:41: iPad Pro 11-inch (M5), iPad Pro 13-inch (M5), iPad mini (A20 Pro), iPhone Duo (iOS 27.2 iPhone19,4 runtime). Postures and rotations through Argent (`fold`, `rotate`).
- **Measures** come from a probe in the same prototype: window size, SwiftUI safe area, `UIWindow.safeAreaInsets`, size classes, idiom, `UIHingeInteraction` (status and angle), `UIView.reservedRegions` (fold and occlusion), and the frames of the system tab bar. Raw output: [`measures/`](https://github.com/getdictus/dictus-ios/tree/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/measures).
- **Captures** are at 1 px per point (1032 × 1376 for an iPad Pro 13 in portrait). Each screen also has an overview sheet with every device.
- **Not done:** no physical iPad or Duo, no Dynamic Type pass, no dark mode pass, no pointer or hardware keyboard (the simulator shows neither the hover effects nor the ⌘ shortcuts in a still).

## What makes an app pleasant on iPad

### Sources

Apple Human Interface Guidelines: [Designing for iPadOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ipados), [Layout](https://developer.apple.com/design/human-interface-guidelines/layout), [Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars), [Split views](https://developer.apple.com/design/human-interface-guidelines/split-views), [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars), [Pointing devices](https://developer.apple.com/design/human-interface-guidelines/pointing-devices), [Keyboards](https://developer.apple.com/design/human-interface-guidelines/keyboards), [The menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar), [Windows](https://developer.apple.com/design/human-interface-guidelines/windows), [Multitasking](https://developer.apple.com/design/human-interface-guidelines/multitasking).

WWDC: [Elevate the design of your iPad app](https://developer.apple.com/videos/play/wwdc2025/208/) (WWDC25), [Make your UIKit app more flexible](https://developer.apple.com/videos/play/wwdc2025/282/) (WWDC25), [What's new in UIKit](https://developer.apple.com/videos/play/wwdc2025/243/) (WWDC25), [What's new in SwiftUI](https://developer.apple.com/videos/play/wwdc2025/256/) (WWDC25), [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/) (WWDC25), [Get to know the new design system](https://developer.apple.com/videos/play/wwdc2025/356/) (WWDC25), [Elevate your tab and sidebar experience in iPadOS](https://developer.apple.com/videos/play/wwdc2024/10147/) (WWDC24), [Modernize your UIKit app](https://developer.apple.com/videos/play/wwdc2026/278/) (WWDC26).

iPhone Duo tech talks: [Design for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111466/), [Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461/), [Raise the bar with iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111462/) (title checked, transcript only skimmed).

### Principles, and what each changes for Dictus

| Principle | Source | What it changes for Dictus |
| --- | --- | --- |
| Lay out by size class, never by device, idiom or orientation. "Determine layout based on size classes, not device type or orientation." | Layout; WWDC26 278 ("Stop checking the user interface idiom for any layout decisions"); Duo talk 111461 | Choice 10. `AdaptiveLayout.isWide` reads the `.pad` idiom; the Duo's inner display is `.phone` and regular × regular (measured), so today it would get the iPhone layout on a 951 pt wide screen |
| Navigation adapts with the width: a tab bar that becomes a sidebar. "Consider using a tab bar first"; at larger widths the same tabs show as a sidebar | Tab bars; Sidebars; WWDC24 10147; WWDC25 208 | Choice 1. Measured with `.sidebarAdaptable`: sidebar 280 pt in landscape on all three iPads, floating tab bar 44 pt high at the top in portrait, side rail on the Duo |
| Minimise modal interfaces and full-screen transitions: "elevate the content people care about, minimizing modal interfaces and full-screen transitions" | Designing for iPadOS | Choices 2, 4, 6. History, recording and the Pro hub are sheets or covers today; on iPad they become places in the window |
| Keep text at a readable width, and size for a viewer about 3 feet away | Layout (readable content guide); Designing for iPadOS | Text and detail columns capped at 672 pt (#1172's value), cards at about 360 pt, the mic disc at 104 pt (72 pt disc in a 92 pt ring on iPhone today, `AnimatedMicButton`), labels at the system sizes |
| Window controls sit at the leading edge of the toolbar; primary actions go top-trailing; "Avoid creating custom window UI" | Windows; Toolbars; WWDC25 208 | No custom close button top-leading (the paywall and Pro hub conflict of the audit). Actions of a transcription (copy, share, Smart Mode, delete) in the detail's toolbar; the mode menu in Home's toolbar |
| The pointer adds to touch, with three effects: highlight for bar items, lift for a standalone glass control, hover for large elements; about 12 pt of hit padding | Pointing devices; WWDC25 208 | `hoverEffect(.lift)` on the mic, `.highlight` on cards and rows; every target at least 44 pt |
| Shortcuts for the frequent commands only, ⌘ as the modifier, all reachable without a keyboard; the iPad menu bar lists them | Keyboards; The menu bar; WWDC25 243 | ⌘N new dictation, Space stop, Esc cancel, ⌘F search History, ⌘1 to ⌘4 the destinations (View menu), ⌘, Réglages. Each one also has a button |
| Resizing never loses state: "Resizing an app should not permanently alter its layout"; split views collapse to a stack when narrow | WWDC25 208, 282; Split views | Layouts switch on width (thirds, halves, Stage Manager) without replacing views (the rule #1172 already follows). History collapses to list then detail; Home drops the side column below 800 pt |
| Liquid Glass belongs to the navigation layer; content stays content; one tinted primary action | Meet Liquid Glass; Get to know the new design system | Sidebar, toolbar, tab bar and the mic are the glass layer; cards and lists are plain grouped surfaces; the mic is the only tinted control on Home |
| On a foldable: compact outside, regular inside, "You don't want just a stretched out iPhone app"; bars move to a side; keep interactive elements out of the fold | Duo talks 111466, 111461; `UIHinge.h`, `UIViewReservedRegion.h` (iOS 27.1 SDK) | Choices 8 and 9; see [iPhone Duo](#iphone-duo) |

### Apps studied

Notes and Voice Memos are not installed on the iPad simulator (checked with `simctl listapps`), so Apple's apps are read from their App Store iPad screenshots; Reminders and Settings stand in for a current Apple app on the simulator. The App Store pages are the sources.

| App | What it does on iPad | For Dictus | Captures |
| --- | --- | --- | --- |
| [Notes](https://apps.apple.com/us/app/notes/id1110145109) (Apple) | Three columns: sidebar about 245 pt, note list about 295 pt with the selection highlighted, editor with text about 575 pt wide. Create action in the editor's toolbar, grouped glass capsules | History's list and detail; reading width in the detail | [1](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/apple-notes-1.jpg), [2](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/apple-notes-2.jpg) |
| [Voice Memos](https://apps.apple.com/us/app/voice-memos/id1069512134) (Apple, screenshots from the iPadOS 14 era) | Three columns; the red record button is centred at the bottom of the **list column**, not the window; recording goes full screen, dark | The record button belongs to the column it records into: the mic on the axis of Home's stage, not of the window | [1](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/apple-voice-memos-1.png), [2](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/apple-voice-memos-2.png) |
| [Superwhisper](https://apps.apple.com/us/app/superwhisper/id6471464415) | Standard sidebar (Home, Stats, Vocabulary, Modes, Models, Keyboard, Configuration) with Pro as the last row; History as a centred column about 660 pt wide; record control bottom-trailing | Closest information architecture to Dictus: a precedent for the sidebar, the Pro row at the bottom of it, and a capped History | [1](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/superwhisper-1.jpg), [2](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/superwhisper-2.jpg) |
| [Wispr Flow](https://apps.apple.com/us/app/wispr-flow/id6497229487) | Top tab bar (iPadOS 18+), full-width rows with no reading cap, small round record button bottom centre; its keyboard on iPad puts a round mic at the right end of a toolbar row | Shows the top tab bar choice; rows at full width read badly on a 13" | [1](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/wispr-flow-1.jpg), [2](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/wispr-flow-2.jpg) |
| [Otter](https://apps.apple.com/us/app/otter-transcribe-voice-notes/id1276437113) | Bottom tab bar and hamburger menu, single column at full width, floating mic bottom-trailing: an iPhone layout on an iPad | The "stretched iPhone" Pierre does not want | [1](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/otter-1.png), [2](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/otter-2.png) |
| [Just Press Record](https://apps.apple.com/us/app/just-press-record/id1033342465) | Full-screen red recording mode; in the library, list and detail with the record button in a full-width bottom bar | The immersive alternative to choice 4 | [1](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/just-press-record-1.png), [2](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/just-press-record-2.png) |
| Reminders and Settings (Apple, iPad simulator, iOS 27.2) | Sidebar with Liquid Glass, list and detail; Settings is the reference for #1177's columns | Current system look the mock-ups are built from | [Reminders](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/sim-reminders-ipad13-landscape.png), [Settings](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/references/sim-settings-ipad13-landscape.png) |

What they share: the good ones (Notes, Voice Memos, Superwhisper) give navigation a column, cap reading width, and tie the record action to the content it feeds. Otter and Wispr Flow let rows run to 840 pt and read as phone apps.

## Screen by screen

Each screen has an overview of every device, then the mock-ups at 1 px per point. Window sizes, measured: iPad mini 756 × 1158 pt, iPad Pro 11" 834 × 1210 pt, iPad Pro 13" 1032 × 1376 pt (portrait); safe area 32 pt top (status bar), 20 pt bottom.

### Home with the mic

- Sidebar in landscape (280 pt, system width), floating tab bar at the top in portrait: Accueil, Historique, Modèles, Réglages; Dictus Pro as the sidebar's bottom row.
- Mic 104 pt on the axis of the stage, not of the window; lift effect under the pointer; « ⌘N » under it. The long press that opens the Smart Mode ring stays.
- Model, language and Smart Mode as chips; the mode menu in the toolbar, top-trailing.
- Landscape: « Récentes » column, 320 pt (360 pt on 13") with a copy button per card. Portrait: two-column grid under the mic, 720 pt max (four cards, six on 13").

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/home.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/home-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/home-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/home-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/home-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/home-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/home-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-home.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-home.png) · [tabletop](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-home.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-home.png)

### Recording

- No cover: the stage becomes the recorder, navigation and « Récentes » stay on screen.
- Timer, waveform, language and mode; cancel (✕) next to stop (■), the stop exactly where the mic was.
- Space stops, Esc cancels. Dictus transcribes after the stop (batch), so there is no live text; the result lands first in « Récentes ».

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/recording.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/recording-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/recording-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/recording-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/recording-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/recording-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/recording-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-recording.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-recording.png) · [tabletop](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-recording.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-recording.png)

### History

- A destination, not a sheet: list column 300 to 380 pt, detail beside it, the selection highlighted.
- Search at the top of the list (⌘F), grouped by day.
- Detail text in title size, capped at 672 pt, selectable; metadata chips; raw text under it.
- Actions in the detail toolbar, top-trailing: copy, share, Smart Mode, delete. Two columns fit even on the iPad mini in portrait.

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/history.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/history-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/history-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/history-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/history-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/history-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/history-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-history.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-history.png) · [tabletop](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-history.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-history.png)

### Models

- Adaptive grid of cards (300 pt minimum): two columns on mini and 11", three on 13" in landscape; content capped at 1100 pt.
- « Sur cet iPad » (installed and Apple) first, then « Disponibles »; the active model outlined.
- A compare action in the toolbar instead of a long explanatory footer.

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/models.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/models-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/models-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/models-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/models-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/models-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/models-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-models.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-models.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-models.png)

### Settings

- #1177 as merged: Settings list (280 to 375 pt) and the page beside it; the page capped at 720 pt.
- In landscape the app sidebar is there too: three columns; Dictus Pro is the list's first row, as today.

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/settings.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/settings-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/settings-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/settings-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/settings-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/settings-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/settings-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-settings.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-settings.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-settings.png)

### Pro hub

- A sidebar destination, not a cover: page capped at 760 pt.
- The four features in a 2 × 2 grid with their status; the trial line and a button capped at 380 pt, centred.
- Trial status repeated in the sidebar's bottom row.

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/pro.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/pro-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/pro-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/pro-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/pro-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/pro-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/pro-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-pro.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-pro.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-pro.png)

### Paywall

- Form sheet (`presentationSizing(.form)`) over the hub; the window stays visible, dimmed.
- Close button top-trailing in the sheet's toolbar: never under the window controls (the audit's conflict).
- The three plans side by side.

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/paywall.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/paywall-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/paywall-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/paywall-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/paywall-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/paywall-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/paywall-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-paywall.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-paywall.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-paywall.png)

### Onboarding

- Brand background over the whole window, one card centred: 540 × 680 pt in portrait, 880 × 540 pt in landscape with the illustration left and text right.
- Progress in the illustration; « Passer » and « Commencer » at the card's bottom; Return continues.
- Duo closed: full screen, as on iPhone.

<img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/overview/onboarding.png?raw=true" width="900">

Full size: iPad mini [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/onboarding-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/mini/onboarding-landscape.png) · iPad 11" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/onboarding-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad11/onboarding-landscape.png) · iPad 13" [portrait](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/onboarding-portrait.png) · [landscape](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/ipad13/onboarding-landscape.png) · Duo [open](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-onboarding.png) · [half folded, book](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-onboarding.png) · [closed](https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-onboarding.png)


## iPhone Duo

### Measured

Simulator `iPhone-Duo`, iOS 27.2 (iPhone19,4 runtime). "Device portrait" is how Argent holds the device; on the open Duo it gives a landscape UI.

| Posture | Window (pt) | Size classes (h × v) | Safe area (top, leading, bottom, trailing) | Tab bar | Hinge | Fold band (`.division`) | Status column (`.occlusion`) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Open, landscape UI | 951 × 669 | regular × regular | 0, 0, 34, **84** | side rail: `UITabBar` x 882, 69 wide, full height; items platter 48 × 162 at x 879, y 483 | `fullyOpen`, 180° | present, inactive | 84 × 124 at x 867, y 0 |
| Open, portrait UI (device rotated) | 669 × 951 | regular × regular | 82, 0, 34, 0 | bottom bar, 83 high; platter 274 × 62 centred | `fullyOpen` | present, inactive | 144 × 82 at x 525, y 0 |
| Half folded, book (landscape UI) | 951 × 669 | regular × regular | 0, 0, 34, 84 | side rail, as open | `partiallyOpen`, 124° (2.16 rad) | **active: x 455, 40 wide, margins 20 each side** (hinge at x 475) | as open |
| Half folded, tabletop (portrait UI) | 669 × 951 | regular × regular | 82, 0, 34, 0 | bottom bar | `partiallyOpen` | **active: y 455, 40 high** | as open, portrait |
| Closed, portrait | 466 × 678 | compact × regular | 0, 0, 34, **84** | side rail: x 397, 69 wide; platter at x 394, y 492 | `closed`, 0° | none | 84 × 174 at x 382; camera 37 × 37 at x 399, y 29 |
| Closed, landscape | 678 × 466 | compact × compact | 0, **84**, 34, 0 (the column moves to the leading side) | rail on the leading side, platter at x 24, y 280 | `closed` | none | 84 × 82 at x 0; camera at x 29, y 29 |

So the "bar on the right" is a **system column 84 pt wide** on the trailing edge of the landscape inner display and of the closed cover display: the status bar sits at its top (84 × 124 pt), the tab bar's items at its bottom (48 × 162 pt platter), and toolbar buttons move into it as well (the prototype's mode button did). Every app gets it in its safe area, with or without a tab bar (a bare view measured the same 84 pt). The bottom 34 pt is the home indicator; there is no top inset in landscape.

### The balance rule

Today Dictus centres its content in the safe area, so on the open Duo the content's axis is at 433.5 pt on a 951 pt screen, 42 pt left of the screen's centre, with an empty band down the right. Two ways to balance it, by screen type:

- **One centred column** (Home, recording, onboarding, the Pro hub, the paywall): add a leading margin equal to the trailing inset minus the leading one (84 pt), so the column, and the mic, sit on the screen's axis. In code it is one modifier next to `readableContentWidth()`: `padding(.leading, max(0, trailing - leading))` in wide windows only.
- **Two panes** (History, Settings, Models): use the whole safe area; the panes, not a centred object, carry the balance.
- **Closed** (466 pt wide, compact): no mirrored margin, 84 pt more would leave 298 pt. Instead each centred object moves onto the screen's axis and the lists stay in the safe area: see [Closed Duo: the screen axis](#closed-duo-the-screen-axis) (choice 12). Apple's own apps do not do this: they keep their content in the safe area, but run their backgrounds, scroll views and sheets under the column.

Choice 8 picks this; the alternative is today's centring. Same Home, both ways:

| Today's centring (mic 42 pt left of centre) | Recommended: mirrored margin (mic on the axis) |
| --- | --- |
| <img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-home-today.png?raw=true" width="420"> | <img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-home.png?raw=true" width="420"> |
| <img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-recording-today.png?raw=true" width="420"> | <img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-recording.png?raw=true" width="420"> |

### Postures

- **Open:** the iPad layout of choice 10. Same tabs as the iPad, shown by iOS as the side rail; History, Settings and Models in two panes.
- **Half folded:** iOS publishes the fold as a reserved region of kind `.division`, 40 pt wide with 20 pt margins, active only while partly folded (measured). Nothing interactive goes in it. Book posture: the stage and mic left of the fold (455 pt), the last dictations right of it (372 pt before the column). Tabletop: what you read above the fold (last dictations, or the timer and waveform while recording), the mic and its chips below it, on the flat half, where the thumb is.
- **Closed:** iPhone layout (compact), History as today's sheet, the rail on the trailing edge and on the leading edge once rotated. Centred objects on the screen's axis (choice 12); nothing else Duo-specific beyond the safe area.

### Duo mock-ups

| Screen | Open | Half folded, book | Half folded, tabletop | Closed |
| --- | --- | --- | --- | --- |
| Home with the mic | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-home.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-home.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-home.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-home.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-home.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-home.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-home.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-home.png?raw=true" width="200"></a> |
| Recording | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-recording.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-recording.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-recording.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-recording.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-recording.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-recording.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-recording.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-recording.png?raw=true" width="200"></a> |
| History | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-history.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-history.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-history.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-history.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-history.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-tabletop-history.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-history.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-history.png?raw=true" width="200"></a> |
| Models | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-models.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-models.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-models.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-models.png?raw=true" width="200"></a> |  | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-models.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-models.png?raw=true" width="200"></a> |
| Settings | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-settings.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-settings.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-settings.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-settings.png?raw=true" width="200"></a> |  | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-settings.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-settings.png?raw=true" width="200"></a> |
| Pro hub | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-pro.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-pro.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-pro.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-pro.png?raw=true" width="200"></a> |  | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-pro.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-pro.png?raw=true" width="200"></a> |
| Paywall | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-paywall.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-paywall.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-paywall.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-paywall.png?raw=true" width="200"></a> |  | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-paywall.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-paywall.png?raw=true" width="200"></a> |
| Onboarding | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-onboarding.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/open-onboarding.png?raw=true" width="200"></a> | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-onboarding.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/half-book-onboarding.png?raw=true" width="200"></a> |  | <a href="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-onboarding.png"><img src="https://github.com/getdictus/dictus-ios/blob/7785bc356fab9ea8f576979b4e30690d38fa69c6/proofs/1183/duo/closed-onboarding.png?raw=true" width="200"></a> |

### Closed Duo: the screen axis

The cover display is 466 × 678 pt with an 84 pt system column on the right (safe area 0, 0, 34, 84). The column is only occupied at the top (camera 37 × 37 at x 400, y 29, then the time and status glyphs: the active `.occlusion` region is 84 × 174 at x 382) and at the bottom (the tab bar platter, 48 × 162 at x 394, y 492, on screens with tabs). Between y 174 and 492 it is empty.

**Rule tested.** A centred object (logo, title, mic and its label, waveform, timer, stop button, onboarding illustration, dots, « Commencer », « Passer ») gets `.frame(maxWidth: cap).offset(x: (trailing − leading) / 2)`: an offset of 42 pt puts it on the screen's axis (233 pt), and the cap, `2 × (466 / 2 − 84 − 16) = 266 pt`, makes it end 16 pt before the column. Backgrounds already ignore the safe area. Cards, lists, long leading-aligned text and the close and back buttons stay in the safe area (16 to 366 pt). This replaces the mirrored margin of choice 8 on a screen too narrow for it, and gives the same result: the mic on the screen's axis.

**Measured** (throwaway prototype on the `study783b-duo` simulator, iOS 27.2, frames read in the window's coordinates; raw output [measures/](https://github.com/getdictus/dictus-ios/tree/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/measures)):

| Screen | Element | Today (safe-area axis, 191 pt) | Proposal (screen axis, 233 pt) |
| --- | --- | --- | --- |
| Home | logo, « Dictus Pro », mic 92 pt, « Touchez pour dicter » | centred at 191; mic 145 to 237 | centred at 233; mic 187 to 279, label 172 to 294 |
| Home | « Modèle actif » and last transcription cards | 16 to 366 | unchanged, 16 to 366 (centre 191) |
| Recording | waveform | 16 to 366 (350 pt) | 100 to 366 (266 pt) |
| Recording | timer, stop button 96 pt | centred at 191; stop 143 to 239 | centred at 233; stop 185 to 281 |
| Onboarding | illustration | 26 to 356 (330 pt, its `maxWidth`) | 100 to 366 (266 pt) |
| Onboarding | title « Parlez. Dictus écrit. » (large title) | one line, 41 to 341 | two lines, 124 to 342 |
| Onboarding | « Commencer » | 24 to 358 | 100 to 366 |

**What passes under the column:** nothing, in either version. The rightmost drawn pixel of the proposal is at 366 pt, 16 pt before the column (382); the time and camera block (382 to 466 × 0 to 174) and the tab platter (394 to 442 × 492 to 654) stay clear on all three screens. The red outlines in the "measured" captures are the active occlusion regions as iOS reports them, the dashed orange box the tab platter, the yellow line the safe-area axis and the green line the screen's axis.

**What it costs.** The cap narrows what was wider than 266 pt: the waveform loses 84 pt, the onboarding illustration 64 pt and its button 68 pt, and the onboarding title wraps to a second line at large-title size. On Home the mic (233) and the cards (191) no longer share an axis; at 42 pt the offset reads as the column belonging to the screen rather than as a misalignment, but that is a judgement on the captures, not a measure.

**What system apps do** (Safari, Settings and Calendar on the same simulator): content stays in the safe area, centred near 191 pt (Calendar's « Continuer » runs from 46 to 344), so the study's "like every system app" was right about content only. Their backgrounds, scroll views and sheets run under the column (Calendar's welcome sheet spans the full 466 pt, Safari's scroll indicator sits at x 433 to 463), the toolbar buttons move into the column, and the home indicator is centred on the screen (150 to 316). Dictus' proposal goes one step further than Apple's apps by centring objects, not only backgrounds, on the screen.

**Half folded.** In the book posture the inner display keeps the same 84 pt column (safe area 0, 0, 34, 84, as open), but choice 9 splits the screen at the fold (the `.division` region, x 455, 40 pt wide): the stage left of the fold is centred in its own pane and the right pane (495 to 867) already ends at the column, so there is no single centred object to move. In tabletop the UI turns to portrait and the column becomes a strip at the top (144 × 82 at x 525), covered by the top inset; the rule does not apply either.

**Recommendation:** adopt it on the closed Duo for Home, recording and onboarding, with the 266 pt cap. It applies only when a side inset is at least 60 pt and the window is compact, which today means the closed Duo and nothing else.

| Screen | Today, then proposal, then both measured |
| --- | --- |
| Home | <a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/closed-duo/home-before-after.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/closed-duo/home-before-after.png?raw=true" width="760"></a> |
| Recording | <a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/closed-duo/recording-before-after.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/closed-duo/recording-before-after.png?raw=true" width="760"></a> |
| Onboarding | <a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/closed-duo/onboarding-before-after.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/closed-duo/onboarding-before-after.png?raw=true" width="760"></a> |

System apps on the closed Duo: [Safari](https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/system/duo-closed-safari.png) · [Settings](https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/system/duo-closed-settings.png) · [Calendar](https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/system/duo-closed-calendar.png).

## Swipe-back screen

`DictusApp/Views/SwipeBackOverlayView.swift`, shown in place of the navigation during a cold start from the keyboard (`MainTabView.swift:234-239`, `isColdStartMode`). The study missed it. Today it always draws an iPhone: `IPhoneMockupView` at a fixed 180 × 390 pt (`SwipeBackOverlayView.swift:46-48`), a fixed 36 pt corner (`:221`), a 58 × 16 pt island (`:226-229`), and 17 hand-picked bars that toggle between two heights (`:195-201`, `:235-251`) under « Écoute en cours... ». On an iPad or a Duo it shows the wrong device, and the bars look nothing like the recording screen's waveform.

### Design: one screen, the device derived from the window

The same view on every device; nothing reads the idiom or the model. The drawn device is the real window, scaled down:

| What is drawn | Derived from | Measured (iPhone 17 Pro · iPad Pro 11" · Duo open · Duo closed) |
| --- | --- | --- |
| Proportions | The window size, from a `GeometryReader` with `.ignoresSafeArea()` | 402 × 874 · 834 × 1210 · 951 × 669 · 466 × 678 |
| Corner radius, per corner | A window-sized `UIView` with `cornerConfiguration = .corners(radius: .containerConcentric())`, read with `effectiveRadius(corner:)` (public, iOS 26). Below iOS 26, 0.154 × the short side when the bottom inset is non-zero, else 0 | 62 · 30 · 55 · **8 on the hinge side, 59 on the other** |
| Camera on the screen | `UIView.reservedRegions(kind: .occlusion)` (iOS 27.1): the smallest active region of camera size | none (the iPhone reports the whole 402 × 54 status strip, not the island) · none · none · 37 × 37 at x 400, y 29 |
| Dynamic Island | Not published as a region of its own: drawn 124 × 36 at y 14 (measured on the simulator) when the top inset is at least 59 pt and there is no side column | 124 × 36 · – · – · – |
| Camera in the bezel | No hole and a top inset of 32 pt or less: a dot in the bezel, on the long edge in landscape (top), on the leading edge in portrait | – · leading edge · – · – |
| Duo column | A side inset of at least 60 pt: the time and status glyphs drawn in it, under the camera | – · – · 84 pt trailing · 84 pt trailing |
| Home indicator and the swipe guide | The bottom inset: a bar centred on the **window** (not the safe area), the blue dot and chevrons sliding along it | 34 · 20 · 34 · 34 |

The private `UIScreen._displayCornerRadius` gives 59 on all four corners of the Duo's cover display; the public concentric radius gives 8 on the hinge side, which is what the system's own concentric shapes use. The prototype read the private key only to compare; the screen uses the public value.

**Inside the drawn screen: the real recording stage, not an imitation.** RecordingView's stage, below its close button (`RecordingView.swift:182-201`: `BrandWaveform` 120 pt high with 16 pt margins, the timer 30 pt plus 8, the 100 pt mic slot plus 16 holding the 96 / 72 / 26 pt stop button, `:375-390`), moves into its own view, `RecordingStage`, which RecordingView then hosts unchanged. The swipe-back screen lays the same view out at the window's **true** size and insets, then `.scaleEffect`s it into the drawn device, so the type, spacing and colours are the app's own at every size, and any later change to the recording screen shows here for free. Its waveform is `BrandWaveform` (`DictusCore/Sources/DictusCore/Design/BrandWaveform.swift:238`) fed with `coordinator.bufferEnergy`, as `RecordingView.swift:288-297` does: during a cold start the recording is real, so the miniature moves with the user's voice. RecordingView is not on screen while this one is, so there is still one waveform and one display link. `IPhoneMockupView` (`SwipeBackOverlayView.swift:180-269`) is deleted.

**Colours come from the tokens.** The scaled-down stage, the swipe guide and the drawn status items read every colour from the `DictusColors` tokens (`dictusAccent`, `dictusAccentHighlight`, `dictusGradientStart` / `dictusGradientEnd`, `dictusRecording`, `dictusBackground`), never from a hard-coded value, so they follow the user's accent once #1186 makes it customisable.

**The page around it** is a decorative column with no tappable element, so it is centred on the screen's axis on every device (choice 12's rule), the device box capped at 320 × 52 % of the height on compact windows and 560 × 46 % on wide ones. Title, explanation and instruction keep their current strings and styles.

### Two renderings

Mock-ups from a throwaway prototype compiled outside the repository with the real `BrandWaveform`, `WaveformAnimation`, `ProcessingWaveform`, colour and glass files copied unchanged from DictusCore, at 1 px per point on simulators. The devices are drawn in code; no Apple device frame or image is used.

- **A, device (recommended):** a near-black body with a bezel of 1.8 % of the drawn short side (about 3 to 4 pt), a 1.2 pt edge highlight and a soft shadow; the screen inside with its real corners, camera and status items.
- **B, outline:** no body, a 1.5 pt white outline at the same bezel distance, as today's drawing, around the same screen.

A is recommended: Pierre asked for a realistic device, and the body is what makes a drawing a few centimetres tall read as a phone, a tablet or a Duo at a glance (the Duo's 8 pt hinge-side corners and its column are hard to see on an outline). B is lighter and closer to today; it is the fallback if A looks heavy on Pierre's device.

<a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/options-a-b.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/options-a-b.png?raw=true" width="900"></a>

| Device | Today, option A, option B |
| --- | --- |
| iPhone 17 Pro | <a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/iphone-compare.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/iphone-compare.png?raw=true" width="640"></a> |
| iPad Pro 11" (M5) | <a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/ipad-compare.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/ipad-compare.png?raw=true" width="640"></a> |
| iPhone Duo, open | <a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/duo-open-compare.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/duo-open-compare.png?raw=true" width="640"></a> |
| iPhone Duo, closed | <a href="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/duo-closed-compare.png"><img src="https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/swipeback/duo-closed-compare.png?raw=true" width="640"></a> |

### Is the bottom-edge swipe the right gesture?

- **Not testable on the simulator.** Neither `axe swipe` nor Argent's `gesture-swipe` reaches SpringBoard's system gestures: a swipe along the bottom edge left Safari in front on the iPhone and the iPad simulators, and even a swipe up from the bottom edge did not go home (the touch went to Safari's own toolbar). So nothing below is a device measure.
- **iPhone: yes.** Apple's iPhone guide ([Switch between open apps](https://support.apple.com/guide/iphone/switch-between-open-apps-iph1a1f981ad/ios)) describes swiping right along the bottom edge on Face ID iPhones.
- **Duo: very probably yes.** The same iPhone guide lists iPhone Duo with the bottom-edge swipe (read from a summary of the page, not verbatim). On both panels the home indicator is along the bottom edge of the UI and centred on the whole screen (150 to 316 pt on the closed display), so the gesture the screen draws is where the system's handle is. Not seen on the Duo: the « ◀ Réglages » back button that iOS shows top-leading when another app opened this one; the column shows the camera, time and status only.
- **iPad: uncertain.** Apple's [Stage Manager](https://support.apple.com/guide/ipad/organize-windows-with-stage-manager-ipad1240f36f/ipados) page says "Swipe left or right with one finger along the bottom edge of the screen"; the [Switch between apps](https://support.apple.com/guide/ipad/switch-between-apps-ipad619935ea/ipados) page, as read, does not mention it for the other multitasking modes. What is measured on the iPad simulator is the back button « ◀ Réglages » in the status bar, top-leading ([capture](https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/gesture/ipad-back-button.png); [iPhone](https://github.com/getdictus/dictus-ios/blob/76f91031c55f3cea246fe66cadba32031151cff9/proofs/1187/gesture/iphone-back-button.png)), shown when an app is opened from another (here with `simctl launch`, not the keyboard's path). If Pierre's iPad confirms the swipe in full-screen and windowed modes, the screen stays as drawn. If not, on a window without a home indicator (bottom inset 0) the screen teaches the back button instead: the guide moves to the top-leading corner of the drawn screen, and the instruction becomes the tap on the app's name.

## Where the app meets the keyboard

The keyboard is Swipe's (#785, #1157, #1158, #982); nothing here designs it. The app touches it at four places:

- **Onboarding, keyboard steps:** the card of choice 7 hosts the existing keyboard setup steps; the copy must say iPad where it says iPhone (audit of #783, item 7).
- **Hand-off:** when the keyboard asks the app to record, the app opens on Home. With choice 4 it lands on Home's stage in its recording state instead of a full-screen cover; the auto-return is unchanged.
- **Réglages › Clavier:** the page column of #1177; the « Disposition iPad » switch lives there until the flip.
- **Duo:** the keyboard's declared height and planes per posture are #1158 and #1157; the app's layouts above do not depend on them.

## What this changes in #783's plan

- Row 3 (#1175): the root becomes `.sidebarAdaptable` if choice 1 is validated; the sidebar items and the Pro row carry over.
- Row 5: History as a destination (choice 2) and the Models grid (choice 5), as planned; Home (choice 3) and in-place recording (choice 4) are new rows.
- `AdaptiveLayout.isWide` follows choice 10 before any Duo work.
- The flip (row 7) is unchanged and still last.

## Limits

- Simulator only. Pointer effects, hardware-keyboard shortcuts, the iPad menu bar and the window-control hit areas need Pierre's iPad.
- The Duo has no physical counterpart here; its numbers are the simulator's (iOS 27.2).
- The prototype draws the layouts, not Dictus' real views: spacing and type will move when the real screens are adapted.
- The swipe-back and closed-Duo mock-ups (#1185) come from a second throwaway prototype; its numbers are the simulator's, and the system back gesture could not be driven there.
