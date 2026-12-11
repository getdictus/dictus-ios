# Smoke test with physical taps (PR #1230)

Proof branch only, never merged.

## Result

`scripts/simulator-smoke-test.sh`, run in full on the PR head `b3a2c98d` (develop `669c1ac1` + the change), 2026-12-12 00:37–00:39 CET:

```
SMOKE PASS commit=b3a2c98d device=130552F2-674C-44D8-B0B0-64539642780B runtime=iOS-26-5 iPhone-17
```

Simulator `Dictus Smoke`, iPhone 17, iOS 26.5. Xcode 27.2 (27B52), axe 1.8.0. Every step passed: navigation intro → language → intro (step 5, the one that failed before), Full Access, Dictus keyboard in Safari, mic tap, and the keyboard → app → keyboard chain at log lines tap 76, app launch 90, cold start 106, app failure 114, keyboard failure 111.

An earlier run on the same change, uncommitted (`669c1ac1-dirty`), passed too.

## Files

`run/`: the clean run.

| File | What |
| --- | --- |
| `report.txt`, `console.txt` | The script's report and console output (scratch paths replaced by `<artifacts>`) |
| `evidence.log` | The `fullAccess=true` line and the hand-off lines after the mic tap |
| `nav-1-intro.png`, `nav-2-language.png` | Onboarding before each navigation tap: the language step is reached |
| `full-access.png`, `keyboard.png`, `final.png` | Full Access, the Dictus keyboard in Safari before the mic tap, the end state |
| `resolve.log` | Package resolution |

`cause/`: the investigation of the step 5 failure on develop `650029f4` (same toolchain), copied as it was. `README.txt` summarises it; `demo-default-lost-physical-reaches.mp4` shows a default tap lost then a physical tap reaching the language step; `06`/`07` are the same check in iOS's Settings; `trials-1.txt`, `cycle-30.txt`, `tap-style.txt` hold the counts.
