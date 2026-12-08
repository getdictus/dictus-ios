# iPhone Duo before / after, 2026-12-08

Simulators: iPhone Duo (com.apple.CoreSimulator.SimDeviceType.iPhone-Duo), runtime iOS 27.2 (24B91016s, iOS-27-2-iPhone19-4), open (hinge at 180°).

- `Duo AVANT (develop)` 5ADE89C8-59D7-46C1-BBFA-83220BA7B61D: Debug, origin/develop 2419594e.
- `Duo APRÈS (build de test)` D183862E-DC28-41FA-A53D-EE95975B48CB: Debug, local branch test/batch-8pr-0812 2d6807c8 (develop + #1159, #1160, #1161, #1162, #1153, #1165, #1166; #1170 left out on a conflict).

Files:
- `apres-reglages-clavier-debug-interrupteurs-duo.png`: APRÈS, Réglages › Clavier › Debug, « Disposition iPhone Duo » and « Hauteurs iPhone Duo » on (App Group keys dictus.keyboard.duoKeyPlane / dictus.keyboard.duoGridHeights = YES; AXValue 1 on both).
- `apres-simctl-clavier-dictus-messages.png`: APRÈS, Messages, Dictus keyboard up (log: fullAccess=true, duoGridHeight posture=openUpright base=199.0).
- `avant-simctl-messages-sans-clavier.png`: AVANT, Messages; the keyboard could not be brought up (simulator touch input stopped reaching both devices).

No Mac screen capture: this session has no Screen Recording permission, screencapture returns the wallpaper only.
