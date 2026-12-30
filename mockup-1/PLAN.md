# Captures App Store 2.2 : iPad 13 pouces et iPhone Duo (étape 1)

Issues : #1359 (captures iPad 13 pouces) et #896 (captures iPhone Duo).
App : `origin/develop` à `130ba1ad4`, version 2.2.0, compilation Release, iOS 27.2, français, clair, 09:41.

![Planche](planche.jpg)

## Ce que Pierre doit choisir

1. Les 4 maquettes : style et titres, oui ou non.
2. Le sens : image en portrait partout (recommandé, voir plus bas).
3. Les défauts 1 et 2 : corrigés avant l'étape 2, ou images correspondantes retirées.
4. La cinquième langue : le dépôt n'en contient que quatre (en-GB, fr-FR, de-DE, es-ES).

## 1. Ce qui reste derrière un interrupteur

Aucun interrupteur Debug ou Expériences n'a été changé.

| Fonction | App Store 2.2 | Où |
|---|---|---|
| Disposition iPhone Duo des touches (#1157, #1161) | Éteinte, Debug seulement | `keyboardDuoKeyPlane`, `offInRelease` |
| Hauteurs de grille iPhone Duo (#1158, PR #1162) | Éteintes, Debug seulement | `keyboardDuoGridHeights`, `offInRelease` |
| Vitesse du trackpad façon Apple (#1279) | Éteinte, builds de test seulement | menu Expériences |
| Modèle de langue local (#996) | Éteint, Debug seulement | |
| Clavier séparé du Duo (#1190) | Disponible, réglage visible, « Joint » par défaut | appui long sur ☰, Duo ouvert en paysage |
| Clavier iPad : mise en page, rangées, hauteurs, touche de masquage (#1174, #1354, #1355, #1310, #934) | Actif, sans interrupteur | |

Réglages normaux touchés pour les captures :

- « Clavier : Séparé » sur le Duo, pour l'image 2. C'est un choix que l'utilisateur fait lui-même.
- « Activité en direct » coupée pour les captures de dictée. L'enregistrement est simulé par l'outil du dépôt (`inject-recording.sh`), donc l'île dynamique affichait un état faux.
- Pro : essai de 14 jours normal. Aucune des 4 maquettes n'a besoin de Pro.

L'app d'e-mail et la messagerie autour du clavier sont une petite app neutre écrite pour ces captures. Le clavier Dictus y est le vrai. Rien n'est redessiné par-dessus.

## 3. Défauts trouvés

Captures brutes dans `captures/defauts/`. Rien n'est corrigé, aucune issue créée.

| # | Appareil | Sens | Ce qui cloche | Capture |
|---|---|---|---|---|
| 1 | iPad 13 | portrait et paysage | Lecteur de message vocal : la première ligne est grisée, car le fondu du haut vaut 10 % d'un panneau devenu très haut (`VoiceNoteReaderView.edgeFade`). | `ipad-portrait-lecteur.png`, `ipad-paysage-lecteur.png` |
| 2 | Duo fermé | portrait | Île dynamique : « Actif » est coupé en « A… ». | `duo-ferme-ile-dynamique.png` |
| 3 | iPad 13 | portrait et paysage | Réglages : le texte du délai d'inactivité parle de la Dynamic Island, que l'iPad n'a pas. | `ipad-portrait-reglages.png` |
| 4 | Duo fermé | portrait | Modèles : « Parakeet v3 » passe sur deux lignes. | `duo-ferme-modeles.png` |

Propres, mais peu vendeurs : l'Accueil iPad est surtout vide, et Modèles iPad laisse la moitié basse vide en portrait. Le plan ne montre pas l'Accueil.

## 4. Plan des images

**Sens recommandé : image en portrait partout.** Trois raisons :

- la fiche iPhone est en portrait, les jeux se ressemblent ;
- les deux formats du Duo ont presque la même proportion (0,69 et 0,70), donc fermé et ouvert se suivent sans saut dans l'unique emplacement ;
- l'appareil, lui, peut être couché dans l'image quand son écran le mérite.

### iPad 13 pouces, 2064 x 2752, 7 images

| # | Titre | Écran | Ce que ça prouve |
|---|---|---|---|
| 1 | Parlez au lieu de taper | Dictée, iPad en paysage. **Maquette faite** | La dictée occupe tout le clavier de l'iPad |
| 2 | Un vrai clavier pour votre iPad | Clavier, iPad en portrait. **Maquette faite** | Rangée de chiffres, tabulation, touche de masquage |
| 3 | Traduisez en parlant (Pro) | Choix du mode | Les modes intelligents existent sur iPad |
| 4 | Lisez vos vocaux dans le clavier (Pro) | Lecteur | Le lecteur existe sur iPad. **Bloquée par le défaut 1** |
| 5 | Retrouvez toutes vos dictées | Historique, paysage | Vraie mise en page iPad : liste et texte côte à côte |
| 6 | Votre voix reste sur votre iPad | Modèles, paysage | Les modèles sont « Sur cet iPad », grille en colonnes |
| 7 | Dictez dans plus de 40 langues | Texte seul | Même promesse que sur iPhone |

### iPhone Duo, un seul ordre, 8 images

Extérieur 1398 x 2034 (images 1, 4, 6), ouvert 2007 x 2853 (images 2, 3, 5, 7, 8). Maximum : 10 pour les deux ensemble.

| # | Duo | Titre | Écran | Ce que ça prouve |
|---|---|---|---|---|
| 1 | Fermé | Dictez sans le déplier | Dictée. **Maquette faite** | L'app tient sur l'écran extérieur |
| 2 | Ouvert, paysage | Dépliez, tapez à deux pouces | Clavier séparé. **Maquette faite** | Clavier pensé pour le Duo |
| 3 | Ouvert, portrait | Gardez votre texte sous les yeux | Dictée | Le texte reste visible au-dessus du clavier |
| 4 | Fermé | Traduisez en parlant (Pro) | Choix du mode | Les modes marchent sans déplier |
| 5 | Ouvert, paysage | Lisez vos vocaux dans le clavier (Pro) | Lecteur | Conversation et texte ensemble |
| 6 | Fermé | Un vrai clavier dans votre langue | Trois claviers | AZERTY, QWERTY, QWERTZ sur l'écran extérieur |
| 7 | Ouvert, portrait | Votre voix reste sur votre iPhone | Modèles | Tout est sur l'appareil |
| 8 | Ouvert | Dictez dans plus de 40 langues | Texte seul | Même promesse que sur iPhone |

## 5. Les 4 maquettes

| Fichier | Taille | Transparence |
|---|---|---|
| `ipad-01-hero.png` | 2064 x 2752 | non |
| `ipad-02-keyboard.png` | 2064 x 2752 | non |
| `duo-01-closed.png` | 1398 x 2034 | non |
| `duo-02-split.png` | 2007 x 2853 | non |

- Cadres : ceux d'Apple (Apple Design Resources) pour l'iPad Pro 13 pouces M5 et l'iPhone Duo. Aucun cadre dessiné.
- La femme de l'image 1 iPhone tient un iPhone : elle n'est pas reprise sur l'iPad.
- L'iPhone s'exporte à l'identique : les 9 fichiers PNG fr-FR (7 images, 2 variantes sans logos) sont identiques à l'octet près avant et après l'ajout.
- Les icônes d'apps du ruban viennent de l'App Store à chaque export. Deux images iPhone (1 et 2) diffèrent donc déjà des fichiers du dépôt, seulement sur ces icônes.

## 6. Les 7 images iPhone v16-B

Comparées à la compilation de develop sur iPhone 17 Pro Max.

| # | Image | Verdict | Différence visible |
|---|---|---|---|
| 1 | Parlez au lieu de taper | Encore juste | Aucun écran de l'app |
| 2 | Dictez dans toutes vos apps | Encore juste | Aucune |
| 3 | Traduisez en parlant | **À refaire** | La liste par défaut est Normal, Structuré, Liste, → EN. L'image montre Message au lieu de Structuré. Pendant l'essai, chaque mode porte aussi « PRO ». |
| 4 | Lisez vos vocaux dans le clavier | Encore juste | Aucune, sauf le texte d'exemple |
| 5 | Un vrai clavier dans votre langue | **À refaire** | Barre de suggestions redessinée : le mot du milieu est dans une pastille, plus en gras. Vérifié en français seulement. |
| 6 | Votre voix reste sur votre iPhone | **À refaire** | « Small (Quantized) » s'appelle « Small (quantifié) ». Nouvelle section « Apple ». |
| 7 | Dictez dans plus de 40 langues | Encore juste | Aucun écran. La liste Whisper sur laquelle repose « 40 » n'a pas changé. |

## 7. Poids dans le dépôt

Versionné aujourd'hui dans `assets/appstore` (315 fichiers) :

- `export/` : environ 125 Mo, dont toutes les anciennes versions v1 à v15-B. v16-B seule pèse 29 Mo pour 4 langues.
- `art/` : 15 Mo. `captures/` : 7 Mo. Le reste (gabarit, textes, outils) est négligeable.

Ignoré : `.bezels/` (cadres Apple, licence), `.icons/`, `node_modules/`, `package-lock.json`. Ajoutés à l'étape 1 : `.raw/` et `export-devices/`.

Ajout de l'étape 2, calculé sur les vrais fichiers (iPad 0,66 Mo par image, Duo 0,72 Mo, capture 0,26 Mo) :

- exports : 7 x 0,66 + 8 x 0,72 = 10,4 Mo par langue, soit **52 Mo pour 5 langues** ;
- captures sources : environ 3,5 Mo par langue, soit **18 Mo** ;
- total : **environ 70 Mo**, par version gardée.

Conseil : versionner les captures sources (18 Mo) et pas les exports, qui se refont en une seconde par image. `export-devices/` est donc ignoré pour l'instant.

## 8. Durée de l'étape 2

Temps mesuré ici : environ 35 minutes au total (15 h 23 à 15 h 58) pour l'étape 1, compilations comprises.

- 18 min pour les captures des 5 positions, en une langue, avec les ratés.
- 6 min pour monter les 4 images, soit 1,5 min par image une fois les captures prêtes.
- 1 s d'export par image.

| Travail | Calcul | Durée |
|---|---|---|
| Préparer les simulateurs et compiler | comme ici | 15 min |
| Français, 11 images restantes | captures 10 min + 11 x 1,5 min | 27 min |
| 4 autres langues | 4 x (18 min de captures + 15 images x 0,5 min) | 100 min |
| 3 images iPhone à refaire, 5 langues | 15 captures x 1 min | 15 min |
| Relecture à taille réelle de 75 images | 75 x 0,3 min | 25 min |

**Total : environ 3 heures de travail d'agent**, sans compter les choix de Pierre ni la correction des défauts. La relecture humaine de l'allemand et de l'espagnol s'ajoute.

## Pas vérifié

- Rien n'a été essayé sur un appareil physique : tout vient du simulateur.
- La dictée affichée est simulée. Aucun son n'a été enregistré.
- Image iPad 3 : sur le simulateur iPad, les modes sont grisés (« Apple Intelligence télécharge encore son modèle »). Il faudra un simulateur où le modèle est prêt.
- Les tailles acceptées par App Store Connect sont celles de la demande. Rien n'y a été envoyé.
