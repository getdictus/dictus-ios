# Sounds and haptics

- **ID:** `feedback.sounds-haptics`
- **Tier:** Gratuit (Free)
- **Targets:** DictusApp + DictusKeyboard
- **Screens:** `app.settings.sounds` — see [screens.md](screens.md)

## Sub-features

- `sounds.toggle`: « Activer les sons ».
- `sounds.volume`: Volume.
- `sounds.per-event`: A sound per event: Début, Fin, Annuler.
- `haptics.toggle`: « Retour haptique » on key presses.
- `sounds.key-click`: The key click. It has no Dictus setting: it follows iOS Réglages › Sons et vibrations › Retours du clavier › Son, and the silent switch (#1140). Every key gives the same system click, delete and modifier keys included.

## How to get to it (user POV)

1. Dictus → Réglages → Sons.
2. Turn sounds on, pick a sound for each event.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages
axe swipe --start-x 201 --start-y 700 --end-x 201 --end-y 350 --duration 0.4 --udid <udid>
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label Sons
axe tap --label "Activer les sons" --element-type CheckBox --wait-timeout 5 --udid <udid>
```

The toggle flips only when its switch is touched. `drive.sh tap-label` taps the row's title, which does nothing on a SwiftUI toggle row; `axe tap --label … --element-type CheckBox` taps the switch (its activation point) with a physical touch, and `--wait-timeout` lets the Sons screen finish pushing first.

## Gotchas

- **Not drivable in the simulator:** hearing a sound or feeling a haptic. Only the preference change can be shown.
- **The key click goes through `UIDevice.playInputClick()` only** (`KeySound.play()`, `DictusKeyboard/KeyboardMetrics.swift`), never `AudioServicesPlaySystemSound`, which ignores the iOS Keyboard Feedback › Sound switch (#1140, the bug from v1.1 to v2.0.3). `KeyClickCallSiteTests` in DictusCore pins that, and pins the `KeyboardInputView` (`UIInputViewAudioFeedback`) that makes the click audible. Whether the switch silences it is an iPhone check (Physical test shortlist, Haptics and sounds). The recording sounds (`sounds.toggle`) are a separate thing and do not affect key clicks.
