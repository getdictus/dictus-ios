# #1448: "Clear history" deletes every voice note

Fix: `7aa93dc54`. Before: `6523bd84f` (tests `0eef3416f`). Simulator: iPhone 17, iOS 26.5.

## Tests

| File | What it shows |
|---|---|
| `red-core.txt` | Before the fix: `ClearHistoryVoiceNoteTests`, 30 tests, 24 red |
| `red-core-ingest.txt` | Before the inbox date fix: an old recording is deleted in the middle of its share |
| `red-app.txt` | Before the fix: the transcript is back in the journal after the clear |
| `green-core.txt` | The whole DictusCore suite: 5629 tests, 0 failures, 9 skipped. One "passed" line is left out, the A15 test of `CohereNanoTests`: GitHub push protection takes its name for a Cohere API key |
| `green-app.txt` | The four app classes touched: 59 tests, 0 failures |
| `mutation-core.txt`, `mutation-app.txt` | The tests written with the fix go red when the part they cover is taken out |

## Simulator

The notes `1321429E` (failed) and `8EA7CC8B` (waiting) were really shared from Files. Everything whose text starts with `INJECTEE`, and the notes in the inbox, were written on disk by a script. Pro was forced (Debug build).

| File | What it shows |
|---|---|
| `simulator-before-historyoff.txt`, `simulator-before-historyon.txt`, `before-settings.png` | Before the fix: files before the clear, after it, after a relaunch |
| `simulator-after-historyoff.txt`, `simulator-after-historyon.txt` | The same with the fix: only an empty `queue.json` (2 bytes) is left, also after a relaunch |
| `on-failed-and-waiting-only.png`, `on-after.png` | History on: the row is available with only a failed and a waiting note, greyed out after the clear |
| `simulator-after-locked-audio.txt`, `fail-*.png` | An audio locked with `chflags uchg`: the alert in French and English, the row that stays, and the second clear that finishes |
| `simulator-after-orphan-audio.txt` | An audio without its sidecar: the row becomes available about a minute later with Settings left open |
| `keyboard-1` to `keyboard-4` | The ☰ and its reader before the clear, then after it: no halo, no note |

## After the review of `7aa93dc54`

Fix: `e5db2d062`. The tests were written first, on the old behaviour (`685923cfb`).

| File | What it shows |
|---|---|
| `review-red-core.txt`, `review-red-app.txt` | Before: 61 tests in 3 DictusCore classes, 9 red; 61 tests in 4 app classes, 2 red |
| `review-green-core.txt`, `review-green-app.txt` | After: the whole DictusCore suite, 5640 tests, 0 failures, 9 skipped (same "passed" line left out as above); the same 4 app classes, 61 tests, 0 failures |
| `review-mutation-core.txt` | The mark of a half-cleared share deleted at once instead of kept: 2 tests go red, a second tap would say "all deleted" with the audio still there |
| `review-reader-before.png` / `.txt`, `review-reader-after.png` / `.txt` | iPad Air 11" (M4), iOS 26.5, the reader on screen. Left: open. Middle: after the clear. Right: a new note arrives. Before, the deleted text stays. After, the reader closes, then the halo comes back for the new note |

The clear of these iPad images was played from outside Dictus by a script (files removed, clear number moved, signal sent): touching Dictus beside another app takes the keyboard away from that app, which closes the reader. The notes are injected text.
