# Proofs for #1305

Retire « Dictation stats on Home » and « Pro accent colors ».

Simulator iPhone 17, iOS 26.5, slimmed with simslim. **Release** build of `14f58ff5`. A simulator Release build has no receipt, so it reads as the **App Store** channel.

State written to the App Group before the first launch:
- `dictus.hasCompletedOnboarding = YES`
- a running trial, so Pro is active through the real entitlement rule: `dictus.proTrialStartedAt` (yesterday) and `dictus.proTrialEndsAt` (in 12 days)
- `dictus.accent.palette = lavender`
- `dictus.accent.proPaletteEnabled = NO`, the retired switch stored off
- `dictus.dictationTally`, nine made-up days

After the launch, `dictus.accent.proPaletteEnabled` no longer exists: `SharedKeys.clearRetiredKeys` removed it.

| File | Shows |
|---|---|
| `01-home-stats.png` | Accueil: « 7 derniers jours · 2 037 mots dictés · environ 22 min gagnées » on the App Store channel, with the Lavande accent although the retired switch was stored off. |
| `02-appearance-pro.png` | Réglages › Apparence with Pro: Lavande selected and applied to the preview, the mic pill and « Continuer », with no switch anywhere. |
| `03-settings-no-experiments.png` | Réglages: « Apparence » listed and no « Expériences » row (App Store channel). |
