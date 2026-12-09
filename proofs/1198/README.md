# Proofs for #1198 (OpenCode auto-return, refs #1197)

Commit tested: `7b4043fa` on `feature/1197-opencode-auto-return`. Not for merge.

## `swift test` (DictusCore, macOS)

`cd DictusCore && swift test`: 4698 tests, 4 skipped, 0 failures. The new test passes:

```
Test Case '-[DictusCoreTests.KnownAppSchemesTests testOpenCodeReturnsThroughItsBareScheme]' passed (0.000 seconds).
```

Every `KnownAppSchemesTests` line and the summary: [`swift-test.txt`](swift-test.txt).

## Simulator build

```
xcodebuild build -project Dictus.xcodeproj -scheme DictusApp \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

`** BUILD SUCCEEDED **`, no errors: [`build-simulator.txt`](build-simulator.txt). DictusApp embeds DictusKeyboard and DictusCore, so all three targets were compiled.

## Lint

`swiftlint lint --strict`: no violations.

## No simulator capture

OpenCode cannot be installed on a simulator (third-party App Store app), so the return to OpenCode cannot be shown there. The only check that counts is on device: dictate from the Dictus keyboard inside an OpenCode session with a draft, land back on the same session with the draft intact, and read `hostReturn hostId=ai.opencode.mobilecode outcome=returned` in the exported log. Pierre runs it on his iPhone before merge.
