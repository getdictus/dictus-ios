# Three app switches in a row (build 67 report)

Pierre saw on build 67 that the keyboard colour changed only once. `build/67` contains #1191 and #1195
but none of #1214's commits: there the keyboard read the colour only when its process started.

This run checks #1214 (`12aaf979`, Debug, switch on, Pro forced) on the exact case: the Dictus
keyboard already open in another app, then three times: go to DictusApp › Réglages › Apparence, tap
another colour, come back. Simulator iPhone 17, iOS 26.5, created for the run and deleted after it.

The other app is Safari's address bar. The simulator has no Notes. Messages opened its
conversations without a message field. Rappels ends editing when it goes to the background, so the
keyboard was no longer up on return. Safari keeps the field focused, and the keyboard comes back on
its own with a new controller (`viewWillAppear`), as Notes does on a phone. Switching apps is
`simctl launch`, the same as tapping the icon.

| Round | Tapped | Expected mic | Mic on return | Log |
|---|---|---|---|---|
| start | (gold stored) | `#795000` | `#795000` | |
| 1 | Violet | `#6932CC` | `#6932CC` | `reason=darwin changed=true palette=violet` |
| 2 | Sarcelle | `#006078` | `#006078` | none: iOS relaunched the keyboard process, which read teal at start |
| 3 | Orchidée | `#9500A6` | `#9500A6` | `reason=darwin changed=true palette=orchid` |

Each colour is the palette's light value (`docs/research/1186-accent-colour/palette.csv`), read at
the mic (340, 560) pt on the full-size capture. Rounds 1 and 3 kept the same keyboard process
(47612, then 50509), so the colour came from the app's Darwin post. Round 2 is the other path, a
fresh process. Files: `rounds.txt` (the run's output), `log-excerpt.txt`, and for each round the app
after the tap (`0Na`) and Safari on return (`0Nb`).
