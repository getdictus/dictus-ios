# Voice notes transcription

- **ID:** `voice-notes`
- **Tier:** Pro
- **Targets:** DictusShare + DictusApp + DictusKeyboard + DictusWidgets
- **Screens:** `kbd.voice-note-reader`, `app.pro.voice-notes`, `app.onboarding.voice-notes-scene`, `app.voice-note.result` (not captured) — see [screens.md](screens.md)

## Sub-features

- `voice-notes.share-in`: Share a received audio message from a messaging app to Dictus.
- `voice-notes.transcribe`: The shared audio is transcribed into result cards.
- `voice-notes.after-mode`: « Après la transcription »: transcript only, or passed through a Smart Mode.
- `voice-notes.language`: Transcription language: « Détecter automatiquement » or fixed.
- `voice-notes.reader`: ☰ in the keyboard opens the latest voice note.
- `voice-notes.insert`: « Insérer » puts the transcript in the current field.
- `voice-notes.delete`: Delete a voice note from the reader.
- `voice-notes.toggle`: « Messages vocaux » on/off switch.
- `voice-notes.progress-activity`: A Live Activity follows a voice note being transcribed.
- `voice-notes.link` opens the voice note screen. A link received during model preparation opens when preparation ends (#1295). A link blocked by the cold-start swipe-back overlay opens on the next return to Dictus (#1298).
  - The Live Activity uses `dictus://voice-note` without an ID to open the unread stack.
  - The share extension and keyboard use `dictus://voice-note?id=…` to target a specific note, even one already read.

## How to get to it (user POV)

1. In a messaging app, long-press a received voice message → Partager → Dictus.
2. Dictus transcribes it; open the Dictus keyboard and tap ☰ to read or insert it.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh full-access && .claude/skills/verify-dictus-ios/scripts/drive.sh select-keyboard
.claude/skills/verify-dictus-ios/scripts/drive.sh kbd menu                                   # ☰ tap: the reader
.claude/skills/verify-dictus-ios/scripts/evidence.sh voice-note-reader   # « Aucune note vocale récente »
.claude/skills/verify-dictus-ios/scripts/drive.sh kbd menu                                   # ✕ closes it (same spot)
```

Settings page: Pro on, then Réglages → `Dictus Pro, Pro actif` → `Messages vocaux, Transcrivez les messages vocaux que vous recevez, Activé`.

The targeted link with an ID, on a seeded History (`app.voice-note.result`, no share needed): write one voice note record, already read, into `transcription_history.json` at the root of the App Group container (`"source":"sharedFile"`, an `"openedAt"` date, dates in ISO 8601), set `dictus.hasCompletedOnboarding` and `dictus.debugProEntitlementForced` to YES in the group's plist (as `launch.sh --skip-onboarding` does), then:

```bash
xcrun simctl openurl "$UDID" "dictus://voice-note?id=<the record's id>"   # iOS asks « Ouvrir dans « Dictus » ? »: tap-label Ouvrir
```

To test the cold-start overlay (#1298), quit Dictus and run `xcrun simctl openurl "$UDID" "dictus://dictate?source=keyboard"`. While the swipe-back overlay is visible, open the targeted link above. The card stays hidden. Open Settings to background Dictus, then run `xcrun simctl launch "$UDID" com.pivi.dictus` to bring the existing process back to the foreground. The card opens. Avoid `drive.sh relaunch` and `--terminate-running-process` because terminating Dictus discards the request held in memory. The log shows `action=linkHeld`, then `action=linkRestored` and the stack's `action=present details=source=link`.

## Gotchas

- **Not drivable in the simulator:** sharing from a messaging app (none is installed), so the share-in and the transcription that follows cannot be driven. The share extension itself is not the blocker: with `dictus.debugProEntitlementForced` set and `dictus.voiceNotesEnabled` on, it accepts the request even while `PremiumFlags.paywallVisible = false`. In a Release build, where the forced entitlement does not exist, it refuses with "…not available in this version of Dictus."
- The reader's identifiers (`voiceNoteReaderInsert`…) live inside the keyboard and do not appear in the host's tree.
- **The `kbd.voice-note-reader` capture is stale (#1442).** `docs/agents/screens/kbd.voice-note-reader.png` dates from 2026-10-20, before #1442 removed the glass shadow around the reader's buttons. The current look is on the right of [`reader-iphone-26.png`](https://github.com/getdictus/dictus-ios/blob/proofs/1442/reader-iphone-26.png), on #1442's proofs branch.
- `app.voice-note.result` has no capture in `docs/agents/screens/` yet: the link recipe above reaches it (seen on iOS 27.2, PR for #1298), but nobody has re-taken the map's captures at 09:41 since. On a fresh install, the Pro trial announcement comes up first: drag it down before sending the link.
- Every `simctl openurl` raises iOS's « Ouvrir dans « Dictus » ? » prompt. Answer each one before sending the next URL: two pending prompts are served out of order.
