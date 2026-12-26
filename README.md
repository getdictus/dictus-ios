# Raw readings for #1425

8-core M1, 26 December 2026, simulator iPhone 17, iOS 26.5. before = develop `0a78d5501`.

## Keyboard bench

Before:

| Pass | Start | Load average (1, 5, 15 min) | Free memory | Exit code | Duration (s) | Note |
|---|---|---|---|---|---|---|
| before1 | 18:44:18 | 310.23 190.19 114.39 | 36% | 0 | 665.78 |  |
| before2 | 18:55:25 | 33.76 46.96 70.40 | 34% | 0 | 717.39 |  |
| before3 | 19:30:09 | 56.73 39.45 38.98 | 38% | 0 | 677.32 |  |
| before-flags | 19:41:27 | 25.71 24.79 29.59 | 35% | 0 | 11.27 |  |
| before-pair | 19:41:39 | 22.24 24.07 29.24 | 35% | 0 | 56.25 |  |

`before-flags` and `before-pair` reuse the binary of before3 (`--no-build`): their durations do not compare with the ones below.

The "after" and "kept" passes that followed at 19:42 on `090d1086d` all failed (exit code 1, empty DictusCore library). Two passes on `040b0f762` (249.54 and 171.50 s) gave the right results but were not kept, and a third was stopped. None of them is counted.

After, on `ce2fe940f`:

| Pass | Start | Load average (1, 5, 15 min) | Free memory | Exit code | Duration (s) | Note |
|---|---|---|---|---|---|---|
| after1 | 20:48:44 | 80.89 76.82 65.38 | 35% | 0 | 147.27 | replay develop, replayed now |
| after2 | 20:51:12 | 28.27 58.88 60.09 | 35% | 0 | 144.07 | replay develop, replayed now |
| after3 | 20:53:37 | 18.93 44.59 54.18 | 35% | 0 | 157.53 | replay develop, replayed now |
| kept1 | 20:56:16 | 20.83 35.32 48.73 | 34% | 0 | 4.71 | kept develop, kept result 9c6f3fd808f2 of 2026-12-26 20:51, times not kept |
| kept2 | 20:56:21 | 20.76 35.06 48.56 | 38% | 0 | 12.69 | kept develop, kept result 9c6f3fd808f2 of 2026-12-26 20:53, times not kept |
| kept3 | 20:56:35 | 19.55 34.09 47.98 | 38% | 0 | 4.07 | kept develop, kept result 9c6f3fd808f2 of 2026-12-26 20:56, times not kept |
| after-flags | 20:57:42 | 62.65 43.04 50.25 | 35% | 0 | 204.41 | replay develop, replayed now |
| kept-flags | 21:01:07 | 60.25 51.04 52.00 | 35% | 0 | 3.08 | kept develop, kept result 25d041231441 of 2026-12-26 21:01, times not kept |
| after-pair | 21:01:11 | 57.18 50.56 51.82 | 35% | 0 | 187.08 | replay develop, replayed now |
| kept-pair | 21:04:19 | 19.71 37.04 46.01 | 35% | 0 | 292.52 | replay develop, replayed now |
| candidate1 | 21:09:12 | 18.15 28.70 39.81 | 37% | 0 | 148.72 | off not a develop commit |
| candidate2 | 21:11:41 | 14.83 24.14 36.21 | 39% | 0 | 126.01 | off not a develop commit |
| candidate3 | 21:13:49 | 12.11 20.55 33.16 | 40% | 0 | 164.26 | off not a develop commit |

`kept-pair` was replayed: that is the defect the last commit fixes.

Final commit `928263321`:

| Pass | Start | Load average (1, 5, 15 min) | Free memory | Exit code | Duration (s) | Note |
|---|---|---|---|---|---|---|
| final-after | 21:31:04 | 63.00 30.65 28.11 | 36% | 0 | 178.07 | replay develop, replayed now |
| final-kept | 21:34:05 | 23.27 32.15 29.74 | 38% | 0 | 3.72 | kept develop, kept result 1a528b66f9bb of 2026-12-26 21:33, times not kept |
| final-after-pair | 21:34:09 | 22.37 31.81 29.64 | 36% | 0 | 176.03 | replay develop, replayed now |
| final-kept-pair | 21:37:06 | 16.28 24.61 27.00 | 36% | 0 | 3.44 | kept develop, kept result cfabfab7ffb9 of 2026-12-26 21:37, times not kept |
| final-after-flags | 21:37:10 | 15.38 24.28 26.87 | 34% | 0 | 134.04 | replay develop, replayed now |
| final-kept-flags | 21:39:25 | 14.72 21.17 25.25 | 41% | 0 | 20.11 | kept develop, kept result b72e898c6a77 of 2026-12-26 21:39, times not kept |

## The key, asked with the real tools

`kept`: the kept result is served. `replay` or `off`: develop is replayed.

- nothing changed: kept develop, kept result 9c6f3fd808f2 of 2026-12-26 20:51, times not kept
- same corpus and runs elsewhere: kept develop, kept result 9c6f3fd808f2 of 2026-12-26 20:51, times not kept
- corpus content: replay develop, replayed now
- runs content: replay develop, replayed now
- option --spatial: replay develop, replayed now
- option --width 440: replay develop, replayed now
- option --fresh: replay develop, replayed now
- option --no-build: off --no-build is always replayed
- unknown option: off --later is always replayed
- KB_ variable: off KB_TRACE is set
- toolchain variable: replay develop, replayed now
- a branch: off not a develop commit
- keyboard setting: replay develop, replayed now
- setting back: kept develop, kept result 9c6f3fd808f2 of 2026-12-26 20:51, times not kept
- bench file changed: off the checkout has changes
- next develop commit: replay develop, replayed now

## DictusCore alone

| Pass | Start | Load average (1, 5, 15 min) | Free memory | Exit code | Duration (s) | Note |
|---|---|---|---|---|---|---|
| j8-1 | 20:17:16 | 23.91 41.27 54.56 | 38% | 0 | 227.40 | size=19516080 symbols=46822 same_as_develop=yes |
| two-1 | 20:21:04 | 29.22 33.68 47.92 | 41% | 0 | 102.42 | size=19514992 symbols=46822 same_as_develop=NO |
| batch-j8-1 | 20:22:47 | 20.93 29.80 44.84 | 39% | 0 | 86.94 | size=96 symbols=0 same_as_develop=NO |
| j8-2 | 20:24:14 | 13.95 25.32 41.61 | 40% | 0 | 239.73 | size=19516080 symbols=46822 same_as_develop=yes |
| two-2 | 20:28:15 | 34.92 40.22 44.84 | 39% | 0 | 131.98 | size=19514992 symbols=46822 same_as_develop=NO |
| j8-3 | 20:30:27 | 31.42 39.14 43.86 | 40% | 0 | 244.87 | size=19516080 symbols=46822 same_as_develop=yes |
| two-3 | 20:34:33 | 37.36 39.17 42.67 | 40% | 0 | 131.00 | size=19514992 symbols=46822 same_as_develop=NO |

`j8`: `-j 8` alone. `two`: batch mode, compile then archive, the way kept. `batch-j8`: batch mode in one command, an empty library. `same_as_develop=NO` on `two` is only the object names (`X.o` for `X-1.o`): without them the symbols are the same, and so is the machine code of the 474 files.

## Neighbour benches

| Pass | Start | Load average (1, 5, 15 min) | Free memory | Exit code | Duration (s) | Note |
|---|---|---|---|---|---|---|
| before-2-a-grave | 21:17:46 | 15.21 19.29 29.55 | 39% | 0 | 743.24 |  |
| after-2-a-grave | 21:39:53 | 18.59 21.51 25.23 | 40% | 0 | 106.84 |  |
| before-2-retroactive | 21:49:56 | 17.43 22.05 23.99 | 40% | 0 | 753.78 |  |
| after-2-retroactive | 21:48:04 | 23.08 23.94 24.81 | 40% | 0 | 108.78 |  |
| before-2-split-pass | 22:06:20 | 79.10 55.81 42.11 | 35% | 1 | 624.19 |  |
| after-2-split-pass | 22:03:22 | 61.04 46.28 36.64 | 37% | 1 | 118.63 |  |

`split-pass-bench` fails on develop too: its `run.sh` does not list the files `TextPredictionEngine.swift` needs.

## `swift test --parallel`, not part of the PR

Three passes on develop with the icon change (`c16b38f6b`): 525.41, 497.13 and 568.51 s, against 157.31 s without `--parallel` just before. 5494 tests each time, with 35, 34 and 39 failures. The same build passes with 0 failures without `--parallel`. The messages point to settings shared between the test processes; that cause was read, not proven.

Passes failed, out of 3, and test:

```
   3 LanguageSetupTests.testApplyForChineseAutoDetectsOnTheChosenKeyboard
   3 UserDictionaryLoggingTests.testEvictionReportsHowManyEntriesItRemovedAndNotWhich
   3 UserDictionaryLoggingTests.testMigrationReportsHowManyLegacyEntriesItStampedAndNotWhich
   3 UserDictionaryLoggingTests.testThePruneReportsHowManyDuplicatesItRemovedAndNotWhich
   3 UserDictionaryLoggingTests.testTheStaleDiscardReportsHowManyEntriesItDroppedAndNotWhich
   3 UserDictionaryLoggingTests.testWithTheDeveloperToggleOnTheEventsNameTheWords
   3 UserDictionaryTests.testAMigratedEntryOutranksAnEntryThatIsGenuinelyOld
   3 UserDictionaryTests.testEvictionBreaksATimestampTieByRemovingTheMostUsedEntry
   3 UserDictionaryTests.testEvictionKeepsTheLowestCountWordWhenItIsTheMostRecentlyUsed
   3 UserDictionaryTests.testEvictionRemovesTheOldestEntryEvenWhenItHasTheHighestCount
   3 UserDictionaryTests.testThePruneRemovesEntriesTheBaseDictionaryAlreadyKnows
   3 UserDictionaryTests.testThePruneWaitsForADictionaryThatIsReady
   2 DebugOnlySwitchesTests.testDebugFollowsTheStoredValue
   2 DebugOnlySwitchesTests.testDebugSwitchesWriteWhatTheKeyboardReads
   2 KeyboardLayoutPreferenceTests.testMigrationPreservesALayoutThatDivergesFromTheLanguageDefault
   2 NumberRowPreferenceTests.testChoosingALayoutLeavesTheFlagAlone
   2 ProGatingTests.testSeedingNeverRevivesADeliberatelyDisabledFeature
   2 SmartModeStoreTests.testArmingPersistsTheIdentifierAndResolvesBackToTheRecord
   2 UserDictionaryTests.testALegacyStoreSurvivesItsFirstLoad
   2 UserDictionaryTests.testLoadingDiscardsAnEntryUnusedForLongerThanTheStalePeriod
   2 WhatsNewTests.testAnInstallThatSawTheTwoPointZeroReplayIsNotShownItAgain
   1 AccentSettingsTests.testAStoredValueOfTheWrongTypeReadsAsBlue
   1 ActiveSpeechEngineTests.testAppleOnlyAndNothingAtAll
   1 ActiveSpeechEngineTests.testParakeetToAppleToParakeetEveryReaderFollows
   1 AppDistributionTests.testAMissingOrUnknownValueReadsAsTheAppStore
   1 AppDistributionTests.testSwipeTypingActsAsStoredOnEveryBuild
   1 AppScenePhaseProbeTests.testALaterRecordReplacesTheEarlierOne
   1 AppScenePhaseProbeTests.testRecordedPhaseIsReadBack
   1 DebugOnlySwitchesTests.testReleaseIsOnWithStoredTrue
   1 DebugOnlySwitchesTests.testReleaseIsOnWithTheKeyAbsentAndStoresNothing
   1 DebugOnlySwitchesTests.testTheGeneralSwitchOffTurnsEveryCorrectionOff
   1 DictationErrorChannelTests.testTheReasonLandsOnTheSharedKey
   1 KeyboardDefaults21Tests.testAStaleSpanishOrGermanPartnerReadsAsNoChoice
   1 KeyboardLayoutPreferenceTests.testMigrationIsIdempotentAndNeverOverwritesAChoice
   1 KeyboardLayoutPreferenceTests.testMigrationRunsBeforeALanguageSwitchCanMoveTheActiveLanguage
   1 KeyboardOnboardingGateTests.testCurrentPhaseReadsEveryRecordedMarker
   1 LanguageModelRerankTests.testAWaitingRequestIsReplacedByANewerOne
   1 LanguageSetupTests.testApplyWritesKeyboardLanguageModeAndSpokenLanguage
   1 NumberRowPreferenceTests.testTheFlagIsGlobalAndNotPerLanguage
   1 NumberRowPreferenceTests.testTheLayoutMigrationDoesNotTurnTheRowOn
   1 OnboardingConfirmDownloadTests.testMarkingTheHandoffLeavesAppleActive
   1 OnboardingStepTests.testAKillOnAFeatureSceneResumesThere
   1 OnboardingStepTests.testLegacyIndexIsMigratedOnceAndRemoved
   1 OnboardingStepTests.testTheOldMicrophoneStepResumesAtTheKeyboard
   1 OnboardingStepTests.testTheRemovedFullAccessExplainerStepResumesAtTheKeyboard
   1 OnboardingStepTests.testTheStopStepPersistsUnderItsOwnName
   1 ParakeetHandoffTests.testModelsShowsTheFullScreenOnceChosen
   1 ParakeetHandoffTests.testNonRecordsTheRefusalAndNoPromise
   1 PasteTranscriptionTests.testTheAppTimeoutMovesTheUnclaimedRawToThePill
   1 PasteTranscriptionTests.testTheSwitchPicksBetweenTheBannerAndThePill
   1 PolishedTextChannelTests.testARefusedTextIsReadBackAsRefusedAndNotAsNothing
   1 PremiumFlagsDebugOverrideTests.testRefreshingPublishesTheOverrideWithoutStoringIt
   1 PremiumFlagsDebugOverrideTests.testSettingTheStoredStatusDoesNotOverruleTheOverride
   1 ProGatingTests.testAppAndKeyboardAgreeOnUnToggledFeatures
   1 ProGatingTests.testFreeTierByDefault
   1 ProGatingTests.testInitSeedsFeatureTogglesIntoAppGroupStorage
   1 RecoveredTranscriptionChannelTests.testClearingThePolishedTextChannelKeepsThePendingText
   1 SmartModeHomePickerTests.testChoosingAModeArmsItInTheSharedStore
   1 SmartModePickTests.testTheCommittedPickIsWhatContinueWrote
   1 SmartModePickTests.testTheCommittedPickSurvivesAKillUntilTheOnboardingEnds
   1 SuggestionCapsulesSettingTests.testTheSwitchReadsBackWhatTheScreenWrote
   1 SupportedLanguageActivationTests.testActivateFrenchWritesAzerty
   1 SupportedLanguageActivationTests.testActivateWritesLanguage
   1 TranslationTargetStoreTests.testAChosenTargetIsAModeAfterTheBuiltInsThatPinsAndArms
   1 TranslationTargetStoreTests.testRemovingATargetUnpinsAndDisarmsItsMode
   1 UserDictionaryConcurrencyTests.testAPruneThatNeverSeesAStableStoreIsLeftForTheNextTrigger
   1 UserDictionaryConcurrencyTests.testARefusedPruneCommitLeavesTheRevisionWhereItWas
   1 UserDictionaryConcurrencyTests.testAWordPromotedDuringThePruneIsJudgedOnWhatTheStoreHoldsAtCommit
   1 UserDictionaryTests.testAPruneWithNothingToRemoveStillConsumesTheOneShot
   1 UserDictionaryTests.testForgettingAWordAlsoDropsItsTimestamp
   1 UserDictionaryTests.testLoadingALegacyStoreStampsEveryEntryAsOfTheUpdate
   1 UserDictionaryTests.testResettingTheDictionaryReArmsThePrune
   1 UserDictionaryTests.testTheFirstEvictionsAfterMigrationRemoveCommonWordsAndKeepPersonalOnes
   1 UserDictionaryTests.testThePruneAlsoClearsProbationEntriesTheDictionaryKnows
   1 UserDictionaryTests.testThePruneRunsOnlyOnce
```

## Review fixes, `ab6ec6e14`

Own new simulator (iPhone 17, iOS 26.5), scratch checkout whose origin/develop is this commit. The Mac was busy with other builds (load average above 200 at the start): these durations are not a measure, only the results are compared.

```
plain-1 exit 0 392 s | == baseline: replay develop, replayed now
plain-2 exit 0 7 s | == baseline: kept develop, kept result 8d53b515d309 of 2026-12-26 22:57, times not kept
model-1 exit 0 160 s | == baseline: replay develop, replayed now
model-2 exit 0 5 s | == baseline: kept develop, kept result da37ba3b6ca2 of 2026-12-26 23:13, times not kept
lm exit 0 321 s | == baseline: off --lm is always replayed
pair-1 exit 0 251 s | == baseline: replay develop, replayed now
pair-2 exit 0 4 s | == baseline: kept develop, kept result 4dc4d5123a7e of 2026-12-26 23:39, times not kept
bili-1 exit 0 163 s | == baseline: replay develop, replayed now
bili-2 exit 0 5 s | == baseline: kept develop, kept result af8beb2a8bb4 of 2026-12-26 23:48, times not kept
```

Replayed against kept, file by file:

```
plain-1 plain-2 same names True ['commits.tsv', 'register.tsv', 'taps.tsv', 'texts.tsv']
   commits.tsv rows 307 identical apart from times: True raw equal: True
   register.tsv rows 62 identical apart from times: True raw equal: True
   taps.tsv rows 1608 identical apart from times: True raw equal: False
   texts.tsv rows 41 identical apart from times: True raw equal: True
model-1 model-2 same names True ['commits.tsv', 'register.tsv', 'taps.tsv', 'texts.tsv']
   commits.tsv rows 307 identical apart from times: True raw equal: True
   register.tsv rows 62 identical apart from times: True raw equal: True
   taps.tsv rows 1608 identical apart from times: True raw equal: False
   texts.tsv rows 41 identical apart from times: True raw equal: True
pair-1 pair-2 same names True ['pair-cost.tsv', 'pair.tsv']
   pair-cost.tsv rows 18101 identical apart from times: True raw equal: False
   pair.tsv rows 3517 identical apart from times: True raw equal: True
bili-1 bili-2 same names True ['commits.tsv', 'register.tsv', 'taps.tsv', 'texts.tsv']
   commits.tsv rows 307 identical apart from times: True raw equal: True
   register.tsv rows 62 identical apart from times: True raw equal: True
   taps.tsv rows 1608 identical apart from times: True raw equal: False
   texts.tsv rows 41 identical apart from times: True raw equal: True
```

compare_hits.py on two kept results (plain-2, model-2):

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 669 | 13 | 6 | 8 | **1** | 9 (1.3%) | 1 of 152 | 1 of 152 |
| en | 629 | 20 | 11 | 9 | **0** | 9 (1.4%) | 8 of 157 | 7 of 157 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 821 | n/a | n/a | n/a | n/a | 0 | 565 | 3738 |
| en | 786 | n/a | n/a | n/a | n/a | 0 | 485 | 752 |

Broken taps (today right, model wrong):

- fr sentence 15 tap 32: `d` typed `s`


keyboard-lm/compare.py, model off from a kept result, on with Qwen2.5-0.5B at weight 0.01:

| run | replay | wrong words, final text | broken | miscorrected | fixed | missed | next word in top 3 | engine ms per space p50 / p95 | per letter p50 / p95 | model ms per space p50 / p95 (n) | per letter p50 / p95 (n) |
|---|---|---:|---:|---:|---:|---:|---:|---|---|---|---|
| fr | off | 1 / 152 | 0 | 0 | 30 | 1 | 17.4% | n/a / n/a | n/a / n/a | n/a / n/a (0) | n/a / n/a (0) |
| fr | on | 1 / 152 | 0 | 0 | 30 | 1 | 35.6% | 0.33 / 2.93 | 0.58 / 179.45 | 61.90 / 319.54 (142) | 76.01 / 345.45 (187) |
| en | off | 8 / 157 | 0 | 1 | 12 | 3 | 20.1% | n/a / n/a | n/a / n/a | n/a / n/a (0) | n/a / n/a (0) |
| en | on | 8 / 157 | 0 | 1 | 12 | 3 | 45.5% | 0.19 / 2.43 | 3.43 / 111.87 | 63.71 / 223.20 (145) | 59.97 / 314.11 (110) |

Two replays at once, same --out, on `928263321` (test_run.py):

```
FAIL: test_two_replays_to_one_folder_never_keep_the_other_ones_files (test_run.RunTest.test_two_replays_to_one_folder_never_keep_the_other_ones_files) [()]
AssertionError: 'one' != 'two'
FAIL: test_two_replays_to_one_folder_never_keep_the_other_ones_files (test_run.RunTest.test_two_replays_to_one_folder_never_keep_the_other_ones_files) [('--bilingual',)]
AssertionError: 'one' != 'two'
FAIL: test_two_replays_to_one_folder_never_keep_the_other_ones_files (test_run.RunTest.test_two_replays_to_one_folder_never_keep_the_other_ones_files) [('--pair', 'fr,en')]
AssertionError: 'one' != 'two'
Ran 1 test in 121.941s
FAILED (failures=3)
```

On `ab6ec6e14`:

```
.
Ran 1 test in 127.367s
OK
```

The other new tests on `928263321`:

```
FAIL: test_compare_hits (test_kept_times.KeptTimesTest.test_compare_hits) [n/a | n/a | n/a | n/a]
AssertionError: 1 != 0 : Traceback (most recent call last):
ValueError: invalid literal for int() with base 10: ''
FAIL: test_compare_hits (test_kept_times.KeptTimesTest.test_compare_hits) [n/a | 4.0 | 4.0 | 4.0]
AssertionError: 1 != 0 : Traceback (most recent call last):
ValueError: invalid literal for int() with base 10: ''
FAIL: test_compare_hits (test_kept_times.KeptTimesTest.test_compare_hits) [4.0 | n/a | n/a | n/a]
AssertionError: 1 != 0 : Traceback (most recent call last):
ValueError: invalid literal for int() with base 10: ''
FAIL: test_compare_hits (test_kept_times.KeptTimesTest.test_compare_hits) [4.0 | 4.0 | 4.0 | 4.0]
AssertionError: 1 != 0 : Traceback (most recent call last):
ValueError: invalid literal for int() with base 10: ''
FAIL: test_the_language_model_comparison (test_kept_times.KeptTimesTest.test_the_language_model_comparison)
AssertionError: 1 != 0 : Traceback (most recent call last):
ValueError: invalid literal for int() with base 10: ''
Ran 2 tests in 1.943s
FAILED (failures=5)
ERROR: test_a_cleanup_that_fails_says_the_result_is_kept (test_baseline_cache.BaselineCacheTest.test_a_cleanup_that_fails_says_the_result_is_kept)
PermissionError: busy
ERROR: test_a_replay_that_cannot_reach_out_stops_instead_of_scoring_older_files (test_baseline_cache.BaselineCacheTest.test_a_replay_that_cannot_reach_out_stops_instead_of_scoring_older_files)
FAIL: test_a_chosen_folder_others_can_open_keeps_nothing_and_its_mode_stays (test_baseline_cache.BaselineCacheTest.test_a_chosen_folder_others_can_open_keeps_nothing_and_its_mode_stays)
AssertionError: NotKept not raised
FAIL: test_a_kept_file_is_private_from_its_first_byte (test_baseline_cache.BaselineCacheTest.test_a_kept_file_is_private_from_its_first_byte)
AssertionError: Tuples differ: ([], 438) != ([384], 384)
FAIL: test_a_result_over_the_limit_is_not_kept (test_baseline_cache.BaselineCacheTest.test_a_result_over_the_limit_is_not_kept)
AssertionError: NotKept not raised
FAIL: test_nothing_is_written_through_a_link_in_out (test_baseline_cache.BaselineCacheTest.test_nothing_is_written_through_a_link_in_out)
AssertionError: True is not false : texts.tsv
FAIL: test_the_default_folder_is_closed_if_it_is_ours (test_baseline_cache.BaselineCacheTest.test_the_default_folder_is_closed_if_it_is_ours)
AssertionError: NotKept not raised
Ran 7 tests in 2.813s
FAILED (failures=5, errors=2)
```

`test_a_replay_that_cannot_reach_out…` fails there only because the old code has no replay folder: it proves nothing about it.
