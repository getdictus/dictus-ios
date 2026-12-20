# History of transcriptions

- **ID:** `history`
- **Tier:** Pro
- **Targets:** DictusApp + DictusCore
- **Screens:** `app.history`, `app.pro.history`, `app.history.detail` (not captured), `app.history.ipad-column` (not captured) — see [screens.md](screens.md)

## Sub-features

- `history.list`: The last 200 dictations, kept on the phone only.
- `history.search` — « Rechercher dans les transcriptions ». On iPad with available records, ⌘F opens History and focuses search. Repeat after dismissing search to check focus returns.
- `history.drag-text` (#1245) — Drag an unlocked iPad card to Notes. Compare the full text including accents and line breaks. The timestamp, badges, audio and voice note summary must stay in Dictus.
- `history.delete`: Delete one entry (swipe or context menu).
- `history.detail`: An entry's detail: copy, share, add a word to the vocabulary.
- `history.clear`: « Effacer l'historique » in Réglages → Transcription. Since #906 it empties the history **and** the polish journal (`polish_events.jsonl` in the App Group, every dictation of the last 7 days, Pro or not). The row shows for a subscriber, and for anyone with saved transcriptions or a non-empty journal, so a free user who dictated this week sees it; it is enabled while either store holds something, and the count is drawn only when the history is not empty.
- `history.toggle`: « Historique » on/off switch.
- `history.home-entry`: « Historique » button on Home (swipe up).
- `history.ipad-column` (#1179, #1233): on an iPad in a regular-width window with the Experiments switch « Disposition iPad » on, History is a column of the sidebar layout instead of a sheet: a « Historique » row under Accueil, the list in the middle column, the chosen record beside it (`TranscriptionDetailView`, or `VoiceNoteResultView` for a shared voice note), the newest one by default, the shown row outlined in the accent colour. A deleted choice falls back to the newest; empty or locked History shows nothing beside the list (`HistoryColumnSelection`, DictusCore). Home's hint and swipe open the column; the row is gone while History is switched off in the Pro hub. A window that narrows while History is shown (Split View, Stage Manager) lands on Accueil, where History is today's sheet again, even when the narrowing happens behind the preparation screen or the cold-start overlay. Everywhere else (every iPhone, the iPad compatibility window, a compact window, the switch off, the App Store build) it is today's sheet.

## How to get to it (user POV)

1. With Pro, open Dictus → Accueil.
2. Tap « Historique » (or swipe up) to see past dictations; tap one for details.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.debugProEntitlementForced -bool YES
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Accueil
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label Historique
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-label "Aucune transcription pour l’instant"
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label Fermer
```

### Clear history empties the polish journal (#906)

No recording needed: seed the two App Group files while the app is terminated, then clear from Réglages. A run of this recipe, before and after the fix, is in `docs/agents/evidence/906/`.

```bash
D=.claude/skills/verify-dictus-ios/scripts/drive.sh
source <(grep -E '^(UDID|GROUP_DIR)=' "$DICTUS_VERIFY_RUN/run.env")
# Free user: the launch starts the reverse trial; end it with Réglages → Developer → « End the trial now ».
# Pro user instead: $D set-default dictus.debugProEntitlementForced -bool YES
xcrun simctl terminate "$UDID" com.pivi.dictus
cp <seed>/polish_events.jsonl "$GROUP_DIR/"              # one PolishDebugEntry JSON per line
cp <seed>/transcription_history.json "$GROUP_DIR/"       # Pro case only: a JSON array of TranscriptionRecord
xcrun simctl launch "$UDID" com.pivi.dictus
$D tab Réglages
$D tap-label "Effacer l’historique"                      # Pro with one record: "Effacer l’historique, 1"
$D tap-label "Tout supprimer"
wc -c < "$GROUP_DIR/polish_events.jsonl"                 # 0
cat "$GROUP_DIR/transcription_history.json"              # []
```

Seed lines are easiest to produce with `PolishEventStore.encoder` and `TranscriptionHistoryStore.encoder` from a throwaway test in `DictusCore` (delete it afterwards). After the clear, a free user's row disappears (nothing left to delete); a Pro user's stays, disabled, with no count.

### Find from a record detail

On the iPad simulator, use the default tabs and seed three records as above, exactly one containing “Lyon”. Open a different record in the History sheet. Leave Dictus in front. The standalone XCUITest sends ⌘F and types “Lyon” without a tap or delay. It checks the search value, result count and matching text. Run from the repository root with the simulator UDID in `UDID`.

```bash
run=$(mktemp -d)
cp -R .claude/skills/verify-dictus-ios/scripts/ipad-input/. "$run/"
(cd "$run" && xcodegen generate && xcodebuild test -scheme InputChecks \
  -derivedDataPath "$run/DerivedData" -parallel-testing-enabled NO \
  -destination "platform=iOS Simulator,id=$UDID")
```

With empty History, press ⌘F while the sheet is already open and dismiss it. Save a dictation and reopen History manually. Search should stay inactive.

## Gotchas

- See [iPad input checks](screens.md#ipad-input-1245) for both presentations. Use the seed below to exercise search and drag. Static captures cannot establish pointer feedback or what another app accepts. With History disabled or locked, verify that ⌘F and drag never expose records.

- **`history.ipad-column` requires a regular-width iPad window.** Run the universal build on an iPad simulator with `dictus.experiments.iPadLayout` true in the App Group. A non-empty list needs records: write a JSON array of `TranscriptionRecord` to `transcription_history.json` in the App Group while the app is stopped, then relaunch and check the list, search, delete and detail. Not captured in `docs/agents/screens/`, whose captures are iPhone 17; the iPad captures (portrait, landscape, a compact and a regular window, the switch off, deep links, the narrowing behind the cold-start overlay) are on `proofs/1233`, its README describing the seed, `docs/agents/evidence/1233-ipad-history-column/`. A narrowing behind the preparation screen cannot be followed to its end on a simulator: no model downloads there, and the screen never closes.

- A synthetic record exercises the UI only. Use a real dictation on device to check that recording saves the expected text.
- `Historique` also labels the Pro hub row and the switch on its page: use the Home tab first so the right one is on top.
