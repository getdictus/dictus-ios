# Apple's French keyboard: does tab correct the word before it? (#1355)

iPad Pro 13" (M5) simulator, iPadOS 26.5, Apple's French AZERTY, a `UITextView` on several lines
with autocorrection on. Each key is tapped on its centre, three runs per ending key. **It does, as
space and return do:**

| Typed | Text after | Runs |
|---|---|---|
| `prendrr` + space | `prendre ` | 3 of 3 |
| `prendrr` + return | `prendre\n` | 3 of 3 |
| `prendrr` + tab | `prendre\t` | 3 of 3 |

The simulator ships no French model, so nothing is corrected out of the box: on iPadOS 27.2,
`bureai` stayed as typed with all three keys. Apple's French model (February 2026 build) was
installed with `install-apple-french-sim.sh`, from the branch `docs/research-a-grave-vs-apple`.
With it, space also gives `tres` → `très`, `bureai` → `bureau`, `cuisinr` → `cuisine`.

Not checked: iPadOS 27.2 with the model, a physical iPad.

Raw text: `runs.txt`. Captures: `prendrr-<key>-before.png` and `-after.png`. Script: `appletab.py`.
