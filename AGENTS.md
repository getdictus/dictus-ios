# AGENTS.md — Dictus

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

## Priorités

L'ordre du travail est le projet d'organisation [« Dictus 2.1 »](https://github.com/orgs/getdictus/projects/3), pas `docs/ROADMAP.md`. Avant de proposer du travail : `gh project item-list 3 --owner getdictus --limit 200 --format json`, puis prendre le premier item `À faire`, dans l'ordre où la commande les sort. Les colonnes `Status` vont `À faire` → `En cours` → `En review` → `Fait` ; un item `En cours` ou `En review` est déjà pris. `docs/ROADMAP.md` ne garde que les milestones et la liste « Settled — do not reopen ».

Les issues du milestone `Someday` sont hors de vue volontairement. Ne pas les remonter sans que Pierre le demande.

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
