# typing-session-report

Summarizes the keyboard's `typingSession` log lines for the Adaptive touch (#1014) and
"Fix the previous word" (#980) A/B/A measurement: two days with the switch on, two off,
two on.

The keyboard writes one line per session, when it goes away (a session that counted
nothing writes none):

```
[2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=42 backspaces=3 autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=1 retroRevisions=1 retroUndone=0 adaptive=on retro=off
```

What each field counts is documented on `TypingSessionCounters`
(`DictusCore/Sources/DictusCore/TypingSessionCounters.swift`).

## Run

Python 3.9 or newer, standard library only:

```sh
python3 tools/typing-session-report/typing_session_report.py export-day2.txt export-day4.txt export-day6.txt
python3 tools/typing-session-report/typing_session_report.py --tz UTC export.txt
```

- Days are counted in **Europe/Paris** by default; `--tz UTC` (or any IANA zone) changes it.
- Several exports can be given at once. A line found in more than one is counted once, so
  overlapping exports are safe.
- A line the log collapsed (`... repeated=N`) counts N sessions.

Export the log at least at each switch change (every two days): the log keeps 7 days and
about 1 MB, and a heavy dictation day can push older lines out.

Output: one table per day and switch state, then totals per Adaptive touch state and per
"Fix the previous word" state, with backspaces per 100 keys, the share of autocorrections
undone, and the share of retro revisions undone.

## Tests

```sh
python3 tools/typing-session-report/test_typing_session_report.py
```

They run the report on `fixtures/`, a made-up pair of exports holding both states.
