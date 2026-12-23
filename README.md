# Proof for the parked start dropped after the idle timeout (issue #1342)

Simulator: iPhone 17, iOS 26.5, Debug builds, Whisper Small. "Before" is the PR without the guard in `startKeyboardDictationUnlessBeforeOnboarding`; "after" is the PR.

![Before on the left, after on the right](before-left-after-right.png)

Same moment after one mic tap in Safari. Left: Dictus is open and the microphone never starts. Right: recording.

## Exact conditions of the replay (`replay-1342.sh`)

1. Inactivity timeout set to 1 minute (the shortest that uses the timer), microphone allowed, Full Access on, model loaded, engine warm.
2. One dictation from the Dictus keyboard in Safari, then cancelled, so DictusApp has already been used.
3. Safari in front. Wait for the real `warmStateReleased reason=idleTimeout`. DictusApp still alive.
4. DictusApp frozen with `SIGSTOP`, standing in for iOS suspending it.
5. One tap on the keyboard's mic. DictusApp thawed 0.8 s later, after the keyboard's 500 ms URL fallback.
6. `post-during-url.c` posts the keyboard's start notification again while the URL is being handled.

Step 6 is an addition: on the iPhone the tap's own notification arrived after the URL. The simulator usually delivers it before, which is harmless, so without step 6 the bug depends on luck. Even with it the notification sometimes lands too late; the script marks each attempt `order=iphone` only when it landed between the park and the retry.

## Result

Before:

```
priming dictation recorded
attempt 1: order=iphone result=DROPPED isColdStart=false isEngineDead=true hasBeenActive=true
REPLAY END: iPhone-order attempts=1 last=DROPPED
```

After:

```
priming dictation recorded
attempt 1: order=iphone result=RECORDED isColdStart=false isEngineDead=true hasBeenActive=true
attempt 2: order=other result=RECORDED isColdStart=false isEngineDead=true hasBeenActive=true
attempt 3: order=other result=RECORDED isColdStart=false isEngineDead=true hasBeenActive=true
attempt 4: order=other result=RECORDED isColdStart=false isEngineDead=true hasBeenActive=true
attempt 5: order=other result=RECORDED isColdStart=false isEngineDead=true hasBeenActive=true
REPLAY END: iPhone-order attempts=1 last=RECORDED
```

With the fix, one attempt of this run had the iPhone's order. One earlier run with the fix also had it and recorded from the parked start. (A third had it too, but a second notification sent once Dictus was active started the recording, so it proves nothing.) Three earlier runs without the fix did not get that order and recorded: that is why the script repeats the tap.

The script's last check then ends both runs in `SMOKE FAIL`: it counts the widget extension's `SIGTERM`, caused by granting the microphone before any tap, as a crash. DictusApp did not crash.

## Log, before the fix

```
[2026-12-22T16:35:52Z] INFO    [keyboard] <KBD> keyboardMicTapped
[2026-12-22T16:35:52Z] INFO    [dictation] <KBD> statusChanged from=idle to=requested source=keyboardState
[2026-12-22T16:35:53Z] WARNING [lifecycle] <KBD> coldStartDarwinFallback elapsedMs=523 status=requested
[2026-12-22T16:35:53Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=2 engineRunning=false
[2026-12-22T16:35:53Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=2
[2026-12-22T16:35:53Z] INFO    [lifecycle] <APP> coldStartURLReceived isColdStart=false isEngineDead=true hasBeenActive=true
[2026-12-22T16:35:53Z] INFO    [lifecycle] <APP> coldStartFlagSet active=true context=engine dead
[2026-12-22T16:35:53Z] INFO    [dictation] <APP> dictationStarted fromURL=true appState=1 engineRunning=false
[2026-12-22T16:35:53Z] WARNING [dictation] <APP> dictationDeferred reason=cold start deferred to didBecomeActive, appState=1
[2026-12-22T16:35:53Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=1 engineRunning=false
[2026-12-22T16:35:53Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=1
[2026-12-22T16:35:53Z] DEBUG   [lifecycle] <APP> appDidBecomeActive
[2026-12-22T16:35:53Z] DEBUG   [audio] <APP> engineStateSnapshot engineRunning=false isRecording=false hasWhisperKit=true sessionConfigured=true allowsHaptics=true context=didBecomeActive
[2026-12-22T16:35:53Z] INFO    [lifecycle] <APP> coldStartRetry keyboardStatus=requested
[2026-12-22T16:35:53Z] INFO    [audio] <APP> warmStateReleased idleSeconds=0 reason=parkedStartDropped
[2026-12-22T16:35:53Z] INFO    [audio] <APP> audioHapticsAllowance context=releaseWarmState-parkedStartDropped allowed=true
[2026-12-22T16:35:53Z] INFO    [lifecycle] <APP> liveActivityEnded reason=warmStateReleased
[2026-12-22T16:35:57Z] WARNING [dictation] <KBD> watchdogReset source=keyboard staleState=requested
```

## Log, after the fix, same order

```
[2026-12-22T16:35:50Z] INFO    [keyboard] <KBD> keyboardMicTapped
[2026-12-22T16:35:50Z] INFO    [dictation] <KBD> statusChanged from=idle to=requested source=keyboardState
[2026-12-22T16:35:51Z] WARNING [lifecycle] <KBD> coldStartDarwinFallback elapsedMs=524 status=requested
[2026-12-22T16:35:51Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=2 engineRunning=false
[2026-12-22T16:35:51Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=2
[2026-12-22T16:35:51Z] INFO    [lifecycle] <APP> coldStartURLReceived isColdStart=false isEngineDead=true hasBeenActive=true
[2026-12-22T16:35:51Z] INFO    [lifecycle] <APP> coldStartFlagSet active=true context=engine dead
[2026-12-22T16:35:51Z] INFO    [dictation] <APP> dictationStarted fromURL=true appState=1 engineRunning=false
[2026-12-22T16:35:51Z] WARNING [dictation] <APP> dictationDeferred reason=cold start deferred to didBecomeActive, appState=1
[2026-12-22T16:35:52Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=1 engineRunning=false
[2026-12-22T16:35:52Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=1, start already waiting
[2026-12-22T16:35:52Z] DEBUG   [lifecycle] <APP> appDidBecomeActive
[2026-12-22T16:35:52Z] DEBUG   [audio] <APP> engineStateSnapshot engineRunning=false isRecording=false hasWhisperKit=true sessionConfigured=true allowsHaptics=true context=didBecomeActive
[2026-12-22T16:35:52Z] INFO    [lifecycle] <APP> coldStartRetry keyboardStatus=requested
[2026-12-22T16:35:52Z] INFO    [dictation] <APP> dictationStarted fromURL=true appState=0 engineRunning=false
[2026-12-22T16:35:52Z] INFO    [audio] <APP> audioEngineStarted
[2026-12-22T16:35:52Z] INFO    [audio] <APP> audioEngineStarted
[2026-12-22T16:35:52Z] INFO    [dictation] <KBD> statusChanged from=requested to=recording source=keyboardState
```

## Bluetooth microphone, simulated headset

Same replay with the microphone set to Bluetooth, on `0ad69263` (the PR with develop merged in). "Before" is that commit with the guard turned off.

What differs from the conditions above:

1. `dictus.audioInputPreference` is `bluetooth`.
2. DictusApp is launched with a throwaway library that makes the simulator report a Bluetooth headset, with a link that takes 1.5 s to come up: [`fake-headset-library.m`](https://github.com/getdictus/dictus-ios/blob/proofs/1329/1329/fake-headset-library.m), written for #1329. It is not in the PR.

Before:

```
attempt 1: order=iphone result=DROPPED isColdStart=false isEngineDead=true hasBeenActive=true
```

After:

```
attempt 1: order=iphone result=RECORDED isColdStart=false isEngineDead=true hasBeenActive=true
attempt 2: order=iphone result=RECORDED isColdStart=false isEngineDead=true hasBeenActive=true
```

Log, before:

```
[2026-12-23T08:38:01Z] INFO    [keyboard] <KBD> keyboardMicTapped
[2026-12-23T08:38:01Z] INFO    [dictation] <KBD> statusChanged from=idle to=requested source=keyboardState
[2026-12-23T08:38:01Z] WARNING [lifecycle] <KBD> coldStartDarwinFallback elapsedMs=523 status=requested
[2026-12-23T08:38:01Z] INFO    [lifecycle] <APP> coldStartURLReceived isColdStart=false isEngineDead=true hasBeenActive=true
[2026-12-23T08:38:01Z] INFO    [lifecycle] <APP> coldStartFlagSet active=true context=engine dead
[2026-12-23T08:38:01Z] INFO    [dictation] <APP> dictationStarted fromURL=true appState=1 engineRunning=false
[2026-12-23T08:38:02Z] INFO    [audio] <APP> audioSessionConfigured category=playAndRecord purpose=dictation microphone=bluetooth requestedInput=none route=MicrophoneBuiltIn
[2026-12-23T08:38:02Z] WARNING [dictation] <APP> dictationDeferred reason=cold start deferred to didBecomeActive, appState=1
[2026-12-23T08:38:02Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=1 engineRunning=false
[2026-12-23T08:38:02Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=1
[2026-12-23T08:38:02Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=1 engineRunning=false
[2026-12-23T08:38:02Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=1
[2026-12-23T08:38:02Z] INFO    [lifecycle] <APP> coldStartRetry keyboardStatus=requested
[2026-12-23T08:38:02Z] INFO    [audio] <APP> warmStateReleased idleSeconds=0 reason=parkedStartDropped
[2026-12-23T08:38:02Z] INFO    [audio] <APP> audioHapticsAllowance context=releaseWarmState-parkedStartDropped allowed=true
[2026-12-23T08:38:06Z] WARNING [dictation] <KBD> watchdogReset source=keyboard staleState=requested
[2026-12-23T08:38:06Z] INFO    [dictation] <KBD> statusChanged from=requested to=idle source=keyboardState
```

Log, after (attempt 1). The engine starts once the route is the headset:

```
[2026-12-23T08:38:01Z] INFO    [keyboard] <KBD> keyboardMicTapped
[2026-12-23T08:38:01Z] INFO    [dictation] <KBD> statusChanged from=idle to=requested source=keyboardState
[2026-12-23T08:38:02Z] WARNING [lifecycle] <KBD> coldStartDarwinFallback elapsedMs=524 status=requested
[2026-12-23T08:38:02Z] INFO    [lifecycle] <APP> coldStartURLReceived isColdStart=false isEngineDead=true hasBeenActive=true
[2026-12-23T08:38:02Z] INFO    [lifecycle] <APP> coldStartFlagSet active=true context=engine dead
[2026-12-23T08:38:02Z] INFO    [dictation] <APP> dictationStarted fromURL=true appState=1 engineRunning=false
[2026-12-23T08:38:02Z] INFO    [audio] <APP> audioSessionConfigured category=playAndRecord purpose=dictation microphone=bluetooth requestedInput=none route=MicrophoneBuiltIn
[2026-12-23T08:38:02Z] WARNING [dictation] <APP> dictationDeferred reason=cold start deferred to didBecomeActive, appState=1
[2026-12-23T08:38:02Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=1 engineRunning=false
[2026-12-23T08:38:02Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=1, start already waiting
[2026-12-23T08:38:02Z] DEBUG   [audio] <APP> engineDarwinStartReceived appState=1 engineRunning=false
[2026-12-23T08:38:02Z] WARNING [dictation] <APP> dictationDeferred reason=no engine running, appState=1, start already waiting
[2026-12-23T08:38:02Z] INFO    [lifecycle] <APP> coldStartRetry keyboardStatus=requested
[2026-12-23T08:38:02Z] INFO    [dictation] <APP> dictationStarted fromURL=true appState=0 engineRunning=false
[2026-12-23T08:38:02Z] INFO    [audio] <APP> audioSessionConfigured category=playAndRecord purpose=dictation microphone=bluetooth requestedInput=BluetoothHFP route=MicrophoneBuiltIn
[2026-12-23T08:38:04Z] DEBUG   [keyboard] <APP> diagnosticProbe component=UnifiedAudioEngine instanceID=microphone action=requestedInputWait details=waitedMs=1498 ready=true route=BluetoothHFP available=MicrophoneBuiltIn,BluetoothHFP preferred=BluetoothHFP
[2026-12-23T08:38:04Z] INFO    [audio] <APP> audioEngineStarted
[2026-12-23T08:38:04Z] INFO    [dictation] <KBD> statusChanged from=requested to=recording source=keyboardState
[2026-12-23T08:38:04Z] INFO    [audio] <APP> audioEngineStarted
```

## Tests

- `unit-test-before-fix.txt`: the new tests without the guard, 2 of 5 fail (the first tap does not record, the late notification abandons the waiting start).
- `unit-test-after-fix.txt`: the same tests with it, plus the late-cancel and microphone tests: 28 run, 0 failures.
- `smoke-test.txt`: `scripts/simulator-smoke-test.sh`, pass.

## Not covered

A real iOS suspension, the delivery order on an iPhone, and a real Bluetooth headset.
