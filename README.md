# Raw readings for #1424

Full `swift test --skip-build` in DictusCore, commit `f0c609a2b`, 8-core M1, 25 December 2026, old and new test file in turn.

| Pass | Start | Load average (1, 5, 15 min) | Free memory | Duration (s) | Executed | Skipped | Failures |
|---|---|---|---|---|---|---|---|
| old 1 | 07:15:37 | 7.37 18.06 37.89 | 50 % | 109.31 | 5432 | 9 | 0 |
| new 1 | 07:17:35 | 11.39 16.41 34.65 | 46 % | 67.60 | 5432 | 9 | 0 |
| old 2 | 07:18:53 | 11.06 14.87 32.51 | 47 % | 102.86 | 5432 | 9 | 0 |
| new 2 | 07:20:44 | 9.83 13.60 29.80 | 49 % | 65.62 | 5432 | 9 | 0 |
| old 3 | 07:21:58 | 8.34 12.33 28.04 | 48 % | 90.20 | 5432 | 9 | 0 |
| new 3 | 07:23:36 | 6.63 10.49 25.57 | 47 % | 74.54 | 5432 | 9 | 0 |

Medians: old 102.86 s, new 67.60 s.

Icon pixel tests alone, one run each: old 27.05 s, new 2.69 s.

Merged with develop `0a78d5501`, 26 December 2026, 19:09:30, load 22.89 25.90 42.47: 157.31 s, 5494 executed, 9 skipped, 0 failures.

Provoked failures (middle bar 43 instead of 42): old 39, new 39, same figures, on `f0c609a2b` and on the merged code.

Rendered icons, checksum of all checksums: `606157efc436542cf4bfecf4f73c6e43d8e1fe2e` with the old and the new code, no difference from git.
