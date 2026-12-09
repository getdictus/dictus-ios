# #1162 : preuves vidéo iPhone Duo (hauteurs par posture)

Captures et vidéos pour valider #1162 sans lancer le simulateur. Ce n'est pas du code produit.

## Ce qui a été filmé

| | |
| --- | --- |
| PR | #1162, `feature/1158-duo-heights` |
| Head filmé | `33968355` : l'app et le clavier portent ce SHA (`DictusBuildInfo.plist`), build Debug simulateur |
| Simulateur | `swipe-1158-video`, iPhone Duo (`iPhone19,4`), runtime iOS 27.2 `24B91016s`, Xcode 27.2. Créé pour ces preuves, supprimé ensuite |
| Postures | Aide charnière de `proofs/1154` (`docs/agents/evidence/785/tools/hinge.m`) : `angle 0` plié, `angle 180` ouvert, `rotate portrait / landscape-left` |
| Champ texte | KbProbe, l'appli de test de l'étude #785 : un seul champ « Bonjour tout le mon », qui prend le focus au lancement. Le petit texte gris sous le champ est son journal (scène, écran, cadre du clavier) |
| Clavier | Dictus, sans Accès complet (d'où « Accès complet requis » dans la barre) |
| « Éteint » | Les deux interrupteurs Debug éteints : « Disposition iPhone Duo » (#1157) et « Hauteurs iPhone Duo » (#1158). C'est le comportement de develop |
| « Allumé » | Les deux interrupteurs allumés |

**Pourquoi KbProbe et pas Rappels ou Notes.** Pour ouvrir le clavier dans Rappels ou Notes, il faut toucher le champ. Or l'outil de tap (`hosttap`, de `proofs/1160`) n'atteint que l'écran intérieur : il ne touche pas l'écran extérieur. KbProbe met le focus tout seul, dans toutes les postures, et c'est le champ utilisé par toutes les mesures Duo depuis #785.

**Comment la page 123 est obtenue.** 123 est touché sur l'écran intérieur, puis la page passe à l'écran extérieur par le pli : #1160 garde la page lors d'un pli. Aucune page n'est simulée autrement.
- **Ouvert droit :** tap sur 123.
- **Extérieur :** le pli depuis l'ouvert droit garde 123.
- **Ouvert tourné :** nouveau tap sur 123. La rotation depuis l'ouvert droit revient aux lettres, voir « Constaté en passant ».
- **Plié tourné :** l'extérieur en 123, puis rotation de l'appareil plié.

## Captures (16)

Dans `captures/`, nommées `<posture>-<off|on>-<lettres|123>.png`, en 3×. Les planches `planche-off.png` et `planche-on.png` montrent les 8 captures de chaque état d'un coup d'œil.

Postures :
- `exterieur` : plié, écran extérieur, droit ;
- `ouvert-droit` : ouvert à plat, tenu droit (écran 951×669) ;
- `ouvert-tourne` : ouvert, tourné (669×951) ;
- `plie-tourne` : plié, tourné (678×466).

Hauteurs et rangées mesurées sur les captures en lettres (`keyscan.txt` liste toutes les rangées) :

| Posture | Éteint (= develop) | Allumé |
| --- | --- | --- |
| Extérieur | grille 216 + barre 52 = 268 pt, cadre iOS 305 ; touches 42 pt, pas 54, de x 13,7 à 452,3 | **même hauteur** (268, cadre 305) ; touches d'Apple 45 pt, pas 56, de x 7 à 459 |
| Ouvert droit | 170 + 52 = 222 pt, cadre 245 ; touches 32 pt, pas 40, de x 147 à 804 (plan de l'iPhone SE) | **199 + 52 = 251 pt**, cadre 274 ; touches 39 pt, pas 51,7, de x 85 à 866, aux positions d'Apple |
| Ouvert tourné | 216 + 52 = 268 pt, cadre 345 ; touches 42 pt, pas 54, de x 13,7 à 655,3 | **229 + 52 = 281 pt**, cadre 358 ; touches 46 pt, pas 59,7, de x 18 à 651, aux positions d'Apple |
| Plié tourné | 170 + 52 = 222 pt, cadre 243 ; touches 28,7 pt, de x 147 à 531 | **identique à éteint** : cette posture garde le clavier de l'iPhone |

La page 123 a les mêmes hauteurs que les lettres dans chaque posture. Ses rangées suivent la même grille. `logs/<capture>.log` donne pour chaque capture :
- `computeKbHeight`, la hauteur que le clavier déclare ;
- `endScreen`, le cadre qu'iOS donne au champ.

## Vidéos (interrupteur allumé)

Les vidéos sont assemblées à partir d'enregistrements `simctl io recordVideo`. Le simulateur n'enregistre qu'un écran à la fois : chaque morceau vient de l'écran où est le clavier. Les morceaux sont remis à l'endroit, et un bandeau en haut nomme la posture.

- `video/duo-on-4-postures-lettres-123.mp4` (27 s) : les quatre postures en lettres, puis en 123.
  - Ordre : extérieur, ouvert droit, ouvert tourné, plié tourné.
  - Les morceaux « tap sur 123 » montrent le changement de page en direct.
  - Les passages d'une posture à l'autre sont coupés : un morceau par posture.
- `video/duo-on-pli-depli-rotation.mp4` (28 s) : le cas de #1160, avec le clavier affiché tout du long.
  1. Plié (extérieur), puis dépli (l'écran extérieur s'éteint).
  2. Ouvert droit.
  3. Rotation vers l'ouvert tourné.
  4. Rotation retour vers l'ouvert droit.
  5. Repli vers l'extérieur.

  À chaque étape, la hauteur suit la posture, sans bande vide ni touche coupée. Le morceau 3 est tourné de 90° pour être lu droit ; l'animation de rotation y apparaît donc de biais. Les mêmes transitions sont mesurées dans `../coderabbit-plane/duo-fix-on/`.

## Ce qui diffère entre éteint et allumé

- **Extérieur :** même hauteur ; avec l'interrupteur allumé, les touches d'Apple (45 pt au lieu de 42, rangées plus larges).
- **Ouvert droit :** le clavier monte de 222 à 251 pt, et les touches passent de 32 pt (plan SE, 72 pt de marge sur les côtés) à celles d'Apple (39 pt, x 85 à 866).
- **Ouvert tourné :** le clavier monte de 268 à 281 pt, et les touches passent de 42 à 46 pt aux positions d'Apple (x 18 à 651).
- **Plié tourné :** aucune différence.

## Constaté en passant (non lié à #1162)

**La page 123 est parfois perdue sur une rotation, interrupteur éteint comme allumé.** Après une rotation, iOS fait réapparaître le clavier, et cette réapparition le ramène aux lettres.
- De l'ouvert droit à l'ouvert tourné : la page revient aux lettres à chaque fois, d'où un nouveau tap pour `ouvert-tourne-*-123`.
- Extérieur → plié tourné (rotation de l'appareil plié), interrupteur éteint : 2 essais sur 4. `extra/plie-tourne-off-123-page-perdue.png` montre un essai perdu ; la capture `plie-tourne-off-123.png` vient d'un essai où la page est restée.

C'est la remarque de CodeRabbit hors diff sur `KeyboardViewController.swift:589`, qui touche la page gardée de #1160 (`showLettersOnAppearance` dans `viewWillAppear`). Ce n'est pas l'objet de #1162.

## Fichiers

- `captures/` : les 16 captures.
- `planche-off.png`, `planche-on.png` : les planches.
- `video/` : les deux vidéos.
- `logs/` : les lignes de journal de chaque capture.
- `keyscan.txt` : les rangées de touches de chaque capture, en points (outil `keyscan` de #785).
- `extra/plie-tourne-off-123-page-perdue.png` : un essai où la page 123 a été perdue (voir ci-dessus).
- `tools/` : les scripts de cette prise.
  - `shots.sh` : les captures.
  - `clips.sh` : un morceau par posture.
  - `seq.sh` : la séquence pli / dépli / rotation.
  - `compose.swift` : l'assemblage des vidéos, avec rotation et bandeau.
  - `sheet.swift` : les planches.
  - Les outils communs (`hinge.m`, `keyscan.swift`, `kbprobe.swift`, `mkdev.sh`) sont dans `../tools/`, et `hosttap.m` est sur `proofs/1160`.
