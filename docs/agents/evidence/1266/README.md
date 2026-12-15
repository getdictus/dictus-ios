# Proofs of #1266 (issue #1264: the word typed after a refused autocorrection)

iPhone 17 simulator, iOS 26.5, title field of a new reminder, 2026-12-15. Each image reads
left to right.

| Image | Shows |
|---|---|
| `dictus-1-lqeche-maeche.png` | marché written, erased, `maeche` typed, marche written |
| `dictus-2-trouce-troce.png` | trouvé written, erased, `troce` typed, trouve written |
| `dictus-3-vc-ca.png` | va written, erased, `ca` typed, ça written |
| `dictus-4-soleik-soleiq.png` | soleil erased, `soleiq` kept with soleil offered in the bar, then corrected further on: not learned |
| `dictus-5-same-word.png` | nuage erased, `nuagr` typed again: no correction shown, kept; further on it is still offered nuage: one time does not learn it |
| `dictus-journal.log` | Debug journal of the whole session: `UNDO-RETYPE`, `USERDICT-LEARN word="voitude" count=2` on the second insistence only |
| `apple-1-lqeche-maeche.png` | Apple: marche erased, `maeche` kept, marche still offered |
| `apple-2-vc-ca.png` | Apple: bcp erased, `ca` about to become ça |
| `apple-3-learned-typo-as-target.png` | Apple: `lqeche` gives marche before the refusals, `maeche` after |

Dictus 1, 2 and 3 use the tap offsets of the issue's device log where it has them.
