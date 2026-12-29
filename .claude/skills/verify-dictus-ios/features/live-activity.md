# Live Activity and Dynamic Island

- **ID:** `live-activity`
- **Tier:** Gratuit (Free)
- **Targets:** DictusWidgets + DictusApp
- **Screens:** `widget.live-activity` (not captured) — see [screens.md](screens.md)

## Sub-features

- `live-activity.standby`: An « On » pill in the Dynamic Island while Dictus is ready.
- `live-activity.states`: Rec, Transcribing, Ready, Error during a dictation.
- `live-activity.not-inserted`: A keyboard dictation whose text the keyboard refused to type (keyboard dismissed or field left during the polish) ends on a grey « Non inséré » pill with a tray glyph for 4 s instead of the green 1 s « Prêt »; the update carries a Live Activity alert (default sound), so the island expands by itself on « Texte gardé dans Dictus, pas inséré » above the text, and a locked iPhone lights up on the same sentence. When the keyboard leaves for another field mid-polish (`polishDisplayConcluded`), the pill goes back to « Actif » at once and the ending waits for the generation: the notice if the text is refused, the ordinary 1 s « Prêt » with no alert if the field came back and the text was typed; the polished text reaches the card either way; while the pill waits, a voice note alert waits too. With « Délai d’inactivité » on « Immédiatement », the engine release keeps the notice up for its 4 s, then ends the activity. An inserted dictation is unchanged (#532).
- `live-activity.media-reset`: An iOS media services reset tears down audio immediately. The island stays until the current « Non inséré » notice or deferred voice note alert finishes, then closes. Plain standby closes immediately. To verify in Debug, run the three `testAMediaServicesReset…` cases in `HandoffIslandHoldLiveActivityTests` with simulator widgets enabled (#1292).
- `live-activity.stop-standby`: Stop Dictus between dictations from the island.
- `live-activity.controls`: Dictate and stop buttons in the expanded island.
- `live-activity.toggle`: « Live Activity » switch in Réglages → Clavier.
- `live-activity.inactivity-timeout`: « Délai d’inactivité » picker in Réglages → Clavier (Immédiatement / 1 min / 5 min / 10 min default / 30 min / 1 h / Illimité): how long the engine and the standby pill stay after a dictation (#380).

## How to get to it (user POV)

1. Open Dictus once: the orange « On » pill appears in the Dynamic Island.
2. Long-press the island to stop Dictus between dictations.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
axe button home --udid <udid>
.claude/skills/verify-dictus-ios/scripts/evidence.sh island
```

## Gotchas

- **Measured for #532 (2026-12-14, iPhone 17 Pro, iOS 27.2, slimmed with `--except widgets,store`):** the island does render on a simulator, compact and expanded, once Dictus is in the background (another app launched with `simctl launch`). `simctl io screenshot` never shows it; `simctl io recordVideo` does, so capture the island from a video. The states were driven from a temporary hosted test calling `LiveActivityManager` directly, not by a dictation. Evidence: `docs/agents/evidence/1260/` on the `proofs/1260` branch. The Lock Screen is reachable with `axe button lock --udid <udid>` (2026-12-16); on a fresh device the first alert there comes with iOS's « Autoriser les activités en direct de Dictus ? » prompt under the banner.
- Not reproduced in this skill's runs: with no model installed and the device slimmed, the Home screen showed no island after leaving Dictus. CLAUDE.md notes (unmeasured) that a Live Activity test needs `simslim on <udid> --except widgets`; `launch.sh` does not pass it.
- A dev install kills running Live Activities; Focus modes drop their alerts. Device only.
- **Pro accent (#1236):** with Pro active and a Pro colour chosen (on every build since the « Couleurs d’accent Pro » switch was retired, 2026-12-18), the island's mini logo centre bar, the processing sparkles, « Transcribing... » / « Processing... », the processing spinner (the transcribing one stays white) and the lock screen banner's mic button take the accent, and since #1248 the banner is the colour's very dark family instead of navy (lavender `#120C1C`, slate `#111214`); « Rec » and the error stay red, done stays green. The widget reads the colour at each render, so a running activity changes at its next update, not when the colour is picked. Without Pro or on Bleu: identical to before. This is `pro.accent-color` (see `pro.subscription.md`), a device check like the rest of this file.
