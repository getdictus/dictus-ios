# PR 1277, issue #1276: DecodeLoopGuard, without and with the guard

Command: `cd DictusCore && swift test --filter 'DecodeLoopGuardTests|CohereNanoCapRecoveryTests'`, 2026-12-16.
Simulated decoder; no real Cohere decode.

## Guard disabled (early `return (text, nil)`, at b95afa2b, DecodeLoopGuardTests only)
```
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:89: error: -[DictusCoreTests.DecodeLoopGuardTests testALoopInAScriptWithoutSpacesIsCut] : XCTAssertEqual failed: ("これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、これは何ですか、") is not equal to ("これは何ですか")
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:90: error: -[DictusCoreTests.DecodeLoopGuardTests testALoopInAScriptWithoutSpacesIsCut] : XCTAssertEqual failed: ("nil") is not equal to ("Optional(DictusCore.DecodeLoopGuard.Cause.repetition)")
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInAScriptWithoutSpacesIsCut]' failed (0.583 seconds).
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:48: error: -[DictusCoreTests.DecodeLoopGuardTests testALoopInTheMiddleOfALongDictationIsCutThereOnly] : XCTAssertEqual failed: ("[]") is not equal to ("[DictusCore.DecodeLoopGuard.Cut(cause: DictusCore.DecodeLoopGuard.Cause.repetition, wordsBefore: 124, wordsAfter: 3)]")
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:51: error: -[DictusCoreTests.DecodeLoopGuardTests testALoopInTheMiddleOfALongDictationIsCutThereOnly] : XCTAssertEqual failed: ("42") is not equal to ("2") - parole parole parole qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce parole parole
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInTheMiddleOfALongDictationIsCutThereOnly]' failed (0.098 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAnEmptyTextIsUntouched]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testANormalLongDictationIsUntouched]' passed (0.002 seconds).
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:83: error: -[DictusCoreTests.DecodeLoopGuardTests testCaseAndPunctuationDoNotHideALoop] : XCTAssertEqual failed: ("Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. Je ne sais pas, je ne sais pas. ") is not equal to ("Je ne sais pas")
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:84: error: -[DictusCoreTests.DecodeLoopGuardTests testCaseAndPunctuationDoNotHideALoop] : XCTAssertEqual failed: ("nil") is not equal to ("Optional(DictusCore.DecodeLoopGuard.Cause.repetition)")
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testCaseAndPunctuationDoNotHideALoop]' failed (0.000 seconds).
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:111: error: -[DictusCoreTests.DecodeLoopGuardTests testMoreWordsThanTheAudioCanHoldStopAtTheCeiling] : XCTAssertEqual failed: ("mot0 mot1 mot2 mot3 mot4 mot5 mot6 mot7 mot8 mot9 mot10 mot11 mot12 mot13 mot14 mot15 mot16 mot17 mot18 mot19 mot20 mot21 mot22 mot23 mot24 mot25 mot26 mot27 mot28 mot29 mot30 mot31 mot32 mot33 mot34 mot35 mot36 mot37 mot38 mot39 mot40 mot41 mot42 mot43 mot44 mot45 mot46 mot47 mot48 mot49 mot50 mot51 mot52 mot53 mot54 mot55 mot56 mot57 mot58 mot59 mot60 mot61 mot62 mot63 mot64 mot65 mot66 mot67 mot68 mot69 mot70 mot71 mot72 mot73 mot74 mot75 mot76 mot77 mot78 mot79 mot80 mot81 mot82 mot83 mot84 mot85 mot86 mot87 mot88 mot89 mot90 mot91 mot92 mot93 mot94 mot95 mot96 mot97 mot98 mot99 mot100 mot101 mot102 mot103 mot104 mot105 mot106 mot107 mot108 mot109 mot110 mot111 mot112 mot113 mot114 mot115 mot116 mot117 mot118 mot119 mot120 mot121 mot122 mot123") is not equal to ("mot0 mot1 mot2 mot3 mot4 mot5 mot6 mot7 mot8 mot9 mot10 mot11 mot12 mot13 mot14 mot15 mot16 mot17 mot18 mot19 mot20 mot21 mot22 mot23 mot24 mot25 mot26 mot27 mot28 mot29 mot30 mot31 mot32 mot33 mot34 mot35 mot36 mot37 mot38 mot39 mot40 mot41 mot42 mot43 mot44 mot45 mot46 mot47 mot48 mot49 mot50 mot51 mot52 mot53 mot54")
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:112: error: -[DictusCoreTests.DecodeLoopGuardTests testMoreWordsThanTheAudioCanHoldStopAtTheCeiling] : XCTAssertEqual failed: ("nil") is not equal to ("Optional(DictusCore.DecodeLoopGuard.Cut(cause: DictusCore.DecodeLoopGuard.Cause.durationCap, wordsBefore: 124, wordsAfter: 55))")
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testMoreWordsThanTheAudioCanHoldStopAtTheCeiling]' failed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testSpokenRepetitionsAreNotALoop]' passed (0.000 seconds).
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:29: error: -[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopKeepsOneOccurrence] : XCTAssertEqual failed: ("qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce") is not equal to ("qu'est-ce qu'il est")
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:30: error: -[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopKeepsOneOccurrence] : XCTAssertEqual failed: ("[]") is not equal to ("[DictusCore.DecodeLoopGuard.Cut(cause: DictusCore.DecodeLoopGuard.Cause.repetition, wordsBefore: 124, wordsAfter: 3)]")
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopKeepsOneOccurrence]' failed (0.001 seconds).
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:76: error: -[DictusCoreTests.DecodeLoopGuardTests testTheWordsBeforeTheLoopAreKept] : XCTAssertEqual failed: ("Bonjour à tous, qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est qu'est-ce qu'il est") is not equal to ("Bonjour à tous, qu'est-ce qu'il est")
DictusCore/Tests/DictusCoreTests/DecodeLoopGuardTests.swift:77: error: -[DictusCoreTests.DecodeLoopGuardTests testTheWordsBeforeTheLoopAreKept] : XCTAssertEqual failed: ("nil") is not equal to ("Optional(DictusCore.DecodeLoopGuard.Cut(cause: DictusCore.DecodeLoopGuard.Cause.repetition, wordsBefore: 63, wordsAfter: 6))")
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheWordsBeforeTheLoopAreKept]' failed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testVeryFastSpeechIsUnderTheCeiling]' passed (0.000 seconds).
	 Executed 10 tests, with 12 failures (0 unexpected) in 0.685 (0.686) seconds
	 Executed 10 tests, with 12 failures (0 unexpected) in 0.685 (0.687) seconds
```

## Guard enabled (head 326ec07a)
```
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testACappedLongDictationIsDecodedAgainInFifteenSecondPiecesWithNothingLost]' passed (0.160 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAnUncappedFirstPassIsReturnedUnchangedAfterOneDecode]' passed (0.080 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAPieceStillCappedIsHalvedUntilItIsNot]' passed (0.187 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testAShortCappedDictationIsHalved]' passed (0.024 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testCappedAtTheFloorIsReportedNotHidden]' passed (0.116 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testJoinDropsEmptyPieces]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.CohereNanoCapRecoveryTests testPiecesEndAtTheQuietestFrameOfTheirSearchZone]' passed (0.027 seconds).
	 Executed 7 tests, with 0 failures (0 unexpected) in 0.594 (0.595) seconds
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInAScriptWithoutSpacesIsCut]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testALoopInTheMiddleOfALongDictationIsCutThereOnly]' passed (0.092 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testAnEmptyTextIsUntouched]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testANormalLongDictationIsUntouched]' passed (0.003 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testCaseAndPunctuationDoNotHideALoop]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testMoreWordsThanTheAudioCanHoldStopAtTheCeiling]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testSpokenRepetitionsAreNotALoop]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheDeviceLoopKeepsOneOccurrence]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testTheWordsBeforeTheLoopAreKept]' passed (0.000 seconds).
Test Case '-[DictusCoreTests.DecodeLoopGuardTests testVeryFastSpeechIsUnderTheCeiling]' passed (0.000 seconds).
	 Executed 10 tests, with 0 failures (0 unexpected) in 0.097 (0.097) seconds
	 Executed 17 tests, with 0 failures (0 unexpected) in 0.691 (0.693) seconds
```

## Full suite
```
	 Executed 5082 tests, with 9 tests skipped and 0 failures (0 unexpected) in 59.047 (59.259) seconds
```
