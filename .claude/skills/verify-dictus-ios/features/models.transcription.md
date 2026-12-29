# Transcription models

- **ID:** `models.transcription`
- **Tier:** Gratuit (Free)
- **Targets:** DictusApp + DictusCore
- **Screens:** `app.models`, `app.models.languages`, `app.models.loading`, `app.models.loading.failed`, `app.models.ipad-grid` and `app.models.compare` (iPad, not captured) — see [screens.md](screens.md)

## Sub-features

- `models.catalogue`: Downloaded and available models, each with size, precision and speed.
- `models.recommended`: One model is marked « Recommandé » for the device.
- `models.download`: Tap an available model to download it.
- `models.select`: Tap a downloaded model to make it the active one.
- `models.delete`: Delete a downloaded model (« Model options »).
- `models.retry`: Retry a failed download, or delete a partial one.
- `models.languages`: ⓘ shows the languages a model supports.
- `models.preparation`: A full-screen overlay while a model is prepared for on-device acceleration. Raised by a mic tap (the keyboard's or Home's), it starts the load itself when none is running, once whatever the entry, and stays with the reason and « Fermer » when the load or the download fails (#1409). Once a model's engine is loaded, a mic tap dictates and no longer raises it, even when the warm inference failed (#1421; log: `WarmInference … action=failed`, then, the first time in this install, `ModelWarmth … action=recorded details=warmInferenceSucceeded=false`).
- `models.ipad-grid` (#1179, #1227, #1346, #1348): on an iPad in a regular-width window the model cards sit in an adaptive grid (`ModelGridLayout`: cards of 300 pt or more, content capped at 1100 pt, two or three columns depending on the window, one at the accessibility text sizes). Two sections: « Sur cet iPad » (downloaded models, then Apple), then « Disponibles ». Badges that do not fit beside a model's name go under it. There is no swipe to delete there, the card's « … » menu carries the same delete and confirmation. `AdaptiveLayout.isWide` alone decides. Everywhere else (every iPhone, the iPad compatibility window, a compact window) it is today's list, swipe to delete included.
- `models.compare` (#1348): on the iPad grid only, the toolbar button « Comparer les modèles » (`models.compare`) opens a sheet with every listed model's description, precision, speed and size one under the other, in the grid's order, then the five engine paragraphs. Apple's row sits between the downloaded and the available models, with no gauge (Dictus has no score for it), « Aucun téléchargement dans Dictus » and, when greyed in the grid, the same reason. Read only. VoiceOver reads each gauge as « Précision, 4 sur 5 ». It stays open when the window narrows, and closes by itself when the preparation screen or an error alert has to show. The list (iPhone, compact window) has no button and keeps the paragraphs at its foot.
- `models.device-gating`: Models too heavy for the device are refused (memory, chip). On a pre-A14 iPhone or iPad Parakeet v3 is the only selectable model and the recommended one; every other row, Tiny and Base included, reads « Non compatible avec cet iPhone/iPad » (#963).

On iPad, use ⌘2 and check `app.card-hover` on model cards in the list (compact window) and the grid. Hovering must leave selection and downloads unchanged. Click ⓘ and check the languages sheet still opens.

## How to get to it (user POV)

1. Open Dictus, tab Modèles.
2. Tap a model to download it; tap ⓘ to see its languages.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Modèles
# Every card's ⓘ carries the label « Langues prises en charge » and the SF Symbol name
# `info.circle` as identifier, so neither tap-label nor tap-id can pick one. Tap the ⓘ that
# shares its top edge with the Small (quantifié) card (it is not the first ⓘ on screen):
xy=$(.claude/skills/verify-dictus-ios/scripts/drive.sh tree | python3 -c '
import json, sys
nodes = []
def walk(n): nodes.append(n); [walk(c) for c in n.get("children") or []]
for r in json.load(sys.stdin): walk(r)
card = next(n["frame"] for n in nodes if (n.get("AXLabel") or "").startswith("Small (quantifié),"))
f = next(n["frame"] for n in nodes if n.get("AXUniqueId") == "info.circle" and abs(n["frame"]["y"] - card["y"]) < 1)
print(round(f["x"] + f["width"] / 2), round(f["y"] + f["height"] / 2))')
axe tap -x "${xy% *}" -y "${xy#* }" --udid <udid>
.claude/skills/verify-dictus-ios/scripts/evidence.sh models-languages             # sheet titled « Small (quantifié) »
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label OK
```

Card labels are the whole card, e.g. `Parakeet v3, PK, Recommandé, Rapide et précis (NVIDIA), Précision, Vitesse, ~483 Mo`.

The smallest model that downloads and transcribes is **Small (quantifié)**, `openai_whisper-small_216MB`, ~217 Mo. Download it the way a user does (only when the task needs a model):

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Modèles
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Small (quantifié)"    # the title; the whole-card label does not match
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log '<APP> modelLoadStateChanged from=loading to=ready' 300
```

`app.models.loading` (« On prépare votre modèle ») covers the screen until the model is ready. Measured on 2026-10-20: `modelDownloadStarted size=217MB` → `modelDownloadCompleted` 14 s, `modelCompilationCompleted duration=7658ms`, ready 24 s after the tap.

The failed preparation (`app.models.loading.failed`, #1409) needs no download and no microphone: a model recorded as downloaded, with no file on disk. Run in the same shell as the `READY` line:

```bash
. <run dir from the READY line>/run.env
P="$GROUP_DIR/Library/Preferences/group.solutions.pivi.dictus.plist"
xcrun simctl terminate "$UDID" com.pivi.dictus
xcrun simctl spawn "$UDID" defaults write "$P" dictus.modelReady -bool YES
xcrun simctl spawn "$UDID" defaults write "$P" dictus.activeModel -string openai_whisper-small
xcrun simctl spawn "$UDID" defaults write "$P" dictus.downloadedModels -data 5b226f70656e61695f776869737065722d736d616c6c225d   # ["openai_whisper-small"]
.claude/skills/verify-dictus-ios/scripts/drive.sh relaunch
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id home.newDictation
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-id modelPreparation.failure
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id modelPreparation.close
```

One tap logs one `modelLoadStateChanged from=idle to=loading reason=selectModel-proactive`. For the keyboard's entries, tap the Dictus keyboard's mic in a text field of Dictus itself (Dictus Pro → Vocabulaire → Ajouter un terme).

On an iPad in a regular-width window, the comparison sheet:

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Modèles
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id models.compare
.claude/skills/verify-dictus-ios/scripts/evidence.sh models-compare   # « Comparer les modèles »; scroll to « Moteurs » for the five paragraphs
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label OK
```

## Gotchas

- **Seeding installed models without files (#1348):** `dictus.downloadedModels` (JSON array, as data) and `dictus.activeModel` in the App Group plist accept Whisper identifiers. A Parakeet identifier listed without its files starts its real download (483 MB) at launch. With `dictus.parakeetOffer` = `declined` and `dictus.handoffModel` = `parakeet-tdt-0.6b-v3` as well, the Models tab shows that download on the card, without the full-screen preparation.
- **`models.ipad-grid` requires a regular-width iPad window.** Run the universal build on an iPad simulator; no switch is needed since #1346. Not captured in `docs/agents/screens/` (iPhone 17 captures); the iPad captures (portrait, landscape, a Split View half, a compact window, the switch off, every card action in the grid) are on `proofs/1227`, `docs/agents/evidence/1179-1227/` (taken before #1346); the current root is on the `proofs/` branch named in the PR of #1346, `docs/agents/evidence/1346/`; the 300 pt grid and the comparison sheet are on the `proofs/` branch named in the PR of #1348, `docs/agents/evidence/1348/`.

- A download is real network traffic (217 MB to 1.5 GB). Do it only when the task needs a model.
- **Not drivable in the simulator:** the `>= 6 GB` Turbo gate and `insufficientMemory` (the simulator reports the Mac's RAM), compile times and Neural Engine behaviour (Mac silicon), the Core ML cache surviving an install.
- Identifier-based gating (A12/A13, and Turbo on A14 since #660) does render on a device created with that device type (`docs/agents/simulator.md` §1). Measured 2026-10-24: on `iPhone-12-Pro` (`model=iPhone13,3 ramGB=24`) the Turbo card reads « Non compatible avec cet iPhone »; on `iPhone-13-Pro` (`iPhone14,2`) it is enabled. Measured again 2026-11-06 on `iPhone-12` (`iPhone13,2`) with #804 reduced to the picker gate (`8107ac84`): same refusal, and a tap on the greyed card opens its languages sheet and logs no download (captures in `docs/agents/evidence/660/` on #804's branch).
- Pre-A14 migration (#963): an installed Tiny or Base is greyed in the Downloaded section too, unless it is the active model, which stays usable until Parakeet is downloaded and becomes active by itself; a greyed installed model stays deletable from its « … » menu. Captured on `iPad-Pro--11-inch-` (`iPad8,1`) with `dictus.downloadedModels` and `dictus.activeModel` written into the App Group plist: `docs/agents/evidence/963/`. Parakeet runs on the CPU there; its load and speed are device-only.
- An A14 user who already has Turbo installed keeps it (#660 blocks new downloads only, no migration): the Downloaded section builds its cards without an incompatibility reason, so an installed Turbo stays enabled, selectable and deletable there, and nothing switches or deletes it. Only the Available card is greyed. The Downloaded half is not drivable on an A14 simulator: the gate refuses the download that would put Turbo's files there. It is read from the code (`ModelManagerView`, Downloaded section), not measured.
