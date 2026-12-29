# Onboarding and What's new

- **ID:** `onboarding`
- **Tier:** Gratuit (Free) — Pro scenes shown to all eligible devices
- **Targets:** DictusApp + DictusCore
- **Screens:** `app.onboarding.*` (14 steps), `app.whats-new`, `app.whats-new.expanded`. On iPad: [the onboarding card](screens.md#ipad-onboarding-card-1352) — see [screens.md](screens.md)

## Sub-features

- `onboarding.welcome`: Intro carousel, « Commencer ».
- `onboarding.language`: Language and keyboard layout.
- `onboarding.keyboard-setup`: Add the keyboard and turn on Full Access, with an explainer.
- `onboarding.apple-intelligence`: Wait for Apple Intelligence to be ready.
- `onboarding.pro-scenes`: Scenes for Smart Modes, voice notes, vocabulary and history.
- `onboarding.smart-mode-pick`: Pick three Smart Modes.
- `onboarding.model-download`: Download and prepare the recommended model.
- `onboarding.microphone`: Microphone permission.
- `onboarding.first-dictation`: A first dictation in a practice field. The field focuses itself and the keyboard opens with no tap; the globe animation, in the bottom of the onboarding's drawn iPhone (`onboarding.firstDictation.animation`), shows only once Apple's keyboard is up, between the field and the keyboard; Dictus's keyboard shows the mic banner (`onboarding.firstDictation.banner`). No focus within 1 s: « Touchez le champ pour ouvrir votre clavier », no animation. After 15 s on another keyboard without Dictus: « Continuer » (`onboarding.firstDictation.continue`) next to Skip. Three characters typed or dictated once Dictus has been up complete the step (#845). The animation's drawn Apple keyboard follows the iPhone's first language: its space bar reads « espace » / « space » / « Leertaste » / « espacio » and its globe-menu row « Français » / « English » / « Deutsch » / « Español », English for any other language; its letter rows are AZERTY in French, QWERTY otherwise (#915).
- `onboarding.stop-standby`: How to stop Dictus from the Dynamic Island.
- `onboarding.completion`: « C'est prêt ».
- `onboarding.ipad-card`: On an iPad the steps sit in a card on the brand background (#1352): 540 pt wide upright; 880 × 540 pt turned, the picture or controls on the left, title, text and buttons on the right. A window of compact width keeps the full page, as on iPhone.
- `onboarding.return-continues`: Return on a hardware keyboard presses the step's blue button (#1352). A held key counts once, a dimmed button ignores it, and over the Full Access sheet or the « Gardez Dictus ouvert » popup it closes only that.
- `onboarding.resume`: An interrupted onboarding resumes at the same step.
- `onboarding.whats-new`: An existing user sees the running version's highlights once after an update. Drag the grabber up for all changes below the highlights. Continue stays available while scrolling.

## How to get to it (user POV)

1. Install and open Dictus.
2. Follow « Commencer » → language → keyboard setup → … → « C'est prêt ».

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh          # READY … screen=onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id onboarding.primary
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-id onboarding.back 10                             # language step
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id onboarding.back
# jump to any step without walking through the ones before it:
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.onboardingStep -string smartModePick
# What's new:
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.hasCompletedOnboarding -bool YES
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.lastVersionSeen -string 1.8.0
```

At medium height, verify only the highlights appear. Drag the grabber to full height and find `whatsNew.more` (« Plus dans cette version »). Compare the rows against `## All changes` in file order, including titles repeated from the highlights. Scroll to the last sentence, return to the top and collapse. The extra heading and rows disappear. Repeat at an accessibility text size. On iPhone, use the VoiceOver headings rotor to reach the section and swipe through the title and sentence of each row.

### iPad card and Return (#1352)

On an iPad mini and a 13-inch iPad, open each step with `set-default dictus.onboardingStep` and turn the device. Nothing may sit under the blue button at the default text size: on an iPad mini turned to landscape, the language step (`app.onboarding.language`) must show all four rows of the keyboard preview. On `firstDictation` with Dictus selected, type one character and turn the iPad: the character and the focus stay, and Skip stays reachable. Drag the window's corner to a phone's width: the card gives way to the full page. At the largest accessibility text size (`xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large`), the intro's caption scrolls and « Commencer » stays in view on all three pages, in landscape and in a short window.

Send Return with `axe key 40 --udid <udid>`, a held key with `--duration 3`, and quick presses with `axe key-sequence --keycodes 40,40,40 --delay 0.45`: one step per press. Run each case at least five times: the key and its shortcut arrive in either order, so a wrong pairing shows only on some runs. The first Return makes iPadOS hide the on-screen keyboard for good, as with a real keyboard; to get it back, write `AutomaticMinimizationEnabled` to `NO` in `com.apple.keyboard.preferences` and `com.apple.Preferences`, then relaunch.

## Gotchas

- The running version needs a matching `ReleaseNotes/<version>/` directory. Without it there is no sheet. For #1039 the simulator proof uses unchanged 2.1.0 files copied into the 2.2.0 folder of a disposable app bundle. The [expanded capture](https://github.com/getdictus/dictus-ios/blob/proofs/1323/docs/agents/screens/app.whats-new.expanded.png) lives on the proof branch to keep PNGs out of the code diff.

- **Never tap `onboarding.primary` on the language step** unless a download is wanted: it starts the model download. Jump past it with `set-default dictus.onboardingStep`.
- `modelPreparation` downloads; `microphonePrompt` raises the system mic prompt; `firstDictation` records. Show them, do not complete them.
- On a 13-inch iPad, launch at `firstDictation`, select Dictus and rotate to landscape. Type one character, then resize the window with the keyboard still docked. Check that the practice field retains focus and the character, and that Skip remains above the keyboard and advances the step (#983, #1311). In a short window the header yields to the field and the mic banner. Keep the input under three characters until testing Skip.
- `firstDictation` reopens on the keyboard the device used last. To see the animation, long-press the globe (`Clavier suivant`) and pick an Apple keyboard; to see the banner, pick `Dictus, multilingue`. Typing three letters with the Dictus keyboard completes the step without a recording (Dictus keys are not in the accessibility tree: tap by coordinate).
- On a fresh simulator, iOS's own keyboard tips (« Type français et anglais », swipe typing) cover the keyboard the first time it opens. Their `Continue` buttons come in pairs, so tap them by coordinate.
- The 1 s fallback (« Touchez le champ… ») only shows when the focus fails, which a normal simulator run does not produce: neither Apple's nor Dictus's iPhone keyboard has a key that closes it.
- The step is resumed only while `dictus.hasCompletedOnboarding` is false.
