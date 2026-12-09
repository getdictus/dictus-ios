# #1161 : preuves vidéo iPhone Duo (disposition des touches)

Captures et vidéos pour valider #1161 sans lancer le simulateur. Ce n'est pas du code produit, et rien ici n'entre dans la PR.

## Ce qui a été filmé

| | |
| --- | --- |
| PR | #1161, `feature/1157-duo-key-plane` |
| Head filmé | `fd779e67`. L'app et le clavier portent ce SHA (`build.txt`, `DictusBuildInfo.plist`), build Debug simulateur |
| Simulateur | `swipe-1157-duo`, iPhone Duo (`iPhone19,4`), runtime iOS 27.2 `24B91016s`, Xcode 27.2, allégé avec simslim. Créé pour ces preuves, supprimé ensuite |
| Postures | Aide charnière de `proofs/1154` (`docs/agents/evidence/785/tools/hinge.m`) : `angle 0` plié, `angle 180` ouvert, `rotate portrait / landscape-left` |
| Champ texte | KbProbe, l'appli de test de l'étude #785 : un seul champ « Bonjour tout le mon », qui prend le focus au lancement. Le petit texte gris sous le champ est son journal (scène, écran, cadre du clavier) |
| Clavier | Dictus, sans Accès complet (d'où « Accès complet requis » dans la barre) |
| « Éteint » (`off`) | Interrupteur Debug « Disposition iPhone Duo » éteint (`dictus.keyboard.duoKeyPlane = NO`) : le comportement de develop |
| « Allumé » (`on`) | Le même interrupteur allumé |

Chaque capture est une apparition fraîche du clavier : KbProbe et l'extension sont relancés dans la posture.

**Pourquoi KbProbe et pas Rappels ou Notes.** Dans Rappels, il faut plusieurs taps pour atteindre un champ (accueil, demande d'accès aux contacts, nouveau rappel), et l'écran extérieur n'en reçoit aucun. KbProbe met le focus tout seul dans toutes les postures. C'est le champ de toutes les mesures Duo depuis #785.

## Captures

Dans `captures/`, nommées `<posture>-<off|on>-<lettres|123>.png`, en 3×. Les rangées de chaque capture sont dans `keyscan.txt`.

Postures :
- `exterieur` : plié, écran extérieur, droit (466×678) ;
- `ouvert-droit` : ouvert à plat, tenu droit (951×669) ;
- `ouvert-tourne` : ouvert, tourné (669×951) ;
- `plie-tourne` : plié, tourné (678×466).

Livrées : les 8 captures en **lettres** (4 postures × éteint / allumé).

**Manquent : les 8 captures en 123** (`<posture>-<off|on>-123.png`, les 4 postures × éteint / allumé). La page 123 ne s'obtient qu'en touchant la touche « 123 », et aucun tap n'a atteint ce simulateur :
- **`hosttap`** (de `proofs/1160`, copié dans `tools/hosttap.m`, avec une trace ajoutée). Chaque message part et est acquitté (`sent down=1 err=none`, `sent down=0 err=none`). Pourtant rien ne bouge, tant sur le panneau intérieur ouvert droit (« 123 » en (260, 633)) que sur le panneau tourné (« 123 » en (124, 856)). Une lettre « a » touchée n'est pas tapée, et le champ ne réagit pas non plus. C'est pareil après un redémarrage du simulateur. Sur l'écran extérieur, l'outil ne vise pas cet écran (cible 0x32). La cible 0x34 n'a pas été essayée : elle a redémarré SpringBoard chez #1162.
- **`tools/tap.m`**, un essai à moi (événement digitizer envoyé depuis l'intérieur du simulateur, comme l'aide charnière). Un tap a semblé fermer une alerte de Rappels ; les suivants n'ont rien fait. Il n'est pas fiable.
- Dictus n'a pas de crochet Debug pour changer de page. Il ne s'ouvre pas non plus en 123 sur un champ numérique : `keyboardType` ne sert qu'à la politique d'autocorrection.

Aucune page n'est simulée autrement.

Rangées mesurées sur les captures (points d'écran ; hauteur / pas de rangée, largeur d'une lettre, de la première à la dernière touche) :

| Posture | Éteint (= develop) | Allumé | Apple (étude #785) |
| --- | --- | --- | --- |
| Extérieur | 42 / 54, 38,7, x 13,7 à 452,3 (plan de l'iPhone SE) | **45 / 56, 39,7, x 7 à 459** | 45 / 56, 40, x 6,7 à 459,7 |
| Ouvert droit | 32 / 40, 60,3, x 147 à 804 (plan SE tourné, 72 pt de marge) | grille régulière 35,3 / 42,5, 74, x 78 à 873 | 39 / 51,7, 69, x 85 à 866 |
| Ouvert tourné | 42 / 54, 58,7, x 13,7 à 655,3 | grille régulière 43 / 54, 59,3, x 10 à 659 | 46 / 59,7, 55,2, x 18 à 651 |
| Plié tourné | 28,7 à 32 / 40, 33, x 147 à 531 | **identique à éteint** | 33,3 / 42,3, 45,5, x 80 à 598 |

Ouvert, les rangées d'Apple demandent une grille de 198 pt (droit) et 228 pt (tourné). Dans cette PR, la grille fait 170 et 216 pt. La disposition revient alors à la grille régulière ; c'est #1162 (hauteurs) qui lui donne la place.

## Vidéos (interrupteur allumé)

Assemblées à partir d'enregistrements `simctl io recordVideo` (`tools/rec.sh`, `tools/compose.swift`). Le simulateur n'enregistre qu'un écran à la fois, dans le sens de sa mémoire d'image. Chaque morceau vient donc de l'écran où est le clavier, puis il est remis droit sur un fond carré noir.

- `video/duo-on-4-postures-lettres.mp4` (25 s) : les 4 postures à la suite, **en lettres seulement** (pas de 123, même raison que plus haut). Chaque morceau montre l'apparition fraîche du clavier : extérieur, ouvert droit, ouvert tourné, plié tourné. Les passages d'une posture à l'autre sont coupés, un morceau par posture.
- `video/duo-on-pli-depli-rotation.mp4` (29 s) : le cas de #1160, clavier affiché tout du long :
  1. plié (extérieur) ;
  2. dépli (l'écran intérieur s'allume) ;
  3. rotation vers l'ouvert tourné ;
  4. rotation retour vers l'ouvert droit ;
  5. repli vers l'extérieur.

  Un morceau garde la même rotation du début à la fin. Pendant l'animation d'une rotation, l'image apparaît donc de biais, puis droite une fois posée.

## Ce qui diffère entre éteint et allumé

- **Extérieur :** allumé, les touches d'Apple : 45 pt au lieu de 42, sur un pas de 56, et jusqu'aux bords du clavier (x 7 à 459 au lieu de 13,7 à 452,3). Même hauteur de clavier.
- **Ouvert droit :** le plan de l'iPhone SE tourné (touches de 32 pt, 72 pt de marge de chaque côté) laisse place à la grille régulière (35,3 pt sur toute la largeur). Les rangées d'Apple (39 pt) attendent la hauteur de #1162.
- **Ouvert tourné :** presque rien. Les touches passent de 42 à 43 pt (grille régulière au lieu du plan SE). Les 46 pt d'Apple attendent la hauteur de #1162.
- **Plié tourné :** aucune différence. Cette posture garde le plan de l'iPhone.

## Outils

- `tools/duo.sh` : postures, interrupteur, lancement frais, captures.
- `tools/rec.sh` : enregistrement d'un écran.
- `tools/compose.swift` : assemblage des morceaux, chacun remis droit.
- `tools/hosttap.m`, `tools/tap.m` : les deux outils de tap essayés, aucun n'a marché ici (voir « Manquent »).
- L'aide charnière, `keyscan` et KbProbe sont sur `proofs/1154`.
