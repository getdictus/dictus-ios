# #1246: "Ogg Audio" type description localized (#746)

Simulator proof, not for merge. iPhone 17, iOS 26.5 (slimmed), French (`AppleLanguages = (fr)`), Debug simulator build of `ff457585`, 2026-12-14.

| Capture | What it shows |
| --- | --- |
| `fr-files-get-info.png` | Files > Sur mon iPhone > `message-vocal.ogg` > Lire les informations: `Type: Audio Ogg` |
| `built-infoplist-strings.txt` | `plutil -p` of the built app's `{en,fr,de,es}.lproj/InfoPlist.strings`: `"Ogg Audio" => "Audio Ogg"` in French |
| `fr-files-get-info-marked-build.png` | Same screen after installing a throwaway build whose French value was `Audio Ogg (Dictus)`: Files still shows `Audio Ogg` |
| `system-mobilecoretypes.txt` | iOS 26.5 declares `org.xiph.ogg-audio` itself, and localizes it the same way, with the description value as key |

**Caveat: on iOS 26.5 the label Files shows does not come from Dictus.** iOS 26.5 imports `org.xiph.ogg-audio` itself in `MobileCoreTypes.bundle` (`UTImportedTypeDeclarations`, description `Ogg Audio`, French `Audio Ogg`). To tell the two sources apart, a throwaway build carried the French value `Audio Ogg (Dictus)` (not committed). With it installed and Files relaunched, Get Info still read `Type, Audio Ogg`. So iOS uses its own declaration and Dictus's description is not shown on this runtime. The `InfoPlist.strings` output proves the app now carries the translation. Whether any iOS version shows Dictus's own declaration (one without the system import, the app supports iOS 17) was not measured: no older runtime is installed here.
