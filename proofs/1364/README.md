# Captures for #1364 (refs #1352): iPad onboarding in a card

iOS 26.5 simulators, French. File names: `<device>-<step>-<orientation>-<appearance>.png`.

- `before/`: `develop` at a9860871.
- `after/`: iPad captures at da9ebf52. On `pro13-firstDictation-*` iOS shows its own keyboard tip over the keys. iPhone captures at b59eb815: later commits changed only the Return key and the preparation step in the split card.
- `checks/`: Dictus keyboard on the first dictation while the iPad turns, a narrow window, accessibility text size, the Full Access sheet, Return on the popup.
- `checks/mini-welcome-*`: the intro after the review of da9ebf52. `*-largest-text-before` is da9ebf52, everything else has the fix of 10e67f6f and c6406dba. `*-after-scrolled` is the same page with its caption scrolled. `mini-welcome-landscape-light` and `mini-welcome-portrait-light` are at the default text size.
