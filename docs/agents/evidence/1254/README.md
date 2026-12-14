# #1254 : clavier séparé du Duo sans interrupteur (refs #1190)

Preuves de la PR #1254. Elle retire l'interrupteur Expériences « iPhone Duo : clavier séparé » de #1231. Ce n'est pas du code produit.

## Ce qui a été filmé

| | |
| --- | --- |
| PR | #1254, `feature/1190-duo-split-default` |
| Head filmé | `02c1541f`. L'app et le clavier portent ce SHA (`DictusBuildInfo.plist`). Build Debug simulateur, signé ad hoc |
| Simulateur Duo | `feature/1190-duo-split-default`, iPhone Duo (`iPhone19,4`), runtime iOS 27.2 (`iOS-27-2-iPhone19-4`), Xcode 27.2 (27B52). Créé pour ces preuves. Non allégé |
| Simulateur iPhone classique | `feature/1190-duo-split-default-iphone17`, iPhone 17, iOS 27.2 |
| Postures | L'aide charnière de #1181 (`1181-hinge.m`, sur `proofs/1231`) : `angle 0` plié, `angle 180` ouvert, `rotate portrait / landscape-left` |
| Champ texte | KbProbe (`1181-kbprobe.swift`, sur `proofs/1231`), compilé pour iOS 27 |
| Taps | **AXe 2.2.0**, le binaire signé de la release GitHub (Developer ID Cameron Cooke), en `--input-mode selected` sur l'écran actif du Duo (`axe displays`). `hosttap` ne touche plus rien sous le Xcode 27.2 de cette machine : le tap rend 0, mais le champ ne reçoit rien. AXe, lui, tape « e » sur l'écran intérieur du premier coup |
| Clavier | Dictus, avec Accès complet. Accordé dans Réglages › Général › Clavier › Claviers › Dictus, sur chaque simulateur, et vérifié : la case vaut 1 dans l'arbre d'accessibilité |

**Aucun interrupteur nulle part.** La clé `dictus.keyboard.duoSplit` n'existe plus dans le code. Au départ de la vidéo, `dictus.keyboard.duoSplitSelected` est effacée du groupe d'apps : le clavier part sur son défaut, « Joint ».

## Vidéo

`video/duo-split-4-postures-sans-interrupteur.mp4` (51 s, 1600 × 1600). Elle est faite de cinq morceaux `simctl io recordVideo`, chaînés par `compose` (`compose1190.swift` de #1231). Chaque morceau est remis à l'endroit pour son état final : `a:0 b:270 c:270 d:90 e:90`.

1. **Ouvert droit**, joint par défaut. Appui long sur ☰ : première ligne « Clavier : Joint | Séparé », « Joint » choisi. Tap sur « Séparé », puis ✕ : le clavier est séparé.
2. **Pli** : écran extérieur, joint.
3. **Plié tourné** : joint.
4. **Dépli tourné** (ouvert tourné) : joint.
5. **Retour droit** : séparé de nouveau. Appui long sur ☰, tap sur « Joint », puis ✕ : joint.

Le groupe d'apps suit les taps : `duoSplitSelected = 0` après « Joint ». Le morceau 5 a été refait une fois (`tools/vid-e.sh`) : le premier enregistrement s'arrêtait avant que le ✕ redessine le clavier. Pour le refaire, le choix « Séparé » est réécrit comme l'écrit la pastille, puis l'appareil est remis ouvert tourné : c'est l'état de fin du morceau 4.

## Captures (`captures/`, 3×)

- `duo-ouvert-droit-joint-par-defaut.png` : Duo ouvert droit, rien de stocké. Le clavier est joint et la barre a son ☰.
- `duo-panneau-clavier-joint-separe.png` : appui long sur ☰. La ligne « Clavier : Joint | Séparé » est là sans aucun réglage activé.
- `iphone17-clavier.png` : iPhone 17, le clavier Dictus joint comme sur develop. Rien ne change sur un iPhone non pliable.
- `iphone17-panneau.png` : iPhone 17, appui long sur ☰. Le panneau commence à « LANGUE DU CLAVIER » et n'a pas de ligne « Clavier ».
- `experiences-1.png`, `experiences-2.png` : DictusApp › Réglages › Expériences (build Debug), sur l'écran extérieur du Duo. La liste va de « Trackpad : un seul doigt » directement à « Disposition iPad » : l'interrupteur « iPhone Duo : clavier séparé » n'existe plus. Les identifiants de toute la page sont dans `experiences-tree-2.txt` : aucun `duoSplit`.

## La clé retirée

`retired-key.txt` : les deux clés sont écrites à 1 (`duoSplit`, `duoSplitSelected`), puis DictusApp est lancée. Après le lancement, `dictus.keyboard.duoSplit` n'est plus dans le groupe d'apps (`SharedKeys.clearRetiredKeys`), et `dictus.keyboard.duoSplitSelected` vaut toujours 1 : le choix du testeur est gardé.

## Ce qui n'est pas prouvé ici

- La frappe et le swipe sur un vrai Duo (`needs-physical-test`).
- Aucune comparaison pixel à pixel de l'iPhone 17 contre develop. « Inchangé » repose sur trois choses :
  - le code : `isFoldable` faux arrête `applies` et `updateSplit` avant toute lecture ;
  - `DuoSplitKeyboardTests.testAnyOtherDeviceIsJoinedAndReadsNothing`, qui compte 0 lecture ;
  - la capture.
- Le Duo est un runtime de simulateur : le matériel réel peut différer.

## Outils

`tools/` : `lib.sh` (celui de #1231, plus les fonctions AXe `AT`, `ALONG`, `ADESC`), `vid.sh`, `vid-e.sh`, `rec1190.sh` et `labels.py` (lit l'arbre `axe describe-ui`). Les sources Objective-C et Swift (hinge, hosttap, kbprobe, compose, frameat, sheet) sont celles de `proofs/1231`, `docs/agents/evidence/1231/duo-video/tools/`.
