# #1437, PR #1444: a held return acts like a tap

## On the final head

Before is `39ccd065f`, after is `bb54d588f` (develop `83b328dc1` merged in), 2026-12-29, same simulators and settings. 3 passes each.

- `captures/final-iphone.png`, `captures/final-ipad.png`: before on top, after below. The iPad's second image is the finger
  resting on Tab, return still held: after, Tab is the grey key and nothing opens.
- `runs/final-<device>-<before|after>/results.txt`: what the host app received at each pass.
  iPhone `accent` slides beside the menu, so « e » stays chosen on both builds; `accent-pick` slides up to « è ».
- `tests/final-iphone.txt`, `tests/final-ipad.txt`: `KeyGridWidthTests` on `bb54d588f`.
- `harness/final.sh`, `harness/slide-back.sh`: these gestures.

These passes do not show that Tab's hold stays quiet: it types nothing. `tests/slid-over-tab-*.txt` does.

## First series

Before is `39ccd065f` (the code of #1435), after is `b90bd0caa`. Simulators: iPhone 17 and iPad Air 11" (M4),
portrait, docked keyboard, iOS 26.5, slimmed with simslim. Debug builds, French AZERTY, no Full Access.

- `captures/`: return held 2.5 s, before and after, on each device.
- `runs/<device>-<before|after>/results.txt`: every pass and what the host app received (`EDIT` is the new text,
  `ACTION-…` the field's action). The text is "ab" before each pass.
  The images of every pass (161) were deleted after the merge; `captures/` has one per device, before and after.
- `runs/trace/`: one held return on the base plus `trace.patch` (four log lines, never committed).
- `tests/`: the new test red on the base (iPhone), then both keyboard classes with the fix on each device.
- `tests/cancelled-return.txt`: a held return UIKit cancels, on #1435's head, on that head without its reset, and with
  the fix (`d4166b94d`, which only adds this test to `b90bd0caa`).
- `tests/rebased-*.txt`: the runs on `66cdc13e9`, the branch moved to develop `c81737ec7`.
- `tests/slid-over-tab-red.txt`, `tests/slid-over-tab-green-*.txt`: a held return slid over Tab, without its fix
  (`1e99df986`) then with it (`45d19fac9`, the whole class on both devices).
- `removed-no-other-use.txt`: the search for each removed name, before and after.
- `harness/`: the host app and the scripts. Gestures are played with `axe`.

`far` slides from return to above the keyboard. On the iPad the finger then rests on delete, whose repeat starts after
0.5 s: with the 0.4 s slide it is a matter of timing. The 0.15 s and 1.0 s slides show a hold and a tap give the same.
