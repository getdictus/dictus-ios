# Evidence for #1229 (#448)

Debug build of `feature/448-review-request` at a3739461, `verify-dictus-ios` simulator (iPhone 17, iOS 26.5, French UI), onboarding skipped by the skill, no model, 2026-12-11. The tally is the simulator's real one (empty); captures 03 and 05 use the Debug-only `-DictusDebugReviewPromptUsage YES`, which reads the usage as at the thresholds without writing to the tally.

1. `01-home-real-tally-no-prompt.png`: plain launch, real tally empty. Home, no sheet, no `reviewPromptRequested` line.
2. `02-trial-announcement-no-prompt.png`: relaunch with the Debug argument. The Pro trial announcement (#593) is over Home, so Home is not alone on screen: no request while it is up.
3. `03-rating-sheet.png`: relaunch with the Debug argument, Home alone: Apple's « Vous aimez Dictus ? » sheet, 2 s after `appDidBecomeActive`.
4. `04-opened-by-link-no-prompt.png`: version key cleared, usage override set, app launched by `dictus://open?intent=transcription` (an « other link »): Home, no sheet, no request line in the following 27 s.
5. `05-reopened-from-background-sheet.png`: same process sent home (`appDidEnterBackground`), reopened without a URL: the reason is back to a voluntary visit, and the sheet comes 2 s later.

Log lines (App Group `dictus_debug.log`):

```text
[2026-12-11T21:32:49Z] INFO    [lifecycle] <APP> appLaunched version=2.1.1 protectedData=true activePrewarm=false appGroup=healthy
[2026-12-11T21:32:49Z] DEBUG   [lifecycle] <APP> appDidBecomeActive
[2026-12-11T21:32:51Z] INFO    [lifecycle] <APP> reviewPromptRequested version=2.1.1          <- capture 03
[2026-12-11T21:34:32Z] INFO    [lifecycle] <APP> appLaunched version=2.1.1 protectedData=true activePrewarm=false appGroup=healthy
[2026-12-11T21:34:32Z] DEBUG   [keyboard] <APP> diagnosticProbe component=sourceApp instanceID=0 action=urlComponents details=host=open query=intent=transcription
[2026-12-11T21:34:32Z] DEBUG   [lifecycle] <APP> appDidBecomeActive                           <- capture 04, no request
[2026-12-11T21:35:47Z] DEBUG   [lifecycle] <APP> appDidEnterBackground
[2026-12-11T21:35:48Z] DEBUG   [lifecycle] <APP> appDidBecomeActive
[2026-12-11T21:35:50Z] INFO    [lifecycle] <APP> reviewPromptRequested version=2.1.1          <- capture 05
```

Also seen, not captured:

- Between 03's first attempt and 03, a relaunch with the key still at `2.1.1` made no request: the once-per-version guard.
- A first request (21:31:40, 2 s after the trial announcement was closed) logged the line but no sheet appeared: the simulator was slimmed with simslim's `store` category off, which also removes Apple's review UI. Re-slimmed with `--except store`, the sheet appears (03, 05). A simulator meant to show this sheet needs `simslim on <udid> --except store`.

Not shown here: the keyboard dictation round trip (#23). Starting it records the Mac's microphone; it is covered by `ReviewPromptTests.testAnAppOpenedByAKeyboardDictationIsNotAsked` and by the same `.onOpenURL` path as capture 04, which sets the reason from `KeyboardDictationURL`.

## After CodeRabbit (f199a96f): Home's own sheets

Debug build of the CodeRabbit fix (working tree on a3739461 plus the change committed as f199a96f), new `verify-dictus-ios` simulator, slimmed with `--except store`. Trial announcement closed in a launch without the argument first, then a relaunch with `-DictusDebugReviewPromptUsage YES` and history swiped open within the first second.

6. `06-history-open-no-prompt.png`: history open (a sheet Home presents), 8 s later: no `reviewPromptRequested` line.
7. `07-history-closed-sheet.png`: history closed with its chevron at 22:12:31 UTC; the request follows a fresh 2 s delay:

```text
[2026-12-11T22:12:34Z] INFO    [lifecycle] <APP> reviewPromptRequested version=2.1.1
```

## After CodeRabbit's follow-up (b8a88acf): a sheet opened and closed inside the delay

Same setup, build of the working tree that became b8a88acf. History swiped open about 1 s after activation and closed with its chevron 0.8 s later, both inside the first 2 s:

8. `08-history-opened-closed-in-delay-sheet.png`: the sheet, after a fresh 2 s counted from the close.

```text
[2026-12-11T22:15:45Z] DEBUG   [lifecycle] <APP> appDidBecomeActive
history opened 22:15:46.9 UTC, closed 22:15:47.8 UTC (driver timestamps)
[2026-12-11T22:15:50Z] INFO    [lifecycle] <APP> reviewPromptRequested version=2.1.1
```

Before b8a88acf the request would have gone out about 2 s after activation, at 22:15:47, right as history was closing.

## After CodeRabbit's second follow-up (e7f47eb3): the delay runs from the first clear check

Same setup and scenario, build of the working tree that became e7f47eb3. The delay is now measured on a `ContinuousClock` from the first check that finds nothing presented, so the 500 ms before that check is no longer credited.

9. `09-delay-from-first-clear-check-sheet.png`: the sheet.

```text
[2026-12-11T22:21:47Z] DEBUG   [lifecycle] <APP> appDidBecomeActive
history opened 22:21:48.0 UTC, close tapped 22:21:48.9 UTC (driver timestamps)
[2026-12-11T22:21:51Z] INFO    [lifecycle] <APP> reviewPromptRequested version=2.1.1
```

The log has one-second resolution: the request came in the second starting 2.1 s after the close tap, consistent with 2 s counted from the first clear check (at most 0.5 s after the sheet is gone).
