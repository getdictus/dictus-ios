# #1232 : cadre du clavier en plié tourné (iPhone Duo), mesures

Preuves de l'enquête sur #1232. Ce n'est pas du code produit, et aucune PR ne les accompagne : la cause est dans iOS, et la décision (Titus) est de ne pas compenser.

## Ce qui a été mesuré

| | |
| --- | --- |
| Build | develop `f656cb8c` (après #1231), Debug simulateur, signé ad hoc. Aucun changement de code produit |
| Simulateur | iPhone Duo (`iPhone19,4`), runtime iOS 27.2 (24B91016s), Xcode 27.2 (27B52). Créé pour cette enquête, supprimé ensuite. Non allégé |
| Clavier | Dictus en premier, **Accès complet** accordé (Réglages, écran extérieur) |
| Champ | KbProbe (`tools/kbprobe.swift`, de #1181), dont `rc()` écrit ici le cadre hôte avec deux décimales |
| Postures | aide charnière de #1181 (`tools/hinge.m`) : `angle 0` plié, `angle 180` ouvert, `rotate portrait / landscape-left` |
| Taps | `axe` 2.2.0 (binaire de la release officielle), `--tap-style physical --input-mode selected` sur l'écran visé. `hosttap` (#1160) ne passe plus sous Xcode 27.2 |
| Cadre | `kbtop` : du premier pixel non blanc (à 3/4 de la largeur, en descendant depuis 218 pt) au bas de l'écran, sur la capture en 3×. Touches : `colscan` à x 163 |

Chemins vers le plié tourné :
- **A** : KbProbe et le clavier lancés plié tourné ;
- **B** : clavier affiché ouvert droit, puis plier, puis tourner ;
- **C** : clavier affiché plié droit (écran extérieur), puis tourner.

123 est touché dans la posture de départ du chemin, puis les gestes suivent (la page survit, #982).

## Résultat

| Page | A | B | C |
| --- | --- | --- | --- |
| lettres | **245,7** (hôte 245) | 243,7 (243) | 243,7 (243) |
| 123 | **245,7** (245) | 243,7 (243) | 243,7 (243) |

- La page ne change rien : c'est le chemin. C n'a pas de pli : c'est la rotation.
- Les touches sont aux mêmes y dans les six captures (1re rangée 294 à 326 pt). Les 2 pt sont dans le fond, au-dessus de la barre.
- Dictus déclare 222 pt par tous les chemins : un log temporaire (retiré, jamais commité) montre la fenêtre hébergée et toute la chaîne de vues à 528×222 en A comme en C (`logs/input-view-chain-*.log`, lignes `TEMP1232_`).
- Toute rotation du Duo décale le cadre hôte : ouvert droit 245 directement, 243 depuis ouvert tourné ; ouvert tourné 343 / 345 ; plié droit 305 / 307.
- Après C, une nouvelle apparition du clavier (même processus d'extension) redonne 245.
- Clavier sonde `HingeKbd` de #1181 (hauteur fixe 216, aucun code Dictus) : A 239, B 237, C 237. Ni une relance de la hauteur, ni `allowsSelfSizing`, ni `preferredContentSize` (comme `applyHeight` de Hex) ne changent ce cadre (`tools/probe-variants/`).
- Clavier AZERTY d'Apple : 229 à 230 par tous les chemins.

Détail : `RESUME-1232.txt`, `mesures.txt`, `captures/`, `logs/`, `tools/`.

## Ce qui n'est pas prouvé ici

- Un vrai iPhone Duo (simulateur seulement). À revérifier sur l'appareil.
- Un iPhone ordinaire : non mesuré (un seul simulateur pour cette enquête).
