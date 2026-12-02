# Proofs for #1082 (and #1018)

## 2026-12-02: adaptive touch on every build, off by default, with a learning status line

Release-configuration build of feature/1081-adaptive-status at **95306f59** (the app and the
keyboard's `DictusBuildInfo.plist` both name it), on an iOS 27.2 simulator (iPhone 17 Pro,
French, slimmed, fresh install, onboarding flag set in the App Group). Navigation by tap with
AXe v2.2.0 (`settings.keyboard` → `settings.keyboard.experiments` →
`settings.keyboard.experiments.adaptiveTouch`).

| File | What it shows |
|---|---|
| `1082-release-keyboard-row-fr.png` | Réglages › Clavier: the « Expériences » row in a Release build, footer « Fonctions du clavier encore en test, désactivées par défaut. » (no more « Uniquement dans les versions de test ») |
| `1082-release-experiments-off-fr.png` | Expériences on a fresh install: « Toucher adaptatif » OFF (the default), no status line |
| `1082-release-experiments-on-fr.png` | After one tap: the switch ON (`dictus.keyboard.adaptiveTouch` = 1 in the App Group), and the line « Apprentissage : 0/400 appuis, 0/3 sessions. » |

The simulator classes as a test build, so it cannot show the App Store channel itself. That
channel is covered by DictusCore tests: `KeyboardFeatureSettingsTests`,
`KeyboardExperimentsPageTests`, `AdaptiveTouchRuntimeTests.testTheAppStoreChannelFollowsAStoredTrue`,
and `AdaptiveTouchStatusTests.testTheRuntimeLineInAReleaseBuild` (Release configuration on the
`.appStore` channel: the runtime learns and the line reports it). The « Actif » state needs 400
real taps over 3 sessions, so it is left to the device test.
