# Bilingual autocorrect, iOS reference for Android parity (#433)

Evidence only. Not merged, no PR.

- **develop**: `48acfa2ce76cbdfee88d812213862f1196d20ff5`
- **Device**: iPhone 17 simulator, iOS 26.5, device language French.
- **Build**: Debug, because the decision log does not exist in Release. The seven corrections that Release forces on were at their defaults, which are on, so the correction path is Release's.
- **Settings** (App Group): `dictus.language = fr` (AZERTY), `dictus.keyboard.bilingualAutocorrect = YES`, `dictus.keyboard.partnerLanguage = en`, `dictus.autocorrectDebugLogging = YES` (log only).
- **Typed**, key by key on the Dictus keyboard, in a text area in Safari: `see you this adternoon`, then Space. The capital S is automatic.
- **Result**: corrected. The field reads `See you this afternoon `.

![Result](bilingual-autocorrect-afternoon.png)

## Log

```
TJ SWITCHES spatial=on adaptive=off bilingual=on source=appGroup
TJ WORD #4 typed="adternoon" prev="this" final="afternoon" outcome=autocorrected by=space branch=trie bar=corrections["adternoon","afternoon","afternoons"] previews=15
TJ WHY #4 AUTOCORRECT branch=trie orig="adternoon" corr="afternoon" prev="this"
```

`branch=trie` with no `bilingual.<rule>` line means the active language's own correction stood. After `see you this` the language window is English, so the English dictionary corrected the word, on the French keyboard.

## Limits

- Full Access is not granted, so the bar shows « Accès complet requis » instead of suggestions. The Settings keyboard page renders blank in this simulator runtime (same as the #1144 evidence). The correction does not depend on it.
- The sentence was typed twice on the same install, with the same result. The capture and log are from the second run.
