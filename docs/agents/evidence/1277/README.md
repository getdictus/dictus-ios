# PR 1277, issue #1276: DecodeLoopGuard

Head `9dc4e332b3b1a6f22f153846419abdcc31727594`, 2026-12-16. Simulated decoder; no real Cohere decode.

## Tests
`cd DictusCore && swift test --filter 'DecodeLoopGuardTests|CohereNanoCapRecoveryTests'`
```
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testACappedLongDictationIsDecodedAgainInFifteenSecondPiecesWithNothingLost]' passed (0.162 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAnUncappedFirstPassIsReturnedUnchangedAfterOneDecode]' passed (0.080 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAPieceStillCappedIsHalvedUntilItIsNot]' passed (0.193 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAShortCappedDictationIsHalved]' passed (0.026 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testCappedAtTheFloorIsReportedNotHidden]' passed (0.127 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testJoinDropsEmptyPieces]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testPiecesEndAtTheQuietestFrameOfTheirSearchZone]' passed (0.029 seconds).
	 Executed 7 tests, with 0 failures (0 unexpected) in 0.618 (0.618) seconds
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testACappedDecodeStopsAtTheCeiling]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testADecodeThatEndedByItselfIsNeverCutOnItsLengthAlone]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAFewRepetitionsAreNotALoopEvenInACappedDecode]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInAScriptWithoutSpacesIsCut]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInTheMiddleOfALongDictationIsCutThereOnly]' passed (0.093 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopThatEndedByItselfAboveTheCeilingIsCut]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAnEmptyTextIsUntouched]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAnIrregularMiddleDotDoesNotHideALoop]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testANormalLongDictationIsUntouched]' passed (0.006 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testARepetitionThePiecesConfirmIsKept]' passed (0.133 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAWindowThatLoopedAndEndedBeforeACleanOneIsDecodedAgain]' passed (0.203 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testCaseAndPunctuationDoNotHideALoop]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testFastVietnameseIsKept]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testIntentionalRepetitionsAreKept]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopKeepsOneOccurrence]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopStoppedInsideAWordKeepsOneOccurrence]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheRecoveryPassesTheLanguageToTheGuard]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheWordsAroundTheLoopAreKept]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testVeryFastSpeechIsUnderTheCeiling]' passed (0.001 seconds).
	 Executed 19 tests, with 0 failures (0 unexpected) in 0.442 (0.443) seconds
	 Executed 26 tests, with 0 failures (0 unexpected) in 1.060 (1.062) seconds
	 Executed 26 tests, with 0 failures (0 unexpected) in 1.060 (1.063) seconds
```

## Each rule switched off in turn: the tests that fail
```
### Per-window guard (2 threads): no second decode of a repeating long text
testAWindowThatLoopedAndEndedBeforeACleanOneIsDecodedAgain
Executed 18 tests, with 3 failures
### Partial last word not recognised
testTheDeviceLoopStoppedInsideAWordKeepsOneOccurrence
Executed 18 tests, with 2 failures
### Clean EOS decodes judged like capped ones (repetition)
testARepetitionThePiecesConfirmIsKept
testIntentionalRepetitionsAreKept
Executed 18 tests, with 6 failures
### Clean EOS decodes sliced on the word cap
testADecodeThatEndedByItselfIsNeverCutOnItsLengthAlone
testFastVietnameseIsKept
Executed 18 tests, with 3 failures
### Vietnamese counted like other languages
testFastVietnameseIsKept
testTheRecoveryPassesTheLanguageToTheGuard
Executed 18 tests, with 2 failures
### Middle dot counted as a character
testAnIrregularMiddleDotDoesNotHideALoop
Executed 19 tests, with 1 failure
```
(The first five runs were made one commit earlier, with 18 tests; the last commit only adds the middle dot test.)

## Full suite
```
	 Executed 5091 tests, with 9 tests skipped and 0 failures (0 unexpected) in 62.412 (62.651) seconds
```

The first version's output, at 326ec07a, is in this branch's previous commit.
