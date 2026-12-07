# #783 iPad app audit: captures

Proof-only branch, never merged. Audit: `docs/ipad/783-ipad-audit.md` (PR "docs: iPad app audit and plan (#783)").

- Build: `develop` at `c86b9b1a`, Debug, iOS 27.2 simulator runtime, Xcode 27.2.
- Devices: `mini/` = iPad mini (A20 Pro), `pro13/` = iPad Pro 13-inch (M5). Both slimmed with simslim.
- Seed: App Group plist `dictus.hasCompletedOnboarding=YES`, `dictus.debugProEntitlementForced=YES`, `dictus.downloadedModels=["openai_whisper-small_216MB"]` + `dictus.activeModel` (no model files: the cards render, nothing transcribes), 6 hand-written records in `transcription_history.json`; then the real 14-day trial started from its announcement (« Commencer mon essai gratuit »).
- `onb-01..03` are the three welcome carousel pages, `onb-04` step 1 (language). Further steps start a 483 MB download and were not taken.
- `*-landscape.png` are rotated upright from the framebuffer (landscape left).
- `split-*`: iPadOS 26 tiling with Safari (« À gauche et à droite », then the divider dragged to 1/3). `stage-manager-*`: Stage Manager on, window zoomed (large) and resized by its grabber (small). Pro 13 only.
- `ref-*`: Apple's own Settings, for comparison (sidebar layout) and the Stage Manager switch.
- Downscaled to half resolution to keep the branch small.
