# iPad app audit and plan (#783)

Step 1 of "a real iPad app" (Dictus 2.2: big bugs, then a real iPad app, then iPhone Duo). Scope: **DictusApp on iPad**. The iPad keyboard belongs to Swipe's audit (#785); what was seen of it is listed in one short section and not studied.

The first pass of #783 (develop `a25d2dd3`, iOS 26.5, branch `chore/ipad-audit`) found the bugs filed as #983, #984, #985 and #986. This pass re-captures the app on today's `develop`, on the newest simulators, adds Split View thirds, Stage Manager, Dynamic Type and the code facts, and turns the gaps into a plan.

## How it was measured

- **Build:** `develop` at `c86b9b1a` (merge of #1142), Debug, Xcode 27.2, iOS 27.2 runtime. Both bundles' `DictusBuildInfo.plist` printed `c86b9b1a`.
- **Devices:** two simulators created for the run and deleted after it, both slimmed with simslim: iPad mini (A20 Pro) and iPad Pro 13-inch (M5). Nothing was measured on a physical iPad.
- **Seed** (App Group plist written from inside the device with the app stopped, as `verify-dictus-ios`'s `drive.sh set-default` does):
  - `dictus.hasCompletedOnboarding = YES` (after the onboarding captures);
  - `dictus.debugProEntitlementForced = YES`;
  - `dictus.downloadedModels = ["openai_whisper-small_216MB"]` and `dictus.activeModel` (cards only, no model files: nothing transcribes);
  - six hand-written records in `transcription_history.json`;
  - then the real 14-day trial, started from its announcement (« Commencer mon essai gratuit »).
- **Driving:** `axe` taps **do not land inside DictusApp's compatibility window** (they land in full-screen apps such as Settings), so taps and rotations went through a local XCUITest runner (built in `/tmp`, removed after). Landscape captures are rotated upright from the framebuffer.
- **Captures:** branch [`proofs/783-ipad-audit`](https://github.com/getdictus/dictus-ios/tree/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit) (proof-only, never merged), half resolution. Its README lists the naming.


## Root cause, unchanged since the first pass

Every target ships `TARGETED_DEVICE_FAMILY = 1` (`Dictus.xcodeproj/project.pbxproj:1984`, `:2011` for DictusApp; the keyboard, widgets, share extension and tests likewise, `:2039` to `:2188`). On iPadOS 26 and 27, DictusApp therefore runs as an **iPhone app in a compatibility window**: the idiom is `.phone`, the canvas is an iPhone's, and iPadOS scales it.

What that canvas does, measured from SpringBoard's tree:

| Situation | DictusApp window (pt) | Screen (pt) |
| --- | --- | --- |
| iPad Pro 13, portrait, default | 516 × 1376, centred | 1032 × 1376 |
| iPad Pro 13, landscape, default | 516 × 1032, centred (scaled down, about 37 % of the width) | 1376 × 1032 |
| iPad Pro 13, landscape, tiled half | 683 × 1032 | |
| iPad Pro 13, landscape, tiled third | 458 × 1032 | |
| iPad Pro 13, Stage Manager, zoom (largest) | 516 × 1376 | |
| iPad Pro 13, Stage Manager, resized smaller | 375 × 961 | |
| iPad mini, landscape, default | 378 × 756 | 1158 × 756 |
| iPad mini, landscape, tiled half / third | 574 × 756 / 388 × 756 | |

So the window can be tiled wider than an iPhone, and the layout then reflows to that width: that is where "iPhone-stretched" shows. The zoom button never goes wider than the portrait canvas.

## Code facts

| Fact | Where |
| --- | --- |
| iPhone only, all targets | `Dictus.xcodeproj/project.pbxproj:1984`, `:2011` (app), `:2039`–`:2188` (others) |
| Single scene: one recording, one audio session (reason beside `WindowGroup` in `DictusApp.swift`) | `DictusApp/Info.plist:44` `UIApplicationSupportsMultipleScenes = false` |
| Orientations: portrait, landscape left and right; no `~ipad` key, no upside down | `DictusApp/Info.plist:65` |
| `UIRequiresFullScreen` absent: the window can be tiled and resized | `DictusApp/Info.plist` |
| One `WindowGroup`, no `openWindow`, no `.commands` | `DictusApp/DictusApp.swift:487` |
| Root is a 3-tab `TabView` (Accueil, Modèles, Réglages), each in its own `NavigationStack`; no `sidebarAdaptable`, no `NavigationSplitView` anywhere | `DictusApp/Views/MainTabView.swift:230`–`266` |
| History is a sheet on Home | `DictusApp/Views/HomeView.swift:199` |
| Settings and Models are single-column `List`s | `DictusApp/Views/SettingsView.swift:207`, `DictusApp/Views/ModelManagerView.swift:158` |
| No size-class reading at all (`horizontalSizeClass`, `verticalSizeClass`: 0 uses) | `DictusApp/` |
| iPad detection is by hardware identifier on purpose, because the idiom says `.phone` in compatibility mode | `DictusCore/Sources/DictusCore/DeviceNoun.swift:18`, `DictusCore/Sources/DictusCore/HideKeyboardKey.swift:13`, `DictusApp/Onboarding/KeyboardSetupPage.swift:319` |
| Width caps exist in three onboarding views only | `WhatsNewView.swift:100` (560), `WelcomePage.swift:176` (330), `FullAccessExplainerPage.swift:173` (280) |
| Fixed-size fonts: 129 `.font(.system(size:))` calls; Dynamic Type is clamped in the Smart Mode ring and read by the paywall | `DictusApp/`, `HomeSmartModeRing.swift:355`, `:405`, `PaywallView.swift:32` |
| Keyboard shortcuts: none. Pointer: no `hoverEffect`. Drag and drop: none (only sheet grabbers) | `DictusApp/` |
| Paywall and Pro hub close cross floats top-left | `DictusApp/Views/PaywallView.swift:147`, `:319` |

## Screen by screen

"Broken" means wrong or unusable on iPad today. "Stretched" means it works but is an iPhone layout drawn wider.

| Screen | Broken | Stretched | Captures |
| --- | --- | --- | --- |
| Onboarding, welcome carousel | After a rotation, the carousel's page offset is wrong: the next page's text shows at the left edge (« ème. ») | Portrait iPhone canvas in both orientations | [Pro portrait](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-onb-03-portrait.png), [Pro landscape](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-onb-03-landscape.png), [mini](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/mini/mini-onb-02-portrait.png) |
| Onboarding, step 1 (language) | | Same canvas; the system keyboard comes up inside it in landscape | [Pro landscape](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-onb-04-language-landscape.png) |
| Pro trial announcement | | iPhone sheet in the canvas | [Pro](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-pro-trial-announcement-portrait.png) |
| Home | Landscape: canvas shrinks to about 37 % of the width, text gets small | Cards full width of a tile (683 pt in a half) | [Pro portrait](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-home-portrait.png), [landscape](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-home-landscape.png), [half tile](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-split-half-home-landscape.png), [third](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-split-third-home-landscape.png) |
| Models | | One long list; no grid even at 683 pt | [Pro](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-models-portrait.png), [mini landscape](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/mini/mini-models-landscape.png) |
| Settings + Clavier sub-page | | Single column; rows spread over a tile | [Pro](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-settings-portrait.png), [half tile](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-split-half-landscape.png), [Clavier](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-settings-keyboard-portrait.png), [mini third](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/mini/mini-split-third-landscape.png) |
| History | | A sheet over Home; on iPad it would be a column | [Pro](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-history-portrait.png), [mini](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/mini/mini-history-portrait.png) |
| Pro hub | The close cross sits where iPadOS puts the window controls: a tap on it opened the window controls instead of closing (seen once on the Pro 13, not captured; device check) | iPhone hero and cards | [Pro](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-pro-hub-portrait.png), [landscape](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-pro-hub-landscape.png) |
| Paywall | Same close-cross conflict. The CTA is greyed because the simulator has no StoreKit products: not an iPad bug | | [Pro](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-paywall-portrait.png), [mini landscape](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/mini/mini-paywall-landscape.png) |
| Split View | After a rotation the tile is lost: the window jumps back to the centred canvas and the neighbour goes full screen (#985, still open) | Everything, at 1/2 and 1/3 | [Pro half portrait](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-split-half-portrait.png), [after rotation](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-split-after-rotation-landscape.png), [mini after rotation](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/mini/mini-split-after-rotation-portrait.png) |
| Stage Manager | Zoom stops at the portrait canvas: the window cannot be made wide except by tiling | | [large](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-stage-manager-large-portrait.png), [small](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-stage-manager-small-portrait.png), [small, landscape](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-stage-manager-small-landscape.png) |
| Dynamic Type (AX XL) | Settings truncates « Suivre la la…du clavier »; Home's mic and tab bar do not grow with the text | | [Home](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-home-dynamictype-AXXL-portrait.png), [Settings](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/pro13-settings-dynamictype-AXXL-portrait.png) |
| Stats | Not on `develop` (#728), not captured | | |

Reference for the target layout: Apple's own Settings on the same simulator, a sidebar and a detail column ([capture](https://github.com/getdictus/dictus-ios/blob/4d57a00afcd37bf53fa104177169ff85d2e45b52/proofs/783-ipad-audit/pro13/ref-apple-settings-sidebar-portrait.png)).

Stage Manager: supported by the iPad Pro 13 simulator and tested there (Réglages → Multitâche et gestes → Stage Manager). Not tested on the iPad mini.

## Gaps against a real iPadOS app (HIG)

1. **No iPad idiom.** Until the device family includes iPad, nothing below can show: iPadOS keeps the app in an iPhone canvas. Adding iPad to a shipped app **cannot be undone on the App Store** (an update may not drop a device family), so the flip is the last, deliberate step.
2. **Navigation.** A tab bar at the bottom of a wide window; the HIG wants a sidebar (`TabView` with `.sidebarAdaptable`, iOS 18+, or a `NavigationSplitView`) in regular width, falling back to the tab bar in compact width (thirds, Slide Over).
3. **Layout.** No readable content width, no multi-column layout, no size-class branch: Settings, Models and the Pro hub stretch edge to edge. History is a sheet where iPad puts a column.
4. **Landscape and resizing.** Landscape and Stage Manager are handled by iPadOS scaling the canvas, not by the app. Rotation breaks the carousel and drops Split View tiles.
5. **Input.** No keyboard shortcuts (⌘1–3 for tabs, ⌘F for history search, a dictation shortcut), no pointer hover effects, no drag of a transcription into another app.
6. **Scenes.** One scene, by `Info.plist`. Multiwindow is not needed for Dictus (one recording, one audio session); keep it off and write the reason down rather than leave it implicit.
7. **Dynamic Type.** Mostly follows, but 129 fixed-size fonts and clamped controls mean the big sizes are untested on iPad widths.

## Keyboard, seen in passing (Swipe, #785)

Not studied here. From the first pass of #783 and #934: the iPhone layout stretched to the iPad width with no iPad keys (Hide Keyboard added by #934, merged), the same declared height in landscape, the recording panel stretched edge to edge. The keyboard is not part of the plan below.

## Plan: small PRs, app only

Order matters: PRs 1 to 6 change nothing on an iPhone and stay dormant while the app is iPhone-only (no regular size class, `.phone` idiom), so they can merge one by one without exposing a half-done iPad app. PR 7 turns them on.

| # | Goal | Files | Switch | Risk | Test |
| --- | --- | --- | --- | --- | --- |
| 1 | Close cross of the paywall and the Pro hub clears the iPadOS window controls; carousel keeps its page across a rotation | `PaywallView.swift`, `WelcomePage.swift` | none (bug fix, visible today) | low | **Pierre's iPad** (window controls), simulator for the rotation |
| 2 | Layout foundation: one size-class reader and a readable-width container, applied to Home, Models, Settings, Pro hub, onboarding | new `AdaptiveLayout.swift`, the five root views | none (no-op on iPhone) | low | simulator: iPhone unchanged (smoke test), iPad tiles capped |
| 3 | Root navigation: `.sidebarAdaptable` tabs (iOS 18+) in regular width, tab bar kept on iOS 17 and in compact width | `MainTabView.swift` | Experiments, « Disposition iPad », read only on an iPad | medium: voice-note sheet and trial sheet hang off the tabs today (`MainTabView.swift:239`, `:284`) | simulator, then **Pierre's iPad** after PR 7 |
| 4 | Settings in two columns (sections list + detail) in regular width | `SettingsView.swift`, its sub-pages' navigation | same switch | medium: many `NavigationLink`s, deep links into Settings | simulator |
| 5 | History as a column on iPad (list + detail) instead of a sheet; Models as an adaptive grid | `HomeView.swift`, `HistoryView.swift`, `TranscriptionDetailView.swift`, `ModelManagerView.swift` | same switch | medium | simulator; History content needs **Pierre's iPad** (real dictations) |
| 6 | Input: ⌘1–3 tabs, ⌘F history search, hover effects on cards, drag a transcription out as text | `MainTabView.swift`, `HistoryView.swift`, card views | none | low | **Pierre's iPad** with a hardware keyboard and trackpad |
| 7 | The flip: `TARGETED_DEVICE_FAMILY = "1,2"` for DictusApp and its extensions, `UISupportedInterfaceOrientations~ipad` with all four, iPad app icons, `UIApplicationSupportsMultipleScenes` kept false with its reason in a comment | `project.pbxproj`, `DictusApp/Info.plist`, `Assets.xcassets` | none possible (compile time). **Irreversible once on the App Store** | high | full pass on **Pierre's iPad**: onboarding, recording, keyboard hand-off (#986), Split View and Stage Manager, rotation |
| 8 | App Store: 13-inch iPad screenshots and listing check | `appstore` assets, ASC | none | low | none (ASC) |

Not planned: multiwindow (one recording, one audio session). Keyboard items (iPad keys, landscape height, recording panel): **Swipe**, #785.

Dependencies: 1 stands alone. 2 before 3, 4, 5. 3 before 4 and 5 (the sidebar hosts them). 6 after 3. 7 after 2–5 are merged and seen working in an internal build. 8 after 7.

What only an iPad can tell: the window-control conflict (1), real dictation and the keyboard hand-off after the flip (7), pointer and hardware keyboard (6). Everything else the simulator shows.
