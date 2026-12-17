# Proof for PR 1281 (refs #1278)

Commit 7290dd32e. iPhone 17 simulator, iOS 26.5, Debug build. The texts are test data. Before launch,
the App Group was seeded with the issue's state: the voice note is in History **and** still
`transcribing` in `queue.json`. A queue that cannot be written is the `VoiceNotes` folder made
read-only. A journal that cannot be cleared is `polish_events.jsonl` made immutable.

| Capture | What it shows |
| --- | --- |
| ![](01-history-before.png) | 1. The voice note and a dictation in History |
| ![](02-delete-failed-alert.png) | 2. Delete while the queue cannot be written: the alert |
| ![](03-row-still-there.png) | 3. After OK, the row is still there |
| ![](04-deleted.png) | 4. Folder writable again, same delete: the row goes, `queue.json` is `[]` |
| ![](05-after-relaunch.png) | 5. App terminated and relaunched: the note stays gone |
| ![](06-settings-failed-alert.png) | 6. Settings, « Effacer l'historique », queue not writable: the alert |
| ![](07-settings-rows-kept.png) | 7. After OK, the 2 records are kept |
| ![](08-settings-journal-left-alert.png) | 8. Only the polish journal cannot be cleared: the alert says what is left |
| ![](09-settings-journal-row-kept.png) | 9. After OK, History is `[]` and the row stays enabled, without a count, for a retry |
| ![](10-settings-cleared.png) | 10. Journal writable again, same tap: the journal is empty and the row is disabled |

- `app-log.txt`: the three refused deletions in the app's log.
- `tests-with-fix.txt`: the tests with the fix.
- `tests-checks-off.txt`: from the first version of this PR (bc66b8984), the tests with the queue removal, the membership check and the id check switched off.

## Tests that fail without the fixes

On unfixed `develop` (7364c3b1):

- `testAppendingAnIdAlreadyInHistoryKeepsTheRecordThatIsThere`

On the first version of this PR, before the review fixes:

- `testATranscriptHistoryCouldNotWriteStaysInTheQueue`
- `testANoteNeitherStoreCouldWriteIsTranscribedAgain`
- `testASidecarThatCannotBeCheckedKeepsTheRecord`
- `testADeleteKeepsTheRecordWhenTheKeyboardStillHasTheNote`
- `testAClearKeepsTheRecordsWhenTheKeyboardStillHasANote`

With the journal's result ignored again (`clear(at:)` always true):

- `testAJournalThatCannotBeClearedIsReportedAndCanBeRetried`
