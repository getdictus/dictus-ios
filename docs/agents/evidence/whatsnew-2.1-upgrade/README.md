# What's New 2.1: upgrade path from 2.0.3, simulator, Release

Proof, not for merge. Run on 2026-12-02.

## Builds

| | Ref | Commit | `CFBundleShortVersionString` (build) | `DictusBuildInfo.plist` |
|---|---|---|---|---|
| Old | tag `v2.0.3` | `256a030d02d81a5fd34c3d489465b1f132dc3218` | 2.0.3 (45) | `256a030d` |
| New | `origin/develop` | `4e29e82f01d729545f3804cf343ab7e156ce5371` | 2.1.0 (45) | `4e29e82f` |

Both built with `xcodebuild build -scheme DictusApp -configuration Release -sdk iphonesimulator`, ad-hoc signed (no signing flags), Xcode 27.2. Simulator: new iPhone 17, iOS 27.2, slimmed with `simslim on --keep com.apple.remindd`. App launched with `-AppleLanguages (en)`.

## The rule (`DictusCore/Sources/DictusCore/WhatsNew.swift`)

- The key is `dictus.lastVersionSeen` (`SharedKeys.lastVersionSeen`), a string in the App Group `UserDefaults` (`group.solutions.pivi.dictus`). What's New is due when `dictus.hasCompletedOnboarding` is true and `lastVersionSeen` is older than the running marketing version.
- A 2.0.x install leaves `lastVersionSeen = "2.0.x"`. 2.0.3 writes it on its first launch (`recordLaunch`), before onboarding.
- A new install has not completed onboarding, so `recordLaunch` writes the running version at the first launch. Its onboarding is never followed by What's New. On an update, the key is written once the sheet is on screen and the app is active (`recordSeen`).

## Steps and key values

Values were read from the App Group plist on disk (`Library/Preferences/group.solutions.pivi.dictus.plist`).

1. Installed 2.0.3, launched. The first launch wrote `lastVersionSeen = 2.0.3`, with onboarding not yet done.
2. Went through onboarding as a user: language → Settings → General → Keyboard → Add Dictus + Full Access → back → Continue through the steps, picked three Smart Modes, skipped "Try it now", "You're all set", started the free local trial. Parakeet v3 downloaded during onboarding. Opened Settings → About: **Version 2.0.3 (45)**. Screenshot `1-v2.0.3-settings-version.png`.
3. Terminated. **Before the upgrade: `lastVersionSeen = 2.0.3`, `hasCompletedOnboarding = true`.**
4. Installed 2.1.0 over it with `xcrun simctl install` (no uninstall). Still `2.0.3` / `true` before launch.
5. First 2.1.0 launch: the **"What's new in 2.1.0"** sheet appeared. Screenshot `2-v2.1.0-first-launch-whatsnew.png`, video `2-first-2.1-launch.mp4`. **After the first 2.1 launch: `lastVersionSeen = 2.1.0`** (written while the sheet was on screen).
6. Second 2.1.0 launch: **no sheet**, Home tab. Screenshot `3-v2.1.0-second-launch-no-sheet.png`. **After the second launch: `lastVersionSeen = 2.1.0`.**

## Things that differ from the brief

- **The sheet's highlights are Swipe to type, French and English together, and Apple-style suggestions.** `ReleaseNotes/2.1.0/en.txt` at `4e29e82f` has **no voice-notes item and no end-of-onboarding item**, in the highlights or in "All changes". If those were expected in 2.1, the notes need updating.
- **The sheet did not close through Continue.** Every Release launch of DictusApp on this simulator aborted with SIGABRT about 17 s after launch: `[com.apple.coreaudio] Initialize: RPC timeout. Apparently deadlocked. Aborting now.` The first 2.1 process died that way with the sheet still up, which removed it. That does not change the result: the key is written when the sheet appears, and the next launch did not show it. The abort is **not a 2.1 regression**. It also happened with all daemons back (`simslim off`), and with 2.0.3 reinstalled and relaunched on the same device after onboarding. Before onboarding, 2.0.3 ran for minutes without it. This was not investigated further.
