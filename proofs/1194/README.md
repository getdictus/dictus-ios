# Proofs for PR #1194 (refs #1058)

Not for merge. Simulator captures of the polish notice under « Polish transcription » in Settings, shown when Apple Intelligence is not supported on the device.

- Runtime: iOS 26.5. Devices: iPad (A16), which Apple does not list for Apple Intelligence, and iPhone 17.
- Build: Debug, `xcodebuild build -scheme DictusApp -configuration Debug -destination 'generic/platform=iOS Simulator'`. `DictusBuildInfo.plist` of the "after" build: `GitCommitSHA = 68487c01`.
- The notice is forced with the Debug switch « Simulate no Apple Intelligence » (App Group key `dictus.debugAppleIntelligenceUnsupported = YES`), which the PR wires to the polish footer. Language set per launch with `-AppleLanguages (fr-FR)` / `(en-US)`.

| File | Device | Build | Language |
| --- | --- | --- | --- |
| `ipad-fr.png` | iPad (A16) | PR head `68487c01` | fr |
| `ipad-en.png` | iPad (A16) | PR head `68487c01` | en |
| `iphone-after-fr.png` | iPhone 17 | PR head `68487c01` | fr |
| `iphone-after-en.png` | iPhone 17 | PR head `68487c01` | en |
| `iphone-before-fr.png` | iPhone 17 | `68487c01` minus the iPad branch (= develop + the Debug switch wiring), local, not committed | fr |
| `iphone-before-en.png` | iPhone 17 | same | en |

## iPhone before and after

Compared pixel by pixel (Pillow `ImageChops.difference`):

- fr: the only differing box is (157, 79)–(289, 117), the status bar clock.
- en: the only differing box is (782, 2543)–(925, 2547), a 4-pixel band on the edge of the tab bar's glass, far from the notice.

The notice and the rest of the screen are identical in both languages.
