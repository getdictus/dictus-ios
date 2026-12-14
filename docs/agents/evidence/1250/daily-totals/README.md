# Proofs for #1250, review round: the daily totals

Debug build of `6177f0c6` (both bundles' `DictusBuildInfo.plist` say so), installed over the
first round's app on the same simulator, « Dictus typing-log » (iPhone 17, iOS 26.5, slimmed,
Xcode 27.2). 2026-12-14, 09:28–09:33 UTC. Typed on the Dictus keys with AXe 2.2.0 in a
Reminders title, one session per keyboard appearance, with retro on throughout:

| Session | Adaptive touch | Typed (after a space) | `typingSession` |
|---|---|---|---|
| 1 | on | `une machine a laver `, 1 backspace | keys=21 backspaces=1 autocorrections=1 retroRevisions=1 |
| 2 | on | `bonjoru tout le monde `, 2 backspaces | keys=23 backspaces=2 autocorrections=1 |
| 3 | off | `on se voit demain `, 2 backspaces | keys=19 backspaces=2 autocorrections=1 |
| 4 | off | `je pense que cest bien `, 2 backspaces | keys=24 backspaces=2 autocorrections=2 |

Between sessions 2 and 3, `dictus.keyboard.adaptiveTouch` was set to NO.

- `typing-session-daily.json`: the App Group file after session 4
  (`TypingSession/typing-session-daily.json`). One entry per switch state for the day:
  2 sessions / 44 keys on, 2 sessions / 43 keys off. These are the four lines' sums.
- `dictus-logs.txt`: the file Réglages → « Exporter les logs » wrote (`tmp/dictus-logs.txt` in
  the app container; `export-sheet.png` is its share sheet). It ends with the
  `=== Typing session daily totals ===` block. A grep for every word typed finds none.
- `report-export.txt`: `typing_session_report.py dictus-logs.txt`. Its "Daily totals" tables
  come from the export's block. Its "Session lines" tables also count the first round's two
  sessions (08:50 UTC, the earlier build, before the totals existed) that are still in the log.
- `report-json.txt`: the same script on the JSON file alone, giving the same daily tables.
- `session-lines-excerpt.log`: this round's configuration and session lines.

Not for merge.
