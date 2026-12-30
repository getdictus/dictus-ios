
// MARK: - THROWAWAY: a mic tap during an ordinary keyboard dictation (cases 1 and 2, not for a PR)

extension FailedRecordingRetryTests {

    private static var ready = 0
    /// Observed once for the process: `removeObserver` cannot remove an observer registered with
    /// nil, so one per test would each count the same announcement.
    private static let countsReady: Void = DarwinNotificationCenter.addObserver(for: DarwinNotificationName.transcriptionReady) {
        MainActor.assumeIsolated { ready += 1 }
    }

    /// A keyboard dictation is transcribed for `held` seconds, and the mic is tapped one second in.
    private func tapDuringOrdinary(engineOn: Bool, isFirstURL: Bool, host: String?, held: Double, urlFirst: Bool = false) async throws {
        let name = "engine=\(engineOn ? "on" : "off") url=\(isFirstURL ? "first" : "next") host=\(host == nil ? "nil" : "Notes")\(urlFirst ? " URL-before-notification" : "")"
        let defaults = AppGroup.defaults
        let hearing = try await prepareForKeyboardTaps()
        hearing.text = "Bonjour à tous, nous commençons la réunion demain matin avec toute l'équipe."
        SmartModeStore.disarm()
        addTeardownBlock { @MainActor [coordinator] in
            UnifiedAudioEngine.isRunningForTest = nil
            coordinator.endPolishHandoff(abandonedAs: nil)
            coordinator.clearHandOffKeys()
        }
        // A first, ordinary tap: it makes the keyboard the origin of the dictation.
        MainTabView.hasHandledURL = true
        try await tapTheKeyboardsMic()
        XCTAssertEqual(coordinator.dictationOrigin, .keyboard)
        coordinator.pendingColdStartDictation = nil
        coordinator.endMicrophonePreparation()
        coordinator.updateStatus(.recording)
        coordinator.updateStatus(.idle)
        coordinator.endColdStartDisplay()
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertTrue(Self.hostShowsItsTabs, "ready, \(name)")
        defaults.set(false, forKey: SharedKeys.coldStartActive)
        defaults.removeObject(forKey: SharedKeys.lastTranscription)
        hostsOpened = []
        _ = Self.countsReady
        Self.ready = 0

        await EngineAccessGate.shared.acquire(.voiceNote)
        coordinator.audioEngine.audioSamples = speech
        coordinator.audioEngine.isRecording = true
        coordinator.updateStatus(.recording)
        coordinator.stopDictation(playsStopSound: false)
        let start = Date()
        for _ in 0..<200 where coordinator.status != .transcribing { try await Task.sleep(for: .milliseconds(10)) }
        let dictation = coordinator.dictationGeneration
        XCTAssertEqual(coordinator.status, .transcribing, name)
        try await Task.sleep(for: .seconds(1))
        UnifiedAudioEngine.isRunningForTest = engineOn
        MainTabView.hasHandledURL = !isFirstURL
        XCTAssertTrue(Self.hostShowsItsTabs, "no screen before the tap, \(name)")

        var up: Double?, down: Double?, ended: Double?, released = false
        let watch = Task { @MainActor in
            while !Task.isCancelled {
                let now = Date().timeIntervalSince(start)
                if !Self.hostShowsItsTabs { if up == nil { up = now } } else if up != nil, down == nil { down = now }
                if ended == nil, [.ready, .failed].contains(self.coordinator.status) { ended = now }
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
        if urlFirst {
            KeyboardDictationRequest.markRequested(in: defaults, requestID: UUID().uuidString)
            _ = await UIApplication.shared.open(try XCTUnwrap(KeyboardDictationURL.dictationURL(intent: .record, hostId: host)))
            try await Task.sleep(for: .seconds(1))
            DarwinNotificationCenter.post(DarwinNotificationName.startRecording)
            try await Task.sleep(for: .milliseconds(500))
        } else {
            try await tapTheKeyboardsMic(in: host)
        }
        XCTAssertEqual(coordinator.dictationGeneration, dictation, "the tap started nothing, \(name)")
        let flag = defaults.bool(forKey: SharedKeys.coldStartActive)
        let opened = hostsOpened
        while !released {
            if Date().timeIntervalSince(start) >= held { EngineAccessGate.shared.release(); released = true }
            try await Task.sleep(for: .milliseconds(20))
        }
        for _ in 0..<500 where ended == nil { try await Task.sleep(for: .milliseconds(10)) }
        try await Task.sleep(for: .seconds(8))
        let stillUp = !Self.hostShowsItsTabs
        let measured = Date().timeIntervalSince(start)
        watch.cancel()
        let text = defaults.string(forKey: SharedKeys.lastTranscription)?.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{00A0}", with: " ")
        let show = { (value: Double?) in value.map { String(format: "%.2f", $0) } ?? "never" }
        print("SCREEN | \(name) | up=\(show(up)) down=\(show(down)) transcriptionEnd=\(show(ended)) watchedUntil=\(show(measured)) stillUp=\(stillUp)"
            + " | coldStartActive=\(flag) then \(defaults.bool(forKey: SharedKeys.coldStartActive)) | hosts=\(opened)"
            + " | status=\(coordinator.status.rawValue) transcriptions=\(hearing.transcriptions) ready=\(Self.ready) text=\(text ?? "nil")")
        coordinator.endColdStartDisplay()
        try await Task.sleep(for: .milliseconds(500))
        print("SCREEN | \(name) | after endColdStartDisplay up=\(!Self.hostShowsItsTabs)")
        PersistentLog.flush()
        for line in PersistentLog.read().split(separator: "\n") where line.contains("hostReturn") || line.contains("coldStart")
            || line.contains("clearing-for-new") { print("LOG | \(name) | \(line)") }

        XCTAssertEqual(text, hearing.text, "the text, \(name)")
        XCTAssertEqual(hearing.transcriptions, 1, name)
        XCTAssertEqual(Self.ready, 1, "announced once, \(name)")
        XCTAssertNil(up, "« Dictée en cours » is up for a refused start, \(name)")
        XCTAssertFalse(stillUp, "« Dictée en cours » is still up, and no dictation runs, \(name)")
        XCTAssertFalse(flag, "coldStartActive for a refused start, \(name)")
        XCTAssertEqual(opened, [], "the user is sent away for no dictation, \(name)")
    }

    func testReproScreenEngineOffNextURL() async throws { try await tapDuringOrdinary(engineOn: false, isFirstURL: false, host: nil, held: 8) }
    func testReproScreenEngineOffNextURLNotes() async throws { try await tapDuringOrdinary(engineOn: false, isFirstURL: false, host: notes, held: 8) }
    func testReproScreenEngineOnFirstURL() async throws { try await tapDuringOrdinary(engineOn: true, isFirstURL: true, host: nil, held: 8) }
    func testReproScreenEngineOnFirstURLNotes() async throws { try await tapDuringOrdinary(engineOn: true, isFirstURL: true, host: notes, held: 8) }
    func testReproScreenEngineOffFirstURL() async throws { try await tapDuringOrdinary(engineOn: false, isFirstURL: true, host: nil, held: 8) }
    func testReproScreenEngineOffFirstURLNotes() async throws { try await tapDuringOrdinary(engineOn: false, isFirstURL: true, host: notes, held: 8) }
    func testReproScreenEngineOnNextURL() async throws { try await tapDuringOrdinary(engineOn: true, isFirstURL: false, host: notes, held: 8) }
    func testReproScreenURLFirstEngineOff() async throws { try await tapDuringOrdinary(engineOn: false, isFirstURL: false, host: nil, held: 8, urlFirst: true) }
    func testReproScreenURLFirstEngineOffNotes() async throws { try await tapDuringOrdinary(engineOn: false, isFirstURL: false, host: notes, held: 8, urlFirst: true) }
    func testReproScreenURLFirstEngineOnFirstURL() async throws { try await tapDuringOrdinary(engineOn: true, isFirstURL: true, host: nil, held: 8, urlFirst: true) }
}
