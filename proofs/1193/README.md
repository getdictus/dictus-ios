# Proofs for #1193 (refs #1059)

The Sounds page (Settings → Keyboard → Sounds) on two simulators, both on the iOS 26.5 runtime with Xcode 27, slimmed with simslim:

- iPad Pro 13-inch (M5). DictusApp runs there in iPhone compatibility mode.
- iPhone 17.

"After" is a Debug build of `badda29c`, the PR head. Each bundle's `DictusBuildInfo.plist` says `GitCommitSHA = badda29c`. "Before" is the same tree with `SoundSettingsView.swift` taken from `origin/develop` (`adba3c52`). That was a temporary checkout of the file, built and then restored, and it was never committed.

| Device | Language | Capture | Footer under "Enable sounds" |
| --- | --- | --- | --- |
| iPad | fr | [ipad-sounds-fr.png](ipad-sounds-fr.png) | none |
| iPad | en | [ipad-sounds-en.png](ipad-sounds-en.png) | none |
| iPhone, before | fr | [iphone-sounds-fr-before.png](iphone-sounds-fr-before.png) | « Les sons respectent le bouton silencieux de l’iPhone. » |
| iPhone, after | fr | [iphone-sounds-fr-after.png](iphone-sounds-fr-after.png) | « Les sons respectent le bouton silencieux de l’iPhone. » |
| iPhone, before | en | [iphone-sounds-en-before.png](iphone-sounds-en-before.png) | "Sounds follow the iPhone silent switch." |
| iPhone, after | en | [iphone-sounds-en-after.png](iphone-sounds-en-after.png) | "Sounds follow the iPhone silent switch." |

The footer texts come from the accessibility tree (`axe describe-ui`) at the moment of each capture, not only from reading the images.

## iPhone before and after, pixel comparison

The comparison uses PIL `ImageChops.difference` and leaves out the status bar (top 180 px), where the clock differs:

- fr: 60 pixels differ, by at most 2/255 on any channel.
- en: 500 pixels differ, by at most 2/255 on any channel.

Every differing pixel sits on the edge of the tab bar's Liquid Glass selection pill, between y≈2244 and y≈2367 px. That edge is sampled live from what lies behind it. The page content, the footer included, is identical pixel for pixel.

## Not shown

A simulator has no Silent mode to toggle and plays no audible sound. Whether Silent mode cuts the sounds on a real device is not measured here. See the PR body for the reasoning and its source.
