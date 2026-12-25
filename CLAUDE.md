# CLAUDE.md — Dictus

## Projet

Dictus — iOS keyboard extension pour dictation vocale offline (WhisperKit).
Voir PRD.md pour les specs complètes et DEVELOPMENT.md pour le guide de développement.

## Stack

- Swift 5.9+ / SwiftUI
- WhisperKit (argmaxinc) via SPM
- FluidAudio (Parakeet STT) via SPM — DictusApp only
- App Group: group.solutions.pivi.dictus
- Minimum iOS: 17.0
- Design: iOS 26 Liquid Glass

## Targets Xcode

- **DictusApp** — App principale (onboarding, settings, model manager)
- **DictusKeyboard** — Keyboard Extension (clavier custom + dictation)
- **DictusCore** — Framework partagé (App Group, modèles, préférences)

## Conventions

- Nommage : camelCase pour variables/fonctions, PascalCase pour types/structs
- Un fichier = une responsabilité
- Pas de forceUnwrap (!) sauf cas justifié avec commentaire
- Commentaires en anglais dans le code
- UI strings : français (langue principale) + anglais

## Contraintes importantes

- DictusKeyboard : limite mémoire mesurée ~177 Mo (iPhone 15 Pro Max, PR #992 ; Hex 177 Mo sur iPhone 17 Pro). Elle varie selon l'iPhone : un gros ajout se mesure sur l'iPhone le plus ancien supporté. Ne plus citer ~50 Mo.
- Pas d'UIApplication.shared dans l'extension keyboard
- Toutes les données partagées passent par App Group
- RequestsOpenAccess = true dans Info.plist de l'extension (pour le micro)
- L'extension keyboard atteint l'app via `extensionContext`
- La contrainte de hauteur **déclarée** du clavier est une zone interdite (#166, et trois régressions depuis)

## Priorités

L'ordre du travail est le projet d'organisation [« Dictus 2.1 »](https://github.com/orgs/getdictus/projects/3). **Le lire avant de proposer du travail** (`gh project item-list 3 --owner getdictus --limit 200 --format json`) **et prendre le premier item `À faire`, dans l'ordre où la commande les sort** ; les colonnes `Status` vont `À faire` → `En cours` → `En review` → `Fait`, et un item `En cours` ou `En review` est déjà pris. Le tracker trie par qualité de rédaction, pas par importance — c'est le projet qui porte l'ordre. `docs/ROADMAP.md` ne garde que les milestones (2.1, 2.2, plus tard) et la liste « Settled — do not reopen ». `docs/RELEASE-PLAN.md` dit pourquoi les cycles sont ce qu'ils sont ; `docs/VERSIONING.md` dit comment les numéroter.

Les issues du milestone `Someday` sont hors de vue volontairement. Ne pas les remonter sans que Pierre le demande.

**`docs/ROADMAP.md` et `docs/RELEASE-PLAN.md` se committent directement sur `develop`.** Ce sont des fichiers de pilotage : ils ne compilent pas, ne cassent rien, et une PR sur eux n'a ni relecture indépendante utile ni test device — les deux seules choses qui valident une PR ici. Ils restent versionnés parce qu'un worktree ne voit que ce qui est dans git, et que ce fichier pointe dessus.

`develop` est protégé (PR requise, status checks requis) et le compte de Pierre a le droit de contournement, donc le push passe en affichant `Bypassed rule violations`. **C'est délibéré pour ces deux fichiers et pour eux seuls** : faire tourner le build iOS et la suite de tests `DictusCore` sur une modification de markdown coûte des minutes pour zéro information — aucun de ces fichiers n'est compilé, et aucun test ne les lit. Tout le reste, y compris la moindre ligne de Swift, passe par une PR.

## Git et releases

- Le travail part de `develop`, les PR ciblent `develop`. `main` est ce qui est sur l'App Store.
- `Closes #N` **n'auto-ferme pas** sur un merge dans `develop` : écrire `refs #N` et fermer l'issue à la main.
- Merge, jamais squash.
- Les trois targets partagent un numéro de version et de build. Ne jamais les bumper hors d'une coupe TestFlight (`scripts/cut-testflight.sh`).
- Une PR n'est pas validée par une CI verte : elle passe par une relecture indépendante et un test sur device avant merge.
- Après le merge (ou la fermeture) d'une PR, et avant de créer un nouveau worktree : `scripts/prune-worktrees.sh` liste ce qu'il retirerait, `--apply` le fait, `--apply <chemin>` vise un seul worktree. Il supprime le worktree, son `build/DerivedData`, les DerivedData Xcode qui pointent dedans et le simulateur qui porte **exactement le nom de la branche**, ce qui exécute la suppression au merge exigée pour les simulateurs de PR. Il garde, en disant pourquoi, le checkout principal, `device`, toute branche sans PR ou dont une PR est ouverte, et tout worktree avec un changement non commité ou un commit non poussé. Relancer ne fait rien de plus.

## Build, test, lint

- Trois targets à construire : `DictusApp`, `DictusKeyboard`, `DictusCore`.
- Tests : `cd DictusCore && swift test`. C'est la seule suite du dépôt et elle tourne sur le Mac, sans simulateur. Depuis #301 la destination iOS Simulator passe elle aussi, mais elle exécute exactement les mêmes tests — aucun n'est réservé à iOS — en payant le boot du simulateur. Il n'y a donc jamais de raison de la préférer.
- Un worktree neuf — comme tout "Reset Package Caches" — résout les packages de zéro : `xcodebuild -resolvePackageDependencies -project Dictus.xcodeproj -scheme DictusApp -derivedDataPath build/DerivedData`, puis le build. Aucune étape de patch : depuis FluidAudio 0.15.7 (#558) le paquet compile tel quel sous Xcode 26.4.1 / Swift 6.3.
- Un checkout qui a déjà résolu FluidAudio 0.12.x échoue à la résolution sur 0.15.7 (`Disabled default traits … on package 'fluidaudio' (FluidAudio) that declares no traits`, mesuré sur le worktree `device` le 2026-09-14) : la clé `traits = ()` du pbxproj (#558) ne s'applique pas à l'ancien checkout. Supprimer `SourcePackages` sous le `-derivedDataPath` du build (ou « Reset Package Caches » dans Xcode), puis résoudre à nouveau. Le build demande Xcode 26.4.1 ou plus récent : Xcode 26.3 ignore cette clé, et le link x86_64 du simulateur échoue.
- Several agents share this Mac: run every heavy command (`xcodebuild`, `swift test`, `cargo`, the smoke test) through `scripts/heavy.sh -- <command>`, from any checkout. It waits for its turn, says who holds the lock, and returns the command's exit code, or 75 if its turn did not come within `HEAVY_WAIT_SECS` (1800 by default; the command was not started). Do not write a `pgrep` or `mkdir` waiting loop around it. If you already hold `/tmp/swipe-xcode.lock` by hand, set `HEAVY_LEGACY_LOCK_DIR=` (empty) or it waits for you.
- Lint : `swiftlint lint --strict`. Pas de baseline ni de fichier d'exemptions (la baseline a été supprimée en #146), donc toute violation introduite se corrige ou porte un `swiftlint:disable` avec sa raison écrite.
- Xcode régénère `Localizable.xcstrings` au build (état d'extraction `stale`, newline finale perdue). C'est du bruit de build : le jeter, jamais le committer.

### Device builds

Notes for the global `ios-build` skill (Pivii/skills) when it puts Dictus on Pierre's iPhone.

- Scheme: `DictusApp`.
- Build from the dedicated worktree `/Users/pierreviviere/dev/dictus-wt/device`, never the main clone (a checkout there has been seen moving back under an agent seconds later, which stamps the wrong sha). Derived data: `/Users/pierreviviere/dev/dictus-wt/device/build/DerivedData`. Check out the commit detached, by sha.
- Fresh worktree only, resolve packages first:

  ```bash
  cd /Users/pierreviviere/dev/dictus-wt/device
  xcodebuild -resolvePackageDependencies -project Dictus.xcodeproj -scheme DictusApp \
    -derivedDataPath build/DerivedData
  ```

- Before installing, both bundles must print the sha you checked out. A different sha, or a missing file: stop, do not install.

  ```bash
  APP=build/DerivedData/Build/Products/Debug-iphoneos/DictusApp.app
  plutil -p "$APP/DictusBuildInfo.plist"
  plutil -p "$APP/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist"
  ```

- Installing over a build signed by the same team normally keeps the app data (observed 2026-10-22, `devicectl` install over a Debug build). Uninstalling, or installing over a TestFlight or App Store build (different signature), wipes it.

### Rester headless

Pierre travaille sur cette machine : toute fenêtre qui s'ouvre lui vole le focus.

- `xcrun simctl boot <udid>` est headless, donc autorisé.
- La suite de tests n'a besoin d'aucun simulateur (`cd DictusCore && swift test`). Seuls les builds d'app en demandent un.
- Ne jamais mettre une fenêtre Simulator au premier plan : `open -a Simulator` est interdit. `open -g -a Simulator` ne l'est pas, et sous Xcode 26 il est requis pour piloter l'UI (`axe` ne peut taper que si Simulator.app est attaché au device booté). Mesuré : `-g` ne change pas l'app au premier plan. Sous Xcode 27, installé ici (mesuré le 2026-10-14), il n'y a plus de Simulator.app et `axe` fonctionne sans.
- Un agent ne peut pas valider sur device physique : ce qui l'exige part dans la liste de validation manuelle, avec les étapes exactes.
- Le simulateur se pilote au tap, au clavier et par l'arbre d'accessibilité avec `axe`. Le clavier Dictus **s'y affiche**, y prend le Full Access et y déclenche toute la chaîne clavier → app. On l'atteint en **appuyant longuement** sur le globe puis en le choisissant dans le menu : un tap simple fait défiler les claviers et saute les claviers tiers. La recette complète est dans `docs/agents/simulator.md`, qui fait autorité sur ce que le simulateur sait faire.
- Pour vérifier qu'un changement de DictusApp, DictusKeyboard, de l'onboarding ou du passage par l'App Group n'a pas cassé la chaîne app → clavier : `scripts/simulator-smoke-test.sh` (headless, ~2 min, `SMOKE PASS` ou `SMOKE FAIL step N`). Il ne remplace pas le test sur device : voir `docs/agents/simulator-smoke-test.md`.
- Tout simulateur se lance allégé avec simslim (`brew install mobai-app/tap/simslim`) : `simslim on <udid> --keep com.apple.remindd`, avant le premier build. L'allègement vit dans les overrides launchd du device : il est **par simulateur**, survit au reboot et à `simctl erase`, et il n'existe pas de réglage global (seul `simslim watch`, qui doit tourner en continu, allège chaque device qui boote). Mesuré le 2026-10-19 (iOS 26.5, iPhone 17, Dictus installé, au repos) : 3,01 Go et 205 processus en normal, 850 Mo et 64 en allégé. En allégé, le clavier Dictus s'affiche, tape, prend l'Accès complet et lance la chaîne micro comme en normal, et le smoke test passe. `--keep com.apple.remindd` sert seulement à Rappels, que la catégorie `pim` casse (aucune liste, bouton « + » grisé) ; Safari et Dictus n'ont besoin d'aucune exception. Non mesuré : un test de Live Activity demande `--except widgets`, un test StoreKit ou push `--except store`. `simslim off <udid>` rend le device d'origine.
- Un simulateur créé pour une PR se supprime au merge de cette PR : `xcrun simctl delete <udid>`. Le device du smoke test (`Dictus Smoke`) est permanent et fait exception ; le script le recrée en version d'origine s'il manque, il faut donc l'alléger une fois après sa création.

## Contexte utilisateur

- Pierre est débutant en Swift/SwiftUI — expliquer les concepts clés au fur et à mesure
- Toujours expliquer le "pourquoi" derrière les choix d'architecture iOS
- Signaler les patterns Swift importants quand ils sont utilisés pour la première fois

## Brand & Design

Le brand kit complet est dans `assets/brand/dictus-brand-kit.html`.
Il contient les SVG du logo, tous les codes couleur et les gradients.

Quand tu as besoin de générer des assets visuels :

1. Lire le HTML pour extraire les valeurs exactes
2. Générer les fichiers SVG dans `assets/brand/`
3. Générer les PNG iOS dans `Dictus/Assets.xcassets/AppIcon.appiconset/`

### Couleurs principales (résumé rapide)

- Background : #0A1628
- Accent : #3D7EFF
- Accent highlight : #6BA3FF
- Surface : #161C2C
- Recording : #EF4444
- Success : #22C55E

### Logo

3 barres verticales asymétriques (hauteurs : 18pt / 42pt / 27pt)
Barre centrale = dégradé #6BA3FF → #2563EB
Barres latérales = blanc à 45% et 65% d'opacité
Fond icône = dégradé #0D2040 → #071020 à 135°
Largeur des barres = 9/42 de la plus haute, écart = 7,5/42, bouts en capsule (rayon = largeur / 2, jamais une valeur fixe en points). Source : `assets/brand/appicon-dark.svg`, code : `DictusLogoGeometry` (#636)

## Agent skills

### Issue tracker

Issues and PRDs live as GitHub issues in `getdictus/dictus-ios`, managed via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default canonical labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context — `CONTEXT.md` + `docs/adr/` at the repo root (created lazily by `/domain-modeling`). See `docs/agents/domain.md`.

### Waiting

A build, a test run or a CI run goes in the background, and you work on something else meanwhile. Never wait in a foreground `sleep` loop, nor with `gh run watch` or `gh pr checks --watch`. Run `scripts/wait-for.sh` in the background instead: it waits for a log line, the end of a process, a booted simulator or a CI run, returns when it happens, and always has a time limit. Read only its last line and exit code; the usage is at the top of the file. For CI, one wait at a time, on the run id: the GitHub quota is shared by every agent.

### Headless simulator

Boot, build, install, launch, capture, and what a simulator cannot show. See `docs/agents/simulator.md`.

**Smoke test:** `scripts/simulator-smoke-test.sh` runs the app → keyboard → app path headlessly in about two minutes and ends with `SMOKE PASS` or `SMOKE FAIL step N`. Run it while verifying any change to DictusApp, DictusKeyboard, onboarding or the App Group hand-off, and before a TestFlight cut. A pass is not a device validation. See `docs/agents/simulator-smoke-test.md`.

### Verification and device tests

- **`verify-dictus-ios`** (`.claude/skills/verify-dictus-ios/`): use it when a change to DictusApp or DictusKeyboard has to be seen working in the real app rather than in `swift test`, when a feature of its map (`.claude/skills/verify-dictus-ios/features/README.md`) must be exercised, or when screens need re-capturing.
- **Keep the map current (mandatory):** a PR that adds or changes a screen or a feature updates `.claude/skills/verify-dictus-ios/features/` and its `screens.md` in the same PR (stable ID, capture). See the skill's "Keeping the map current".
- **Follow the physical test shortlist (mandatory):** a PR that changes a behavior or a screen classified "iPhone" by the skill carries the `needs-physical-test` label and goes through the `batch-device-test` skill (until that skill exists, its steps by hand, as the skill describes). See the skill's "Physical test shortlist".
- **pstack** (https://github.com/cursor/plugins/tree/main/pstack) is the reference toolkit for agent workflows, including `/maintain-verification-skill` for the map. It is enabled for this repo through `.claude/settings.json`; Claude Code asks you to trust the `cursor-plugins` marketplace on first use.

### Releasing

`testflight-build` cuts a version, uploads it and distributes it to a tester group. **`appstore-promote` is user-invoked and has no model-facing description on purpose** — merging into `main` and submitting to Apple's review queue are Pierre's to start, never something an agent reaches by interpreting a sentence. Pierre types it himself.

"Publier au public" means the `Public Beta` **TestFlight** group, not the App Store. If a request is ambiguous between the two, ask.
