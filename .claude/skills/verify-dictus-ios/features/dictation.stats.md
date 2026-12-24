# Dictation stats

- **ID:** `dictation.stats`
- **Tier:** Gratuit (the Home figure and its share); the detail sheet is Pro
- **Targets:** DictusApp + DictusCore
- **Screens:** `app.home` (the card), `app.stats` (not captured) — see [screens.md](screens.md)

On every build, the App Store one included, since the « Statistiques de dictée sur l’Accueil » Experiments switch was retired (Pierre, 2026-12-18, #728). The figures come from `DictationTally` (App Group key `dictus.dictationTally`: words and seconds of audio per local day, counted for everyone since 2.0.0, no text stored) and are computed on the iPhone (`DictationStats`).

## Sub-features

- `stats.home-figure`: Home's card `home.stats.card`: « 7 derniers jours », the words dictated, and « environ N min gagnées » once enough audio is counted. Absent, not empty, while the last seven days hold nothing (`DictationStats.showsHomeFigure`).
- `stats.share`: the share button on the card (`home.stats.share`) and on the detail sheet (`stats.share`): an image of the figure through the system share sheet (`DictationStatsShareImage`). Its tagline names the device, « … qui reste sur votre iPhone » or « … votre iPad » (#1360). Free.
- `stats.detail`: a tap on the card. With Pro it opens the « Vos statistiques » sheet (`stats.screen`): the last days in bars, streaks, speaking pace, lifetime totals, the languages (from the History, so only with History on) and the privacy and time-saved footnotes. Without Pro it opens the paywall, the card showing a lock instead of the chevron; where the paywall cannot be reached (`PremiumFlags.paywallVisible` false) the card is a figure and nothing more.

## How to get to it (user POV)

1. Dictate at least once (keyboard or app) in the last seven days.
2. Open Dictus → Accueil: the card sits under the mic.
3. Tap the share button to send the figure; tap the card for the detail (Pro) or the paywall.

## Driving it with axe + Argent

A Debug build fills the tally without recording: `-DictusDebugSeedDictationStats YES` replaces it with 21 made-up days and, when History is entitled and empty, adds six dictations so the languages section shows. It overwrites the real counts (Debug only).

Without Pro, the card opens the paywall (the card shows a lock):

```bash
D=.claude/skills/verify-dictus-ios/scripts/drive.sh
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
$D relaunch -DictusDebugSeedDictationStats YES
$D tab Accueil
$D wait-id home.stats.card
.claude/skills/verify-dictus-ios/scripts/evidence.sh home-stats
$D tap-id home.stats.card
$D wait-id paywall.close
.claude/skills/verify-dictus-ios/scripts/evidence.sh stats-paywall
$D tap-id paywall.close
```

With Pro, the same card opens the detail sheet:

```bash
$D set-default dictus.debugProEntitlementForced -bool YES
$D relaunch -DictusDebugSeedDictationStats YES
$D tab Accueil
$D wait-id home.stats.card
$D tap-id home.stats.card
$D wait-id stats.screen
.claude/skills/verify-dictus-ios/scripts/evidence.sh stats-detail
$D tap-label Fermer
```

A Release build has no seed: write `dictus.dictationTally` before the first launch, as `proofs/1305` did (`docs/agents/evidence/1305/README.md`), or dictate.

## Gotchas

- Captures: the card on the App Store channel is `proofs/1305`, `docs/agents/evidence/1305/01-home-stats.png` (Release build, nine seeded days). `app.home`'s capture in `docs/agents/screens/` predates the card (no tally) and `app.stats` has none yet: re-take both with the recipe above.
- The shared image is the same in portrait, landscape, light and dark: 1080 × 1350, always dark. A Debug build also writes it to `dictation-stats-share.png` at the root of the App Group container when the button is drawn: read the tagline there, on an iPhone and on an iPad.
- The share sheet is the system's: the simulator shows it, but no messaging app receives the image.
- Shared voice notes are not counted (#726): their words were often someone else's.
- Time saved assumes 52 words per minute typed on an iPhone keyboard, minus the time spoken; it shows only once `DictationStats` has enough audio to compute it.
