# History of transcriptions

- **ID:** `history`
- **Tier:** Pro
- **Targets:** DictusApp + DictusCore
- **Screens:** `app.history`, `app.pro.history`, `app.history.detail` (not captured), `app.history.ipad-column` (not captured), `app.history.ipad-column.empty` (not captured) — see [screens.md](screens.md)

## Sub-features

- `history.list`: The last 200 dictations, kept on the phone only.
- `history.search` — « Rechercher dans les transcriptions ». On iPad with available records, ⌘F opens History and focuses search. Repeat after dismissing search to check focus returns.
- `history.drag-text` (#1245) — Drag an unlocked iPad card to Notes. Compare the full text including accents and line breaks. The timestamp, badges, audio and voice note summary must stay in Dictus.
- `history.delete`: Delete one entry (swipe or context menu, at once; the wide iPad's toolbar asks first, see `history.ipad-detail`).
- `history.detail`: An entry's detail: copy, share, add a word to the vocabulary.
- `history.ipad-detail` (#1347): the wide iPad tab only. The list has a heading per day (« Aujourd’hui », « Hier », then the date), and its cards give the time. The detail shows the text at title size (`.title3`), selectable, 672 pt wide at most, under chips for the date, the language and the length. Copy, share and delete are in its toolbar, at the top right. Delete asks « Supprimer cette dictée ? » (« Supprimer » / « Annuler »), which the list's swipe and context menu do not; then the newest record takes its place. The question closes by itself when another record is shown or the window becomes narrow. A voice note with a Smart Mode result has two texts, so Copy and Share open a menu naming each. No Smart Mode action: that is #454. On an iPhone and in a compact window, nothing of this: no heading, the buttons under the text.
- `history.clear`: « Effacer l'historique » in Réglages → Transcription. Since #906 it empties the history, the keyboard's texts that were not typed (`ClearHistory.deleteUntypedText`; one the keyboard may still be typing is left to it, and never offered afterwards), the recordings of failed dictations and the texts recovered from them (#933, `dictation.retry-failed`, `dictation.recovered-text`; one alone is enough to show the row) **and** the polish journal (`polish_events.jsonl` in the App Group, every dictation of the last 7 days, Pro or not). The row shows for a subscriber, and for anyone with saved transcriptions or a non-empty journal, so a free user who dictated this week sees it; it is enabled while either store holds something, and the count is drawn only when the history is not empty.
- `history.toggle`: « Historique » on/off switch.
- `history.home-entry`: « Historique » button on Home (swipe up).
- `history.ipad-column` (#1179, #1233, #1346): on an iPad in a regular-width window History is a tab of the root (sidebar row in landscape, tab at the top in portrait), under Accueil, instead of a sheet: the list in a column, the chosen record beside it (`TranscriptionDetailView`, or `VoiceNoteResultView` for a shared voice note), the newest one by default, the shown row outlined in the accent colour. A deleted choice falls back to the newest; empty or locked History shows nothing beside the list (`HistoryColumnSelection`, DictusCore). Home's hint and swipe and ⌘F from any tab open it; the tab is gone while History is switched off in the Pro hub. A window that narrows while History is shown (Split View, Stage Manager) lands on Accueil, where History is today's sheet again, and one that widens over that sheet closes it and selects the tab, even when the narrowing happens behind the preparation screen or the cold-start overlay. Everywhere else (every iPhone, the iPad compatibility window, a compact window) it is today's sheet.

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

### A row opens from its blank part (#1331)

Tap to the right of the text, never on it: the text answered even while the rest of the row did not. Run it on an iPhone and on an iPad. No recording needed: seed two records while the app is stopped. In a regular-width iPad window the newest record is open beside the list before any tap, so tap the other one and check that the detail changes to it.

```bash
# iPad: DICTUS_VERIFY_DEVICE_TYPE=com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB before launch.sh
D=.claude/skills/verify-dictus-ios/scripts/drive.sh
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding   # then export DICTUS_VERIFY_RUN from its READY line
source <(grep -E '^(UDID|GROUP_DIR)=' "$DICTUS_VERIFY_RUN/run.env")
xcrun simctl terminate "$UDID" com.pivi.dictus
cat > "$GROUP_DIR/transcription_history.json" <<'JSON'
[{"id":"6F1B2C3D-0000-4000-8000-000000001332","text":"Rappeler le garage demain matin.","language":"fr","durationSeconds":4,"createdAt":"2026-12-21T09:20:00Z","sttProvider":"PK"},
 {"id":"6F1B2C3D-0000-4000-8000-000000001331","text":"Acheter du pain.","language":"fr","durationSeconds":4,"createdAt":"2026-12-21T09:10:00Z","sttProvider":"PK"}]
JSON
$D set-default dictus.debugProEntitlementForced -bool YES              # relaunches the app
$D wait-label Accueil 60
$D tap-label "Commencer mon essai gratuit"                             # only if the trial announcement is up

# iPhone 17: the sheet, first row
$D tap-label Historique
$D wait-label "Acheter du pain."                                       # the sheet is up
axe tap -x 330 -y 185 --udid "$UDID"
$D wait-label Copier                                                   # the detail is open

# iPad Pro 13-inch, portrait: the History tab, second row (the first is already shown)
shown() { axe describe-ui --udid "$UDID" | grep -c '"AXLabel" *: *"Acheter du pain\."'; }
$D tab Historique
$D wait-label Copier                                                   # the newest record's detail
shown                                                                  # 1: in the list only
axe tap -x 300 -y 395 --udid "$UDID"
sleep 1
shown                                                                  # 2: in the list and in the detail
```

The points are for these two layouts. Elsewhere, read the row's frame with `axe describe-ui`. Swiping left from the same point must still show « Supprimer », and a long press there « Copier » / « Supprimer ». Before and after captures: [`proofs/1331`](https://github.com/getdictus/dictus-ios/tree/proofs/1331/proofs/1331).

### Days and toolbar on a wide iPad (#1347)

Sample records only. Continue from the seeded run above, on the iPad: the seed below spreads five records over four days, with a long text and a voice note that already has its result, so no model runs. `axe` finds the toolbar's buttons by label.

```bash
xcrun simctl terminate "$UDID" com.pivi.dictus
python3 - "$GROUP_DIR/transcription_history.json" <<'PY'
import datetime, json, sys
now = datetime.datetime.now().astimezone()
def record(n, days, hour, text, **more):
    at = (now - datetime.timedelta(days=days)).replace(hour=hour, minute=5, second=0, microsecond=0)
    return dict(id=f"6F1B2C3D-0000-4000-8000-0000000013{n}", text=text, language="fr", durationSeconds=8,
                createdAt=at.astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), sttProvider="PK", **more)
long = "Compte rendu de la réunion : le client valide la maquette et attend les textes avant vendredi. " * 25
json.dump([
    record(70, 0, 0, "Rappeler le garage demain matin."),
    record(71, 1, 18, "Bonjour, je serai en retard ce soir, ne m’attendez pas pour dîner.", source="sharedFile",
           summary="Sera en retard ce soir.", summaryModeIdentifier="summary", openedAt="2026-12-01T09:00:00Z"),
    record(72, 1, 9, "Acheter du pain."),
    record(73, 9, 11, long.strip()),
    record(74, 400, 11, "Liste de courses : œufs, lait, tomates."),
], open(sys.argv[1], "w"), ensure_ascii=False)
PY
xcrun simctl launch "$UDID" com.pivi.dictus
$D tab Historique
$D wait-label "Aujourd’hui"                                            # then Hier, a date, a date with its year
$D tap-label "Rappeler le garage demain matin."
$D tap-label Copier                                                    # the icon turns to a check for 1.5 s
xcrun simctl pbpaste "$UDID"                                           # the record's text
$D tap-label Supprimer                                                 # the trash: « Supprimer cette dictée ? »
$D tap-label Annuler                                                   # nothing changes; the trash again, then « Supprimer » in the dialog: gone, the next newest is shown
```

Then check by eye: the long text scrolls and stays 672 pt wide at most; a word of it selects, with « Ajouter au vocabulaire » in the menu; the voice note's Copy and Share each open a menu with « Résumé » and « Transcription »; at the largest accessibility text size the chips stack and the toolbar stays reachable. With `[]` in the file, the list says « Aucune transcription pour l’instant » and the detail is blank, without a toolbar.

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

On the iPad simulator, use the default tabs and seed three records as above, exactly one containing “Lyon”. In a regular-width window History is a tab, not a sheet: open it (`$D tab Historique`) and tap a record without “Lyon” that is not the one shown. In a compact window, open such a record from the History sheet. Leave Dictus in front. The standalone XCUITest sends ⌘F and types “Lyon” without a tap or delay. It checks the search value, result count and matching text. Run from the repository root with the simulator UDID in `UDID`.

```bash
run=$(mktemp -d)
cp -R .claude/skills/verify-dictus-ios/scripts/ipad-input/. "$run/"
(cd "$run" && xcodegen generate && xcodebuild test -scheme InputChecks \
  -derivedDataPath "$run/DerivedData" -parallel-testing-enabled NO \
  -destination "platform=iOS Simulator,id=$UDID")
```

With empty History already open (the tab, or the sheet in a compact window), press ⌘F, then leave the tab or dismiss the sheet. Save a dictation and reopen History manually. Search should stay inactive.

## Gotchas

- See [iPad input checks](screens.md#ipad-input-1245) for both presentations. Use the seed below to exercise search and drag. Static captures cannot establish pointer feedback or what another app accepts. With History disabled or locked, verify that ⌘F and drag never expose records.

- **`history.ipad-column` requires a regular-width iPad window.** Run the universal build on an iPad simulator; no switch is needed since #1346. A non-empty list needs records: write a JSON array of `TranscriptionRecord` to `transcription_history.json` in the App Group while the app is stopped, then relaunch and check the list, search, delete and detail. Not captured in `docs/agents/screens/`, whose captures are iPhone 17; the iPad captures (portrait, landscape, a compact and a regular window, the switch off, deep links, the narrowing behind the cold-start overlay) are on `proofs/1233`, its README describing the seed, `docs/agents/evidence/1233-ipad-history-column/` (taken before #1346, inside the former sidebar); the current root is on the `proofs/` branch named in the PR of #1346, `docs/agents/evidence/1346/`. A narrowing behind the preparation screen cannot be followed to its end on a simulator: no model downloads there, and the screen never closes.

- A synthetic record exercises the UI only. Use a real dictation on device to check that recording saves the expected text.
- `Historique` also labels the Pro hub row and the switch on its page: use the Home tab first so the right one is on top.
