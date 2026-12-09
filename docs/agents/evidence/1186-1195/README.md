# Evidence for #1195: Settings › Appearance (#1186, PR 4)

Branch `feature/1186-appearance-settings` at `974eb79f`, on develop `adba3c52`. Never merged: this branch only carries the evidence.

Simulators created for this run, iOS 26.5, slimmed (`simslim --keep com.apple.remindd`), status bar at 09:41, French: an iPhone 17 and an iPad Pro 11-inch (M5). On the iPad, Dictus runs in its iPhone compatibility window, as on develop. Captures resized to 874 px high (`sips -Z 874`); the pixel diffs were computed on the full-size captures.

## Files

| File | What |
|---|---|
| `swift-test.txt` | `cd DictusCore && swift test`: 4697 tests, 4 skipped, 0 failures |
| `build-debug.txt`, `build-release.txt` | `xcodebuild build`, scheme DictusApp, iOS Simulator, Debug and Release: `BUILD SUCCEEDED`, no warning in a file this PR touches |
| `pixel-diff.txt` | every comparison with develop, and develop against itself |
| `captures/` | the screens below |

## Switches off, and the App Store path: same pixels as develop

`pixel-diff.txt` has the numbers. In short:

- **Release builds** (a simulator Release build has no receipt, so `BuildChannel` reads App Store and the switches are hidden). Home, Settings (top and scrolled to « Clavier »), Experiments, light and dark: **0 px** outside the glass tab bar, with the switches never written and also with the Pro palette switch, the adjusted blue switch and violet all stored. One exception, 2 px at the corner of the glass back button on Experiments dark. Two installs of develop compared with each other differ by up to 669 px in the same glass areas, so this is the capture's noise, not the change.
- **Debug builds, switch off.** Home and Settings: 0 px outside the tab bar. Experiments: a Debug build is a test build, so it lists the new section at the end of the list; above it, 0 px light and 2 px dark (the back button's corner).

Captures: `iphone-rel-develop-*`, `iphone-rel-off-*`, `iphone-rel-on-*`, `iphone-dbg-develop-*`, `iphone-dbg-off-*`.

## Switch on, Dictus Pro active

| | iPhone | iPad |
|---|---|---|
| Experiments, the new section | `iphone-on-experiments-light` | |
| Appearance, blue (default) | `iphone-pro-appearance-blue-light` | |
| Appearance, violet | `iphone-pro-appearance-violet-light`, `-dark` | |
| Appearance, teal (Sarcelle) | `iphone-pro-appearance-teal-light`, `-dark` | `ipad-pro-appearance-teal-light`, `-dark` |
| Appearance, gold (Or) | `iphone-pro-appearance-gold-light`, `-dark` | |
| Appearance, graphite | | `ipad-pro-appearance-graphite-light`, `-dark` |
| Home follows | `iphone-pro-home-gold-light`, `-dark` | `ipad-pro-home-teal-light`, `-dark` |
| Settings follows (switches, links, the Appearance row) | `iphone-pro-settings-gold-light`, `-dark`, `iphone-pro-settings-mid-gold-light` | `ipad-pro-settings-teal-dark` |

The logo on Home stays blue (#1191). The « 10 min » picker in Settings stays system blue: it does so on develop too, the menu picker does not take the tab tint.

## Switch on, no Pro

`iphone-free-appearance-orchid-light`, `-dark`, `ipad-free-appearance-violet-light`, `-dark`: the « PRO » badge next to « Couleur d’accent », the preview in the tapped colour, the footer saying it is a preview. The App Group key kept the subscriber's earlier choice (`defaults read` gave `gold` after the orchid tap): nothing is written. `iphone-free-home-light`, `-dark`: the app stays blue.

## Pro ending while the app is open

`iphone-live-trial-on` (trial running, gold) then `iphone-live-trial-off` (« End the trial now », no relaunch): blue. Without the `MainTabView` line the app stayed gold until the next launch.
