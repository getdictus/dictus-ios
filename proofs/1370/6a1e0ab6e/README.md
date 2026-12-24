# Third run, on 6a1e0ab6e (thread on KeyboardView.swift:403)

2026-12-24, simulators, iOS/iPadOS 26.5 (23F77). `develop` is c48991c1. Traced builds carry the temporary lines of `trace.py`, never committed.

**iPad Air 11", real docked ↔ floating switch** (`ipad/switch-trace.txt`): four switches to floating, and back to docked.
- Every size of the grid goes through `bounds.didSet`: 0 missed, no `frame` set after init.
- Docked, the plane has four rows ending at 820 pt. It is recomputed (nil, even grid) at 320 pt before any size is asked.
- 28 size passes, 0 asked with a plane of another size. The deferred check ran 16 times and reloaded 0 times.
- Docking again creates a new view.

**Docked → 0 → floating in a test** (`DockedToFloatingTests.swift`, `docked-to-floating-tests.log`), not in the PR: passes when the width changes through a constraint, as in the extension; fails when it changes through `frame`, which the extension never does.

**iPhone 17, portrait**: letters, 123 and #+= pages, `develop` against 6a1e0ab6e, untraced builds: 0 pixels differ in the keyboard area (1206 × 978 px).

**reloadData on iPhone 17** (`iphone/reload-count-*.txt`), one run each:

| | develop | 6a1e0ab6e |
| --- | --- | --- |
| Cold opening | 5 | 5 |
| 123, #+=, back to letters | 1 each | 1 each |
| Closing | 1 | 1 |
| Reopening | 5 | 5 |
