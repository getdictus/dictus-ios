# PR 1277, issue #1276: DecodeLoopGuard

Head `d6176168753134b95a71528808008525ba9edeb8`, 2026-12-16. Simulated decoder; no real Cohere decode.

## Tests
`cd DictusCore && swift test --filter 'DecodeLoopGuardTests|CohereNanoCapRecoveryTests'`
```
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testACappedLongDictationIsDecodedAgainInFifteenSecondPiecesWithNothingLost]' passed (0.158 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAnUncappedFirstPassIsReturnedUnchangedAfterOneDecode]' passed (0.078 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAPieceStillCappedIsHalvedUntilItIsNot]' passed (0.180 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAShortCappedDictationIsHalved]' passed (0.023 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testCappedAtTheFloorIsReportedNotHidden]' passed (0.115 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testJoinDropsEmptyPieces]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testPiecesEndAtTheQuietestFrameOfTheirSearchZone]' passed (0.027 seconds).
	 Executed 7 tests, with 0 failures (0 unexpected) in 0.581 (0.581) seconds
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testACancelledRetryIsNotAResult]' passed (0.063 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testACappedDecodeStopsAtTheCeiling]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testACodeDictatedBeforeTheLoopIsKept]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testADecodeThatEndedByItselfIsNeverCutOnItsLengthAlone]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAFewRepetitionsAreNotALoopEvenInACappedDecode]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInAScriptWithoutSpacesIsCut]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInTheMiddleOfALongDictationIsCutThereOnly]' passed (0.091 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopThatEndedByItselfAboveTheCeilingIsCut]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAMiddleCutKeepsTheClosingQuote]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAnEmptyTextIsUntouched]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAnIrregularMiddleDotDoesNotHideALoop]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testANormalLongDictationIsUntouched]' passed (0.006 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testARepetitionThePiecesConfirmIsKept]' passed (0.130 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAWindowThatLoopedAndEndedBeforeACleanOneIsDecodedAgain]' passed (0.194 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testCaseAndPunctuationDoNotHideALoop]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testFastVietnameseIsKept]' passed (0.002 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testIntentionalRepetitionsAreKept]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testRetriedPiecesOfJapaneseAndChineseAreJoinedWithoutSpaces]' passed (0.158 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopKeepsOneOccurrence]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopStoppedInsideAWordKeepsOneOccurrence]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheFirstPassStaysWhenTheRetryThrowsOrIsEmpty]' passed (0.257 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheRecoveryPassesTheLanguageToTheGuard]' passed (0.001 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheWordsAroundTheLoopAreKept]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testVeryFastSpeechIsUnderTheCeiling]' passed (0.001 seconds).
	 Executed 24 tests, with 0 failures (0 unexpected) in 0.907 (0.908) seconds
	 Executed 31 tests, with 0 failures (0 unexpected) in 1.488 (1.490) seconds
	 Executed 31 tests, with 0 failures (0 unexpected) in 1.488 (1.492) seconds
```

## Rules of the second review switched off in turn: the tests that fail
```
### Failed or empty retry not replaced by the first pass
testTheFirstPassStaysWhenTheRetryThrowsOrIsEmpty
Executed 24 tests, with 1 failure
### Cancellation swallowed
testACancelledRetryIsNotAResult
Executed 24 tests, with 1 failure
### Any run cut on cap evidence
testACodeDictatedBeforeTheLoopIsKept
testTheFirstPassStaysWhenTheRetryThrowsOrIsEmpty
Executed 24 tests, with 4 failures
### Punctuation of the last occurrence removed
testAMiddleCutKeepsTheClosingQuote
testCaseAndPunctuationDoNotHideALoop
Executed 24 tests, with 2 failures
### Japanese and Chinese joined with a space
testRetriedPiecesOfJapaneseAndChineseAreJoinedWithoutSpaces
Executed 24 tests, with 1 failure
```

## Rules of the first review, same check, made at 9dc4e332 or one commit earlier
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

## Full suite
```
	 Executed 5096 tests, with 9 tests skipped and 0 failures (0 unexpected) in 63.517 (63.777) seconds
```

Earlier heads' outputs are in this branch's previous commits.
