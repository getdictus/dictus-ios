# Proof for PR 1281 (refs #1278)

iPhone 17 simulator, iOS 26.5, Debug build. The texts are test data. Before launch, the App Group
was seeded with the issue's state: the voice note is in History **and** still `transcribing` in
`queue.json`. A failed write is the `VoiceNotes` folder made read-only.

| Capture | What it shows |
| --- | --- |
| ![](01-history-before.png) | 1. The voice note and a dictation in History |
| ![](02-delete-failed-alert.png) | 2. Delete while the queue cannot be written: the alert |
| ![](03-row-still-there.png) | 3. After OK, the row is still there |
| ![](04-deleted.png) | 4. Folder writable again, same delete: the row goes, `queue.json` is `[]`, the audio is gone |
| ![](05-after-relaunch.png) | 5. App terminated and relaunched: the note stays gone |
| ![](06-settings-failed-alert.png) | 6. Settings, « Effacer l'historique », queue not writable: the alert |
| ![](07-settings-rows-kept.png) | 7. After OK, the 2 records are kept |
| ![](08-settings-cleared.png) | 8. Writable again: everything cleared, History and `queue.json` are `[]` |

- `app-log.txt`: the two refused deletions in the app's log.
- `tests-checks-off.txt`: the tests with the queue removal, the membership check and the id check switched off.
- `tests-with-fix.txt`: the same tests with the fix.

On unfixed `develop` (7364c3b1), `testAppendingAnIdAlreadyInHistoryKeepsTheRecordThatIsThere` failed:

    XCTAssertEqual failed: ("["second", "premier"]") is not equal to ("["premier"]")
