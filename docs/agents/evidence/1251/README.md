# Proofs for #1251 (Move Cohere Nano to the model library, #1247)

Simulator iPhone 17, iOS 26.5, Debug builds. Not for merge.

Migration path, one device:

1. `1-develop-switch-on-cohere-available.png`: `develop` `cc1ae906`, launched with `-DictusDebugCohereNano YES`. Cohere Nano offered.
2. `2-develop-cohere-downloaded-selected.png`: Cohere Nano downloaded (529 MB) and selected, ready.
3. `3-branch-after-update-home-active-cohere.png`: this branch (`fc3c46ee`) installed over it. Home: « Modèle actif : Cohere Nano », ready.
4. `4-branch-after-update-models-downloaded.png`: Models: Cohere Nano under « Téléchargés », selected.
5. `5-branch-experiments-top.png`, `6-branch-experiments-bottom-no-cohere-switch.png`: the Experiments page, no Cohere switch (« Nombres en chiffres » then « Couleurs d'accent Pro »).

`migration-log-excerpt.log`: App Group log lines of that device. After the update (`08:53:15 appLaunched`), the model loads from disk (`download=false`), warms and reaches `ready`; no `modelDownloadStarted` follows.

Fresh device, this branch, switch never set:

7. `7-branch-fresh-device-cohere-available.png`: Cohere Nano listed under « Disponibles », ~529 Mo.
8. `8-branch-fresh-device-engine-paragraphs.png`: the Cohere engine paragraph at the foot of Models.
