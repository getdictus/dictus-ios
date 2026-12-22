# #820 proofs on head `eff75f99` (PR #1291), 2026-12-22

iPhone 17, iOS 26.5 simulator (slimmed), Debug build of `eff75f99` (develop `26fba91f` merged). Learned words written into the App Group store beforehand, device shut down: Maeche, troce, vraimant, WisprFlow, grokbot, Rayan, XCode, kubernetes.

| File | What it shows |
| --- | --- |
| `01-keyboard-settings.png` | Réglages › Clavier: « Voir les mots appris » |
| `02-list-before.png` | The list: « À vérifier » (Maeche → marche, Rayan → rayon, troce → trace, vraimant → vraiment), then « Autres mots » |
| `03-maeche-kept.png` | Before the deletion, in Rappels: `maeche` + space stays « Maeche » |
| `04-swipe.png` | Maeche swiped, « Supprimer » showing |
| `05-list-after.png` | Maeche gone, the seven others unchanged, « WisprFlow » and « XCode » with their capitals |
| `06-maeche-corrected.png`, `07-others-kept.png` | Back in Rappels: `maeche` → « Marche »; `grokbot` and `rayan` kept; `bonjoru` → « bonjour » |
| `08-list-final.png`, `store-after.txt` | The list and the store at the end |
| `820-delete-maeche.mp4` | The whole run |
| `keyboard-log-excerpt.txt` | `reason=user-learned` for Maeche before, `APPLIED orig="Maeche" → "Marche"` after |

« Rayan » reads « rayan » at the end because it was typed in lowercase during the run: a learned word takes the form it is typed in (#1090). The screen did not change it.

The extra reminders above the last one come from attempts cut short while the Mac was overloaded.
