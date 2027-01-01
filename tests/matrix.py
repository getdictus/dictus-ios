# THROWAWAY, never committed: fakes a running engine, and measures the 24 cases of #1457.
# Run from the worktree root; undo with `git checkout -- DictusApp/Audio/UnifiedAudioEngine.swift DictusAppTests/LateKeyboardCancelTests.swift`.
p='DictusApp/Audio/UnifiedAudioEngine.swift'; t=open(p).read()
o='    var isEngineRunning: Bool { engine.isRunning }\n'; assert t.count(o)==1
open(p,'w').write(t.replace(o,'    var isEngineRunning: Bool { Self.isRunningForTest ?? engine.isRunning }\n    nonisolated(unsafe) static var isRunningForTest: Bool? // THROWAWAY\n'))
p='DictusAppTests/LateKeyboardCancelTests.swift'; t=open(p).read().rstrip(); assert t.endswith('}')
open(p,'w').write(t[:-1]+'''
    // THROWAWAY
    func testTheTwentyFourCases() {
        let coordinator = DictationCoordinator.shared
        for isWarm in [false, true] {
            for status in [DictationStatus.recording, .transcribing] {
                for order in orders {
                    let tap = callOffA1ThenTapA2(in: status, by: .givenUp)
                    UnifiedAudioEngine.isRunningForTest = isWarm
                    order.forEach(deliver)
                    let isLive = coordinator.liveKeyboardRequestID == tap
                    let isPreparing = coordinator.preparingMicrophoneFor == coordinator.dictationGeneration
                    let stored = AppGroup.defaults.string(forKey: SharedKeys.dictationStatus) ?? "nil"
                    var starts = 0
                    if !isWarm { coordinator.runParkedStartOnActivation(release: {}, start: { starts += 1 }) }
                    let isTaken = isLive && isPreparing && stored == "requested" && (isWarm || starts == 1)
                    let line = "engine=\\(isWarm ? "on" : "off") A1=\\(status.rawValue) \\(order.map(\\.rawValue)) live=\\(isLive) preparing=\\(isPreparing) stored=\\(stored) parkedStarts=\\(starts)"
                    print("MATRIX \\(isTaken ? "OK  " : "LOST") \\(line)")
                    XCTAssertTrue(isTaken, line)
                    coordinator.cancelDictation()
                    UnifiedAudioEngine.isRunningForTest = nil
                }
            }
        }
    }
}
''')
