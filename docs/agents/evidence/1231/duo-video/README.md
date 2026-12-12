# #1190 : preuves vidéo iPhone Duo (clavier séparé ouvert droit)

Captures et vidéos pour valider la PR #1231 sans lancer le simulateur. Ce n'est pas du code produit.

## Ce qui a été filmé

| | |
| --- | --- |
| PR | #1231, `feature/1190-duo-split-keyboard` |
| Head filmé | `3ffd4d5e` : l'app et le clavier portent ce SHA (`DictusBuildInfo.plist`), build Debug simulateur signé ad hoc (le groupe d'apps en a besoin) |
| develop comparé | `669c1ac1` (après #1228 et #1229), même simulateur, même méthode |
| Simulateur | `feature/1190-duo-split-keyboard`, iPhone Duo (`iPhone19,4`), runtime iOS 27.2, Xcode 27.2. Créé pour ces preuves, supprimé ensuite. **Non allégé** : `hosttap` ne touche plus l'écran sous simslim (#1161) |
| Postures | Aide charnière de #1181 (`tools/1181-hinge.m`) : `angle 0` plié, `angle 180` ouvert, `rotate portrait / landscape-left` |
| Champ texte | KbProbe (`tools/1181-kbprobe.swift`), l'appli de test de l'étude #785 : un seul champ « Bonjour tout le mon », qui prend le focus au lancement. Le petit texte gris sous le champ est son journal (scène, écran, cadre du clavier) |
| Taps | `hosttap` (#1160, `tools/1181-hosttap.m`) : n'atteint que l'écran intérieur. Chaque point est converti du repère de la scène vers celui de l'outil (`TW`/`TT` dans `tools/lib.sh`), et chaque tap est vérifié sur la capture suivante |
| Clavier | Dictus, **avec Accès complet** : accordé dans Réglages › Général › Clavier › Claviers › Dictus par cinq taps, chacun vérifié. Sans lui, pas de ☰ |
| « Éteint » | L'interrupteur `dictus.keyboard.duoSplit` (Expériences) éteint. Le choix ☰ est laissé sur « Séparé » : l'interrupteur seul garde le clavier joint |
| « Allumé » | L'interrupteur allumé, choix ☰ « Séparé » |

Les deux réglages sont écrits dans le groupe d'apps (`defaults write`) entre deux captures, comme les écrivent l'interrupteur et la pastille. Les deux ont aussi été touchés pour de vrai (captures `reglages-*` et `panneau-*` ci-dessous).

**Comment la page 123 est obtenue** (méthode de #1162) : 123 est touché sur l'écran intérieur.
- **Ouvert droit :** tap sur 123 (la touche 123 de la moitié gauche quand le clavier est séparé).
- **Extérieur :** le pli depuis l'ouvert droit garde 123.
- **Plié tourné :** l'extérieur en 123, puis rotation de l'appareil plié.
- **Ouvert tourné :** tap sur 123.

## Captures

Dans `captures/`, en 3×.
- `<posture>-<off|on>-<lettres|123>.png` : les 16 captures de la branche (`off` = éteint, `on` = allumé).
- `develop/<posture>-<lettres|123>.png` : les 8 mêmes sur develop `669c1ac1`.
- `planche-<posture>.png` : la planche avant/après de chaque posture. Colonnes : develop, éteint, allumé. Lignes : lettres, 123.

Postures :
- `exterieur` : plié, écran extérieur, droit (466×678) ;
- `ouvert-droit` : ouvert à plat, tenu droit (951×669), **la seule où le clavier se sépare** ;
- `ouvert-tourne` : ouvert, tourné (669×951) ;
- `plie-tourne` : plié, tourné (678×466).

### Hauteurs (points)

Cadre du clavier : du bord haut du clavier au bas de l'écran, lu sur la capture (`tools/kbtop.swift`). Touches : colonne de pixels à travers la première touche (`tools/colscan.swift`). Détail dans `mesures.txt`.

| Posture | Éteint (= develop) | Allumé |
| --- | --- | --- |
| Extérieur | cadre 305,7 ; touches 42 | **identique**, joint |
| Ouvert droit | cadre 245,7 ; touches 32, rangées à y 497 / 537 / 577 / 617 ; 60,3 de large, de x 147 à 804 | **séparé**, cadre 245,7 ; touches 32, **mêmes rangées** ; 46,3 de large, écart 10,7, moitiés aux bords (x 85 à 866), 232 pt vides au milieu |
| Ouvert tourné | cadre 343,7 ; touches 42 | **identique**, joint |
| Plié tourné | cadre 245,7 en lettres, 243,7 en 123 (voir « Constaté en passant ») ; touches 32 | **identique**, joint |

La hauteur déclarée ne bouge pas : le clavier séparé garde le cadre et les rangées du clavier joint.

### Interrupteur éteint contre develop

`tools/pixdiff.swift`, captures de la branche (`3ffd4d5e`, éteint) contre develop (`669c1ac1`), même posture, même page :

| Capture | Grille des touches (du haut de la 1re rangée au bas) | Écran entier |
| --- | --- | --- |
| extérieur, lettres | **0** px | 9 374 px |
| extérieur, 123 | **0** px | 5 852 px |
| plié tourné, lettres | **0** px | 5 264 px |
| plié tourné, 123 | **0** px | 6 499 px |
| ouvert droit, lettres | **0** px | 6 554 px |
| ouvert droit, 123 | **0** px | 5 813 px |
| ouvert tourné, lettres | **0** px | 5 264 px |
| ouvert tourné, 123 | **0** px | 5 678 px |

Les pixels de l'écran entier sont tous dans la barre d'outils et le champ : l'astuce « Maintenez le micro pour les modes », qui s'anime, le bord des boutons ☰ et micro, et le curseur qui clignote. Deux lancements du **même** build develop diffèrent autant, aux mêmes endroits : 8 341 px sur l'écran entier, 0 dans la grille (extérieur en lettres, build develop `650029f4` d'un premier passage, `tools/pixbox.swift`). Un premier passage avait 20 px dans le coin arrondi du clavier en plié tourné 123 : ce coin varie d'un passage à l'autre après une rotation, le passage refait donne 0.

### Le panneau ☰ et l'interrupteur

Ouvert droit, avec l'interrupteur allumé :
- `panneau-1-separe.png` : appui long sur ☰. Première ligne « Clavier : Joint | Séparé », « Séparé » choisi.
- `panneau-2-joint.png` : tap sur « Joint ». Le groupe d'apps passe à `dictus.keyboard.duoSplitSelected = 0`.
- `panneau-3-clavier-joint.png` : ✕, le clavier est joint.
- `panneau-4-clavier-separe.png` : retour par ☰ › « Séparé » (`= 1`), le clavier est séparé.
- `frappe-v-deux-moities.png` : « e », puis le V de la moitié gauche, puis celui de la moitié droite. Le champ reçoit « evv » : les deux copies tapent la même lettre.
- `panneau-5-interrupteur-eteint.png` : interrupteur éteint, le panneau n'a plus la ligne « Clavier ».
- `reglages-experiences-allume.png`, `reglages-experiences-eteint.png` : DictusApp › Réglages › Expériences, « iPhone Duo : clavier séparé ». Un tap l'éteint (`dictus.keyboard.duoSplit = 0`), un second le rallume (`= 1`).

## Vidéos (interrupteur allumé, « Séparé » choisi)

Les vidéos sont assemblées à partir d'enregistrements `simctl io recordVideo` (`tools/vid1190.sh`, `tools/compose1190.swift`). Le simulateur n'enregistre qu'un écran à la fois : chaque morceau vient de l'écran où est le clavier. Un enregistrement garde l'orientation que son écran avait au départ : chaque morceau est remis à l'endroit pour son état final.

- `video/duo-split-4-postures-lettres-123.mp4` (24 s) : un morceau par posture, chacun en lettres puis en 123.
  - Ordre : extérieur, plié tourné, ouvert droit, ouvert tourné.
  - Les morceaux de l'écran intérieur montrent le tap sur 123 en direct.
  - Les passages d'une posture à l'autre sont coupés.
- `video/duo-split-pli-depli-rotation.mp4` (32 s) : chaque geste filmé en direct, clavier affiché.
  1. Ouvert droit : séparé.
  2. Pli : écran extérieur, joint.
  3. Dépli : ouvert droit, séparé de nouveau.
  4. Rotation : ouvert tourné, joint.
  5. Retour droit : séparé.
  6. Pli puis rotation : plié tourné, joint. Pendant la rotation, l'écran extérieur apparaît de côté, comme vu par une caméra fixe.
  7. Dépli tourné : ouvert tourné, joint.
  8. Retour droit : séparé.

## Constaté en passant (déjà sur develop)

En plié tourné, le cadre du clavier fait 245,7 pt au lancement, mais 243,7 pt quand on y arrive par un pli puis une rotation. develop `669c1ac1` fait pareil : rien à voir avec cette PR. Le README de #1162 notait déjà « cadre 243 » pour cette posture, sans dire que la valeur dépend du chemin. Issue séparée : #1232.

## Ce qui n'est pas prouvé ici

- **Frappe et swipe sur un vrai Duo** (`needs-physical-test`) : la taille des pouces, la portée vers le milieu, l'autocorrection pendant une vraie frappe.
- **Le swipe à travers les deux moitiés** n'a pas été filmé. Le passage d'un trait sur le clavier joint est couvert par les tests DictusCore (`DuoSplitKeyboardTests` : chaque point se replie sur le clavier joint, le trait reste dans l'ordre).
- **L'iPhone Duo est un runtime de simulateur** : le matériel réel peut différer (écrans, charnière).
- La rangée du bas garde le globe du Duo : à gauche, le morceau d'espace ne fait qu'une touche et ne porte pas de libellé. La barre d'outils et les suggestions restent sur toute la largeur.

## Outils

`tools/` : les scripts de cette preuve (`lib.sh`, `caps1190.sh`, `vid1190.sh`, `rec1190.sh`) et les petits outils Swift de mesure. `1181-*` viennent de #1181 et `compose1190.swift` de #1161. La seule retouche de `compose` : appliquer l'orientation enregistrée de chaque morceau.
