# #397 / PR #1259 — Smart Modes armed from the mic pill's VoiceOver actions

Not for merge: evidence only. Run on 2026-12-14, simulator « Dictus 397 » (iPhone 17, iOS 27.2, simslim, French device), Debug build of `4080d6db` **plus the proof patch below**. Debug keys: `dictus.hasCompletedOnboarding`, `dictus.debugProEntitlementForced`, `dictus.debugAppleIntelligenceForced`. Keyboard selected in Safari's address field.

## Why a patch, and what it does

- The simulator has no VoiceOver, so nothing here was heard: the rotor, the spoken value and the announcements are Pierre's iPhone test.
- AXe 2.3 cannot see inside a keyboard extension. In the host's tree the whole keyboard is one opaque `inputView` with no children ([axe-inputView.txt](axe-inputView.txt)), so `axe describe-ui` cannot show the pill's label, value or actions. AXe also deliberately does not perform custom actions.
- [proof-a11y-action-trigger.patch](proof-a11y-action-trigger.patch) adds, under `#if DEBUG`, to `KeyboardViewController` only:
  - `_AXSSetAutomationEnabled(1)` from the simulator's `libAccessibility.dylib`, so SwiftUI builds its accessibility elements without an assistive technology running (AccessibilitySnapshot's technique). Without it the hosting view had 0 accessibility children.
  - Darwin notifications `solutions.pivi.dictus.debug.a11yAction.<n>`, posted from the host with `xcrun simctl spawn <udid> notifyutil -p …`. The patch finds the element labelled « Dictée » and invokes its n-th `UIAccessibilityCustomAction` through its handler, as VoiceOver does. `.9` only logs the element's label, value and action names (`proofA11yDump`).
- No macOS permission was asked for: no Accessibility Inspector, no osascript.

## What was shown

[397-voiceover-actions.mp4](397-voiceover-actions.mp4), with [timeline.txt](timeline.txt) for the same 26 seconds (App Group log):

| t | Step | Screen | Log |
| --- | --- | --- | --- |
| 20:23:54 | Rest | [01-rest.png](01-rest.png): hint « Maintenez le micro pour les modes » | `label=Dictée value=Prête actions=Armer : Structuré\|Armer : Liste\|Armer : Traduction → EN` — the fan's order, no « Désarmer » |
| 20:23:58 | Action « Armer : Liste » | [02-armed-liste.png](02-armed-liste.png): Liste badge on the pill, « Liste » in the bar | `smartModeArmed details=mode=notes`, the gesture's line; then `value=Prête, Mode : Liste`, `…\|Désarmer` added |
| 20:24:05 | Long press on the mic (the gesture) | [03-fan-shows-liste.png](03-fan-shows-liste.png): the fan ticks Liste | `smartModeFanOpened entries=4`, released on the mic: `smartModeFanAborted` |
| 20:24:10 | Action « Armer : Structuré » | [04-armed-structure.png](04-armed-structure.png) | `smartModeArmed details=mode=structured`, `value=Prête, Mode : Structuré` |
| 20:24:16 | Action « Désarmer » | [05-disarmed.png](05-disarmed.png): badge gone | `smartModeArmed details=mode=normal`; `value=Prête`, « Désarmer » gone |

**Refusal** ([timeline-refusal.txt](timeline-refusal.txt), [06-refused.png](06-refused.png)): `dictus.debugAppleIntelligenceForced` set to NO, then « Armer : Liste ». Same path as a release on a greyed row: `smartModeFanAborted details=highlight=2` (Liste is row 2 of the fan), `dictationMessageSet reason=smartModeFan-unavailable`, and the toolbar shows « Apple Intelligence télécharge encore son modèle. Les modes marcheront ensuite. » Nothing was armed.

**Dictation start** ([timeline-dictation.txt](timeline-dictation.txt), [07-after-mic.png](07-after-mic.png)): Liste armed, mic tapped. `markRequested` ran with its new announcement line and the dictation went on as usual (hand-off to DictusApp, then `failed`: this simulator has no model). The announcement itself returns early without VoiceOver, so it is not observable here.

## Found during the proof, fixed in the PR

SwiftUI's `accessibilityActions` builder published the actions **last-first**: declared Structuré, Liste, → EN, the element's `accessibilityCustomActions` read → EN, Liste, Structuré. `ToolbarView` now feeds the builder the reversed list, and the dump above is after the fix. Measured on iOS 27.2 only: Pierre's test checks the rotor order on the iPhone.
