# Proofs for #1250: the `typingSession` log line

Debug build of `2ade4dfa` on a simulator named « Dictus typing-log » (iPhone 17, iOS 26.5, slimmed,
Xcode 27.2), 2026-12-14. Typed on the Dictus keys with AXe 2.2.0 (Developer ID Cameron Cooke,
BR6WD3M6ZD, signature checked) in a Reminders title.

- **Session 1** (Adaptive touch on, retro on): `une machine a laver ` → `à laver` (retro revision),
  then the undo chip (retro undone), then `bonjoru ` → `bonjour` (autocorrection), 2 backspaces,
  `mais je `, and a tap on « suis » in the bar (suggestion picked). Line:
  `keys=36 backspaces=2 autocorrections=1 autocorrectionsUndone=0 suggestionsPicked=1 retroRevisions=1 retroUndone=1 adaptive=on retro=on`.
  Screenshot: `session1-adaptive-on.png`.
- **Session 2** (Adaptive touch off via `dictus.keyboard.adaptiveTouch = NO`): `tres ` glued to
  « suis » and corrected to « sisters » (autocorrection), then the undo chip, then
  `on va au cinema ce soir ` (`cinéma`, autocorrection), 3 backspaces. Line:
  `keys=29 backspaces=3 autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=0 retroRevisions=0 retroUndone=0 adaptive=off retro=on`.
  Screenshot: `session2-adaptive-off.png`.
- **Session 3**: the keyboard appeared and went away with no keystroke, and wrote no line.

Files:

- `typing-session-excerpt.log`: the keyboard's configuration, appearance and session lines.
- `simulator-export.log`: the whole App Group log of the run (`dictus_debug.log`). A grep for every
  word typed finds none.
- `report-output.txt`: `python3 tools/typing-session-report/typing_session_report.py simulator-export.log`.

Not for merge.
