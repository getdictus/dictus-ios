# Evidence for #1286 (refs #1285)

`paste-pill-1285.mp4`: Debug build of `da62f2ab`, simulator iPhone 17, iOS 27.2 (slimmed), Dictus keyboard with Full Access, recorded 2026-12-17 with `simctl io recordVideo`.

Host: Safari on a page served from the Mac (`python3 -m http.server --bind 127.0.0.1`) with a « Copier » button (`navigator.clipboard.writeText`) and two `<textarea>`s, one empty, one holding « Salut, on se voit ».

| Time | Action | Seen |
| --- | --- | --- |
| 3–4 s | Tap « Copier » | « Copié ✓ », no keyboard |
| 6–7 s | Tap the empty field | Keyboard up, « Coller » in the bar, no key pressed |
| 9–12 s | Tap the filled field | « Coller » still there |
| 14–17 s | Type `dem` | Suggestions `"dem" \| de \| des` replace « Coller » while typing (order unchanged) |
| 19 s | Tap the empty field | The row empties, « Coller » shows, no key pressed |
| 23 s | Tap « Coller » | « Rendez-vous à 18 h devant la gare » inserted, pill gone |

Before the fix, the same 19 s step left `"wem" | de | se` from the other field in the bar, and « Coller » only came back after a delete (log in #1285).

What this does not show: the hand-off between two host apps on an iPhone (case 2 of #1285), which is on the PR's device test.
