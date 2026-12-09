# #1161 : preuves vidéo iPhone Duo (disposition des touches)

Captures et vidéos pour valider #1161 sans lancer le simulateur. Ce n'est pas du code produit, et rien ici n'entre dans la PR.

## Ce qui a été filmé

| | |
| --- | --- |
| PR | #1161, `feature/1157-duo-key-plane` |
| Head filmé | `fd779e67`. L'app et le clavier portent ce SHA (`build.txt`, `DictusBuildInfo.plist`), build Debug simulateur |
| Simulateur | `swipe-1157-duo`, iPhone Duo (`iPhone19,4`), runtime iOS 27.2 `24B91016s`, Xcode 27.2. Créé pour ces preuves, supprimé ensuite (voir « Le simulateur ») |
| Postures | Aide charnière de `proofs/1154` (`docs/agents/evidence/785/tools/hinge.m`) : `angle 0` plié, `angle 180` ouvert, `rotate portrait / landscape-left` |
| Taps | `hosttap` de `proofs/1160` (`tools/hosttap.m`, avec une trace ajoutée), cible 0x32 : n'atteint que le panneau intérieur |
| Champ texte | KbProbe, l'appli de test de l'étude #785 : un seul champ « Bonjour tout le mon », qui prend le focus au lancement. Le petit texte gris sous le champ est son journal (scène, écran, cadre du clavier) |
| Clavier | Dictus, sans Accès complet (d'où « Accès complet requis » dans la barre) |
| « Éteint » (`off`) | Interrupteur Debug « Disposition iPhone Duo » éteint (`dictus.keyboard.duoKeyPlane = NO`) : le comportement de develop |
| « Allumé » (`on`) | Le même interrupteur allumé |

**Pourquoi KbProbe et pas Rappels ou Notes.** Dans Rappels, il faut plusieurs taps pour atteindre un champ (accueil, demande d'accès aux contacts, nouveau rappel), et l'écran extérieur n'en reçoit aucun. KbProbe met le focus tout seul dans toutes les postures. C'est le champ de toutes les mesures Duo depuis #785.

## Le simulateur : sans simslim pour les taps

Sur un simulateur allégé avec simslim (`simslim on … --keep com.apple.remindd`), aucun tap de `hosttap` ne prend. Chaque message est acquitté (`sent … err=none`), mais ni « 123 », ni une lettre, ni le champ ne réagissent, quelle que soit la conversion des coordonnées (quatre essayées). Après `simslim off` sur le même simulateur, le premier tap sur « 123 » change de page, avec la conversion de #1162 (point (x, y) de la scène 951×669 → `hosttap y (951 − x) 669 951`). simslim coupe donc un service dont les taps venus de l'hôte ont besoin.

- **Captures et vidéo 1 :** simulateur non allégé.
- **Vidéo 2** (pli, dépli, rotation, sans tap) : livraison précédente, faite sur un simulateur allégé du même nom.

Sur le simulateur non allégé, iOS a affiché le clavier d'Apple au lieu de Dictus dans toute une série d'enregistrements où l'extension était arrêtée de force avant chaque lancement ; la série a été refaite sans cet arrêt. Chaque capture et chaque morceau de vidéo a donc été vérifié : sa dernière rangée a les 5 touches de Dictus, quand celle d'Apple en a 6.

## Captures (16)

Dans `captures/`, nommées `<posture>-<off|on>-<lettres|123>.png`, en 3×. Les rangées de chaque capture sont dans `keyscan.txt`.

Postures :
- `exterieur` : plié, écran extérieur, droit (466×678) ;
- `ouvert-droit` : ouvert à plat, tenu droit (951×669) ;
- `ouvert-tourne` : ouvert, tourné (669×951) ;
- `plie-tourne` : plié, tourné (678×466).

**Lettres.** Apparition fraîche du clavier : KbProbe et l'extension sont relancés dans la posture.

**123.** Aucune page n'est simulée autrement que par un vrai tap.
- **Ouvert droit :** tap sur « 123 », en (260, 633) éteint et en (215, 632) allumé, points de la scène.
- **Extérieur :** pli depuis l'ouvert droit. #1160 garde la page lors d'un pli.
- **Plié tourné :** rotation de l'appareil plié depuis l'extérieur en 123.
- **Ouvert tourné :** tap sur « 123 » dans cette posture, en (124, 856) éteint et en (121, 854) allumé.

À l'extérieur et en plié tourné, la page 123 arrive donc par un pli à chaud. Le clavier y garde la grille du panneau ouvert, ce que fait develop après un pli : la hauteur est celle de #1162, pas de cette PR.

**Constaté en passant (déjà sur develop, #1160) :** la rotation de l'appareil plié revient parfois aux lettres. C'est arrivé à deux essais sur trois pour la vidéo 1, refaite jusqu'à ce que la page tienne. Lors des captures, la page a tenu du premier coup.

Rangées mesurées (points d'écran ; hauteur / pas de rangée, largeur d'une lettre, de la première à la dernière touche) :

| Posture | Page | Éteint (= develop) | Allumé | Apple (étude #785) |
| --- | --- | --- | --- | --- |
| Extérieur | lettres | 42 / 54, 38,7, x 13,7 à 452,3 (plan de l'iPhone SE) | **45 / 56, 39,7, x 7 à 459** | 45 / 56, 40, x 6,7 à 459,7 |
| Extérieur | 123 (après pli) | grille régulière 35,3 / 42,6, 39, x 10 à 456 | **identique à éteint** | — |
| Ouvert droit | lettres et 123 | 32 / 40, 60,3, x 147 à 804 (plan SE tourné, 72 pt de marge) | grille régulière 35,3 / 42,5, 74, x 78 à 873 | 39 / 51,7, 69, x 85 à 866 |
| Ouvert tourné | lettres et 123 | 42 / 54, 58,7, x 13,7 à 655,3 | grille régulière 43 / 54, 59,3, x 10 à 659 | 46 / 59,7, 55,2, x 18 à 651 |
| Plié tourné | lettres et 123 | 28,7 à 32 / 40, 33, x 147 à 531 | **identique à éteint** | 33,3 / 42,3, 45,5, x 80 à 598 |

Ouvert, les rangées d'Apple demandent une grille de 198 pt (droit) et 228 pt (tourné). Dans cette PR, la grille fait 170 et 216 pt. La disposition revient alors à la grille régulière ; c'est #1162 (hauteurs) qui lui donne la place. À l'extérieur après un pli, il en va de même : la grille de 170 pt héritée est trop courte pour les rangées d'Apple (213 pt).

## Vidéos (interrupteur allumé)

Assemblées à partir d'enregistrements `simctl io recordVideo` (`tools/rec.sh`, `tools/compose.swift`). Le simulateur n'enregistre qu'un écran à la fois, dans le sens de sa mémoire d'image. Chaque morceau vient donc de l'écran où est le clavier, puis il est remis droit sur un fond carré noir. Les morceaux en lettres sont coupés à leurs 4 dernières secondes : l'apparition du clavier.

- `video/duo-on-4-postures-lettres-123.mp4` (34 s) : les 4 postures en lettres, puis en 123.
  - Lettres : extérieur, ouvert droit, ouvert tourné, plié tourné.
  - 123 :
    1. ouvert droit, avec le tap sur « 123 » en direct ;
    2. pli vers l'extérieur ;
    3. rotation de l'appareil plié ;
    4. ouvert tourné, avec le tap en direct.
  - Les passages d'une posture à l'autre en lettres sont coupés, un morceau par posture.

  Elle remplace la vidéo en lettres seules de la livraison précédente.
- `video/duo-on-pli-depli-rotation.mp4` (29 s) : le cas de #1160, clavier affiché tout du long :
  1. plié (extérieur) ;
  2. dépli (l'écran intérieur s'allume) ;
  3. rotation vers l'ouvert tourné ;
  4. rotation retour vers l'ouvert droit ;
  5. repli vers l'extérieur.

  Un morceau garde la même rotation du début à la fin. Pendant l'animation d'une rotation, l'image apparaît donc de biais, puis droite une fois posée.

## Ce qui diffère entre éteint et allumé

- **Extérieur :** en lettres, allumé, les touches d'Apple : 45 pt au lieu de 42, sur un pas de 56, et jusqu'aux bords du clavier (x 7 à 459 au lieu de 13,7 à 452,3). Même hauteur de clavier. En 123 après un pli, aucune différence : la grille héritée de l'ouvert est trop courte.
- **Ouvert droit :** le plan de l'iPhone SE tourné (touches de 32 pt, 72 pt de marge de chaque côté) laisse place à la grille régulière (35,3 pt sur toute la largeur), en lettres comme en 123. Les rangées d'Apple (39 pt) attendent la hauteur de #1162.
- **Ouvert tourné :** presque rien. Les touches passent de 42 à 43 pt (grille régulière au lieu du plan SE), en lettres comme en 123. Les 46 pt d'Apple attendent la hauteur de #1162.
- **Plié tourné :** aucune différence. Cette posture garde le plan de l'iPhone.

## Outils

- `tools/duo.sh` : postures, interrupteur, lancement frais, captures.
- `tools/caps.sh` : les 8 captures d'un état.
- `tools/rec.sh` : enregistrement d'un écran.
- `tools/compose.swift` : assemblage des morceaux, chacun remis droit et coupé à sa fin.
- `tools/hosttap.m` : le tap (#1160), avec une trace.
- `tools/tap.m` : un premier essai de tap depuis l'intérieur du simulateur, abandonné (pas fiable).
- L'aide charnière, `keyscan` et KbProbe sont sur `proofs/1154`.
