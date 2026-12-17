# #820 proofs: « Mots appris » screen (PR #1291)

iPhone 17, iOS 26.5 simulator (slimmed), Debug build of `feature/820-learned-words-screen` with the final rule (a first capital alone is checked), 2026-12-17. Status bar fixed at 09:41.

Seeded learned words (App Group plist, device shut down): maeche, troce, vraimant, wisprflow (« WisprFlow »), grokbot, chelou, rayan (« Rayan »), xcode (« XCode »), kubernetes.

| File | What it shows |
| --- | --- |
| `fr-light-list.png`, `fr-dark-list.png`, `en-light-list.png`, `en-dark-list.png` | « À vérifier » (maeche → marche, Rayan → rayon, troce → trace, vraimant → vraiment) above « Autres mots », each word as written |
| `fr-dark-keyboard-settings.png` | The entry in Réglages › Clavier: « Voir les mots appris » above « Réinitialiser les mots appris » |
| `fr-light-empty.png`, `fr-dark-empty.png` | After « Oublier 8 mots appris »: « Aucun mot appris » |
| `820-delete-maeche.mp4` | Rappels: `maeche` + space stays `Maeche` (learned). Dictus: « Maeche » under « À vérifier », swiped and deleted. Rappels: `maeche` + space becomes `Marche` |
| `keyboard-log-excerpt.txt` | The keyboard's decisions: `AUTOCORRECT-SKIP word="Maeche" reason=user-learned` before, `APPLIED orig="Maeche" → "Marche"` after |
| `store-after-keyboard-write.txt` | After the deletion, the keyboard still in memory wrote the store (grokbot 4 → 5) without maeche; casings kept |

The first lines of the log excerpt come from an earlier run on the same device, before the rule change. In that run, « askip » was pruned by the keyboard's one-shot trie-duplicate prune (`USERDICT-PRUNE`): it is in `fr_frequency.json`, so it was a bad seed. It was not deleted by the screen.
