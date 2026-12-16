# typing-session-report

Summarizes the keyboard's typing measurement for the Adaptive touch (#1014) and
"Fix the previous word" (#980) A/B/A protocol: two days with the switch on, two off,
two on.

## What the keyboard records

**Daily totals: the measurement.** At the end of each session the keyboard adds the
session's counts to a small App Group file, `TypingSession/typing-session-daily.json`. The
file holds one entry per day (Europe/Paris) and per switch state (adaptive on/off, retro
on/off). It sits outside the rotating log, keeps 14 days (older days are dropped at each
write), and starts over empty if it is ever unreadable. Réglages → « Exporter les logs »
appends it to `dictus-logs.txt`:

```
=== Typing session daily totals (Europe/Paris, 14 days kept) ===
typingSessionDaily day=2026-12-14 adaptive=on retro=off sessions=3 keys=120 backspaces=8 autocorrections=4 autocorrectionsUndone=1 suggestionsPicked=2 retroRevisions=1 retroUndone=0 originAutocorrectionsUndone=1 originRetroUndone=0
```

The undo chip outlives its session: a correction made on Monday with the switch on can be
undone on Tuesday with it off. `autocorrectionsUndone` and `retroUndone` count the undos
made in the row's sessions; `originAutocorrectionsUndone` and `originRetroUndone` count the
undos of the row's own corrections, wherever they happened. The report's daily tables use
the `origin…` fields, so each undo rate divides a state's undone corrections by that
state's corrections.

**Session lines: the detail.** The log also gets one line per session, but the log holds
only about 1 MB, which a heavy day can fill in hours:

```
[2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=42 backspaces=3 autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=1 retroRevisions=1 retroUndone=0 adaptive=on retro=off
```

A session that counted nothing writes neither. What each field counts is documented on
`TypingSessionCounters` (`DictusCore/Sources/DictusCore/TypingSessionCounters.swift`).

**Export once, at the end of the six days.** The daily totals cover them all.

## Run

Python 3.9 or newer, standard library only:

```sh
python3 tools/typing-session-report/typing_session_report.py dictus-logs.txt
python3 tools/typing-session-report/typing_session_report.py typing-session-daily.json
python3 tools/typing-session-report/typing_session_report.py --tz UTC dictus-logs.txt
```

- Inputs can be exports, the JSON file, or both. The script detects which.
- It prints "Daily totals" tables when it finds the totals, and "Session lines" tables when
  it finds session lines. Each comes as one table per day and switch state, then totals per
  Adaptive touch state and per "Fix the previous word" state. The columns are backspaces
  per 100 keys, the share of autocorrections undone, and the share of retro revisions
  undone.
- Daily totals are Europe/Paris days, as the keyboard counts them. Session lines are counted
  in Europe/Paris by default; `--tz UTC` (or any IANA zone) changes that.
- Daily totals are cumulative and only grow. When a day and state appear in several inputs,
  each count's largest value (the latest) is kept: an undo on Tuesday raises Monday's
  `origin…` count without adding a Monday session.
- A session line found in more than one export counts once per occurrence in the export
  that holds it most often: two sessions that wrote the same line stay two, and giving the
  same export twice does not double them. A collapsed `... repeated=N` line counts N
  sessions; a line whose N is not a positive number is skipped, and the report goes on.
- Session lines count undos in the session that made them, not by the correction's day and
  state: for undo rates, read the daily totals.

## Tests

```sh
python3 tools/typing-session-report/test_typing_session_report.py
```

They run the report on `fixtures/`: made-up exports that hold both states, an end-of-protocol
export with daily totals, a JSON file, an export with invalid repeats and one with two
identical session lines.
