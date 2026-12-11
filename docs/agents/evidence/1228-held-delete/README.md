# Evidence for #431 (held backspace at the start of a non-empty field)

iPhone 17 simulator, iOS 26.5, Xcode 27.2, 2026-12-11. Host: #419's `BackspaceProbe`
(`docs/research/419-backspace-cadence/harness/`, extended in this PR).

- `dictus-keyboard-caret-offset0.png`: the Dictus keyboard over the probe, "abc", caret at
  offset 0 (the « Accès complet requis » banner: Full Access could not be granted on this
  simulator, and the backspace path does not need it).
- `raw/`: the same logs as `docs/research/431-backspace-offset-zero/raw/` in the PR.
  `*.log` is the probe (every `deleteBackward`, including those that delete nothing);
  `*.kbd.log` is the keyboard's os_log (`keyRepeatStarted` / `keyRepeatStopped`).
  `shape-*` runs carried a temporary, uncommitted log of the proxy's shape (lengths only).

The `dictus-fix-*` logs were re-run on 2026-12-11 after the review on #1228 put the `""`
before-context back on #419's `hasText` guard and develop was merged in (head `10ecd5c5`'s
tree). Same counts as the first run.

The key pair:

- `dictus-literal-rule-caret-offset0-abc-6s.*`: the brief's literal nil/empty rule.
  34 `deleteBackward` calls, all deleting nothing; `keyRepeatStopped ticks=33 reason=touch`.
- `dictus-fix-offset0-abc-6s.*`: the shipped rule. 1 `deleteBackward` (touch-down);
  `keyRepeatStopped ticks=1 reason=nothingToDelete`.
- `dictus-fix-selectall-abc-4s.*`: select-all then hold. The 3 characters are deleted.
