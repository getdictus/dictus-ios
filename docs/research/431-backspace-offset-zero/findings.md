# Held backspace with the caret at the start of a non-empty field, measured (#431)

**Where:** iPhone 17 simulator, iOS 26.5, Xcode 27.2, headless, 2026-12-11.
**Instrument:** #419's `BackspaceProbe` (`../419-backspace-cadence/harness/`), extended with
`-caretOffset N` (park the caret at offset N), `-singleLine 1` (a `UITextField` instead of the
`UITextView`) and a log line per selection change. It logs every `deleteBackward()` a keyboard
issues, including the ones that delete nothing, which is the whole question here.
**Raw logs:** `raw/`. `*.log` is the probe; `*.kbd.log` is the Dictus keyboard's own os_log
lines (`keyRepeatStarted` / `keyRepeatStopped`), captured with `log stream`, which works without
Full Access.

Everything here is a simulator measurement. **No haptic is observable off-device**: every claim
about a vibration is a claim about which code path runs.

## 1. What Apple's keyboard does

French AZERTY, 6 s hold on `supprimer`:

| Case | `deleteBackward` calls | Then |
| --- | --- | --- |
| "abc", caret at 0 (`apple-caret-offset0-abc-6s.log`) | **1**, on touch-down, deletes nothing | nothing for the rest of the hold: the repeat never starts |
| "abc def", caret at 4 (`apple-caret-offset4-abcdef-6s.log`) | 4: the space, then c, b, a; the caret reaches 0 at 712 ms | nothing for the remaining ~5 s: the repeat stops when the caret reaches the start |
| "abc", all selected (`apple-selectall-abc-4s.log`) | 1, deletes the 3 selected characters | the field is empty, nothing more |
| control: 26 letters, caret at the end, 2 s (`apple-control-caret-end-2s.log`) | 21 | the hold was really held |

So Apple treats "nothing before the caret" like "empty field" (#419): it stops. The issue asked
whether the current behaviour was wrong or merely different. It is wrong.

## 2. What the host tells a keyboard extension at offset 0

A temporary os_log line in `DictusKeyboardBridge.hasNothingToDelete` (not committed) printed the
proxy's shape on each repeat tick, as lengths, never content (`shape-*.kbd.log`):

| Host state | `hasText` | `selectedText` | `documentContextBeforeInput` | `documentContextAfterInput` |
| --- | --- | --- | --- | --- |
| `UITextView` "abc", caret at 0 | true | nil | **nil** | "abc" (3) |
| `UITextField` "abc", caret at 0 | true | nil | **nil** | "abc" (3) |
| "abc", caret at 2, after the touch-down deletion | true | nil | nil | "c" (1) |
| "abc\ndef", caret at 4: touch-down deletes the line break, the hold then walks "abc" back to 0 | true | nil | 3, 2, 1, then **nil** | "def" (3) |
| empty field | false | nil | nil | nil |
| "\nabc", caret at 0 | **false** | nil | nil | nil |

**UIKit never reports `""` before a caret at offset 0. It reports `nil`.** The rule the issue
and the brief proposed — `nil` means "the host is not telling us", only an explicit `""` means
"nothing to delete" — therefore fixes nothing in these hosts. It was built and measured
(`dictus-literal-rule-caret-offset0-abc-6s.*`): 34 `deleteBackward` calls, 33 repeat ticks,
`keyRepeatStopped ticks=33 reason=touch`, every one of them a deletion of nothing and, on a
device, a haptic and a click. That is exactly the bug, unchanged.

What does tell the two `nil`s apart is the other side of the caret. A host that shares the text
after the caret is not withholding its context, so its `nil` before the caret is an answer. A
host that withholds everything, as a secure field is expected to, answers `nil` on both sides
and keeps #419's rule.

The rule that shipped is therefore #419's rule plus exactly one case: nothing selected, `nil`
before the caret and non-empty text after it means nothing to delete. An explicit `""` before
the caret still goes through #419's `hasText` guard: UIKit never reported it at offset 0, and a
host that bounds its context to the paragraph (WebKit, rich editors, a run of empty lines) could
report `""` while text sits further back, where stopping would cost a deletion. Across the 54
combinations of `hasText` × nil / `""` / text for the selection, the before- and the
after-context, the rule differs from #419's in two, both `hasText == true`, nothing selected,
`nil` before, "abc" after (`HeldDeleteTargetTests.testDiffersFrom419OnlyWithNilBeforeAndTextAfter`).

Two details:

- `hasText` is not ground truth: "\nabc" with the caret at 0 reports `hasText == false`. #419's
  rule already stopped the repeat there, correctly.
- Whether a host truncates the after-context at a line break was not measured. An empty
  after-context falls back to #419's rule, which can buzz but never stops a deletion.

## 3. Dictus with the fix

`HeldDeleteTarget.hasNothingToDelete` (DictusCore), 6 s holds unless stated. Re-measured on
2026-12-11 after the `""` case went back to #419's guard and develop was merged in (same rows,
same counts):

| Case | `deleteBackward` calls | Keyboard log |
| --- | --- | --- |
| "abc", caret at 0, `UITextView` (`dictus-fix-offset0-abc-6s.*`) | **1**, the touch-down one | `keyRepeatStopped ticks=1 reason=nothingToDelete` |
| "abc", caret at 0, `UITextField` (`dictus-fix-offset0-abc-textfield-6s.*`) | **1** | `ticks=1 reason=nothingToDelete` |
| "abc def", caret at 4 (`dictus-fix-abcdef-caret4-6s.*`) | 4, as Apple | `ticks=4 reason=nothingToDelete` |
| "abc", all selected, 4 s (`dictus-fix-selectall-abc-4s.*`) | 1, deletes all 3 characters | `ticks=1 reason=nothingToDelete` (the field is now empty) |
| control: 86 characters, caret at the end, 4 s (`dictus-fix-control-caret-end-4s.*`) | 28 edits: 20 character ticks at 100 ms, word mode from 2 507 ms at ~350 ms | `ticks=27 reason=touch` |

Same shape as Apple in every row. The control matches #419's measured cadence, so the 20-tick
threshold and the word-mode waves are untouched.

The stop reason was `documentEmpty` until this change; it is now `nothingToDelete`, since a
caret at the start of a full field is not an empty document.

## What was not measured

- **Haptics and clicks.** Unobservable in a simulator. "No vibration" in the PR is a claim about
  the code path (`.nothingToDelete` gives neither), to confirm on an iPhone.
- **A secure field.** iOS still does not offer Dictus to a host with a secure field (#419), so
  the `nil`/`nil` shape is an expectation, not a measurement.
- **Other hosts:** WebKit fields (Safari, Mail compose), Notes, Messages. Only `UITextView` and
  `UITextField` were measured. A host that withheld the text before the caret while sharing the
  text after it would now stop the repeat after the touch-down deletion.
- **A physical iPhone,** for any of the above.
