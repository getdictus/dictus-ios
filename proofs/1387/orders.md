# Apple's iPad accent menus: full order, key by key (#1387)

iPadOS 26.5 (23F77) simulators, 2026-12-25, docked keyboard: iPad mini (A17 Pro), iPad Air 11" (M4), iPad Pro 13" (M5). Apple's keyboard only, no Dictus.

- **Rows** are read left to right. `//` separates the second row up from the third. **Bold** is the option selected when the menu opens.
- **Typed** is the text written by lifting in place, the same on every try counted in **tries**.
- **Read by**: `tree + capture` is the accessibility tree during the hold, checked by eye on the capture; `capture` is the eye alone.
- `German QWERTY` and `Spanish QWERTY without ñ` are Apple's `sw=QWERTY` on the mini and the 11", and `sw=QWERTY-ISO` on the 13", where iPadOS refuses `sw=QWERTY` and falls back to the national layout.

| | planned | measured | validated |
| --- | --- | --- | --- |
| mini | 59 | 59 | 59 |
| 11" | 59 | 59 | 59 |
| 13" | 60 | 60 | 60 |

Validated: a readable menu and at least three lifts that all typed the same text. The 13" has one more key, « s » in French.

## What breaks the rules

- **Middle option selected:** true everywhere except `QWERTY-ISO` on the 13" (German a, o, u; Spanish n). There the menu opens with nothing selected and lifting types the plain letter. English `QWERTY` on the same iPad follows the rule. How an accent is then picked was not measured.
- **An accent with its own key is not in the menu:** true for every key's plain character. It does not hold for a shifted one: on the 13" in Spanish, ª (shift of the º key) is still in the menu of a, while º is gone from the menu of o. Uppercase goes by the uppercase keys: É and È are back in the menu of E on the 13" in French.
- **English a has three rows** on the three sizes.

## Dictus's lists against Apple's, lowercase

`LongPressAccents.swift` at `fe2277810`, same language, Apple's own layout.

- **In Dictus, not in Apple's iPad menu:** ß on s in German, all sizes; on the 13", à (a), é è (e), ù (u), ç (c) in French, and º (o), ç (c) in Spanish. Apple has a key for each of them.
- **In Apple's iPad menu, not in Dictus:** nothing on the letters of Dictus's lists. On the mini, every other letter was held once in the four languages: only ß in German has a menu, ẞ alone.

## Back to the plain letter, French, e and o, three tries each

| Finger lifted | mini (e only) | 11" | 13" |
| --- | --- | --- | --- |
| out of the menu, on its row | plain | plain | plain |
| 30 pt below the key's centre | plain | plain | **the accent** (six tries) |
| 36, 45 and 64 pt below | 64 pt: types 3 | not measured | plain |

## Orders

| iPad | keyboard | key | case | lower row | rows above | selected | typed | tries | read by |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| mini | French AZERTY | a | portrait | ä æ **à** â á | ā å ã ª | à | à | 5 | capture |
| mini | French AZERTY | e | portrait | ę ê **é** è ë | ē ė | é | é | 5 | capture |
| mini | French AZERTY | y | portrait | ÿ | – | none | y | 4 | capture |
| mini | French AZERTY | u | portrait | ū ü **û** ù ú | – | û | û | 5 | capture |
| mini | French AZERTY | i | portrait | į ì **î** ï í | ī | î | î | 5 | capture |
| mini | French AZERTY | o | portrait | ó ö **ô** œ ò | ō ø õ º | ô | ô | 5 | capture |
| mini | French AZERTY | c | portrait | č **ç** ć | – | ç | ç | 5 | capture |
| mini | French AZERTY | n | portrait | **ñ** ń | – | ñ | ñ | 5 | capture |
| mini | English QWERTY | w | portrait | ŵ | – | none | w | 3 | tree + capture |
| mini | English QWERTY | e | portrait | ě ê **è** é ë | ė ē ẽ ę | è | è | 3 | tree + capture |
| mini | English QWERTY | r | portrait | ř | – | none | r | 3 | tree + capture |
| mini | English QWERTY | t | portrait | þ **ț** ť | – | ț | ț | 3 | tree + capture |
| mini | English QWERTY | y | portrait | ÿ **ý** ŷ | – | ý | ý | 3 | tree + capture |
| mini | English QWERTY | u | portrait | ǔ û **ù** ú ü | ų ű ū ũ ů | ù | ù | 3 | tree + capture |
| mini | English QWERTY | i | portrait | ǐ î **ì** í ï | ı ī ĩ į | ì | ì | 3 | tree + capture |
| mini | English QWERTY | o | portrait | ǒ ô **ò** ó ö | ő õ ø œ ō | ò | ò | 3 | tree + capture |
| mini | English QWERTY | a | portrait | ǎ â **à** á ä | ă å ã æ ā // ą | à | à | 3 | tree + capture |
| mini | English QWERTY | s | portrait | š ș **ß** ş ś | – | ß | ß | 3 | tree + capture |
| mini | English QWERTY | d | portrait | **ď** ð | – | ď | ď | 3 | tree + capture |
| mini | English QWERTY | g | portrait | **ğ** ġ | – | ğ | ğ | 3 | tree + capture |
| mini | English QWERTY | h | portrait | ħ | – | none | h | 3 | tree + capture |
| mini | English QWERTY | k | portrait | ķ | – | none | k | 3 | tree + capture |
| mini | English QWERTY | l | portrait | ľ **ł** ļ | – | ł | ł | 3 | tree + capture |
| mini | English QWERTY | z | portrait | ż **ź** ž | – | ź | ź | 3 | tree + capture |
| mini | English QWERTY | c | portrait | č **ç** ć ċ | – | ç | ç | 3 | tree + capture |
| mini | English QWERTY | n | portrait | ņ **ñ** ń ň | – | ñ | ñ | 3 | tree + capture |
| mini | Spanish QWERTY | e | portrait | ę ë **é** è ê | ē ė | é | é | 3 | capture |
| mini | Spanish QWERTY | u | portrait | ū ù **ú** ü û | – | ú | ú | 3 | capture |
| mini | Spanish QWERTY | i | portrait | į ì **í** ï î | ī | í | í | 3 | capture |
| mini | Spanish QWERTY | o | portrait | õ ö **ó** ò ô | ō œ ø º | ó | ó | 3 | capture |
| mini | Spanish QWERTY | a | portrait | ã ä **á** à â | ª æ ą å ā | á | á | 3 | capture |
| mini | Spanish QWERTY | s | portrait | š | – | none | s | 4 | capture |
| mini | Spanish QWERTY | d | portrait | đ | – | none | d | 3 | tree + capture |
| mini | Spanish QWERTY | l | portrait | l·l | – | none | l | 3 | tree + capture |
| mini | Spanish QWERTY | c | portrait | č **ç** ć | – | ç | ç | 3 | capture |
| mini | Spanish QWERTY | n | portrait | ń | – | none | n | 5 | capture |
| mini | German QWERTZ | e | portrait | ė ê **é** è ë | – | é | é | 3 | capture |
| mini | German QWERTZ | u | portrait | ú **û** ù ū | – | û | û | 3 | capture |
| mini | German QWERTZ | i | portrait | ì í **î** ï ī | – | î | î | 3 | capture |
| mini | German QWERTZ | o | portrait | œ ó **ô** ò õ | ō ø | ô | ô | 3 | capture |
| mini | German QWERTZ | a | portrait | ã â **à** á æ | ā å | à | à | 3 | capture |
| mini | German QWERTZ | s | portrait | **ś** š | – | ś | ś | 3 | capture |
| mini | German QWERTZ | y | portrait | ÿ | – | none | y | 4 | capture |
| mini | German QWERTZ | c | portrait | č **ç** ć | – | ç | ç | 3 | capture |
| mini | German QWERTZ | n | portrait | **ñ** ń | – | ñ | ñ | 3 | capture |
| mini | German QWERTY | a | portrait | æ á **ä** à â | ā å ã | ä | ä | 3 | tree + capture |
| mini | German QWERTY | o | portrait | õ ò **ö** ô ó | ō ø œ | ö | ö | 3 | tree + capture |
| mini | German QWERTY | u | portrait | ū ù **ü** û ú | – | ü | ü | 3 | tree + capture |
| mini | Spanish QWERTY without ñ | n | portrait | **ñ** ń | – | ñ | ñ | 3 | tree + capture |
| mini | French AZERTY | E | uppercase | Ę Ê **É** È Ë | Ē Ė | É | É | 6 | tree + capture |
| mini | French AZERTY | Y | uppercase | Ÿ | – | none | Y | 3 | tree + capture |
| mini | English QWERTY | E | uppercase | Ě Ê **È** É Ë | Ė Ē Ẽ Ę | È | È | 3 | capture |
| mini | English QWERTY | R | uppercase | Ř | – | none | R | 3 | capture |
| mini | Spanish QWERTY | E | uppercase | Ę Ë **É** È Ê | Ē Ė | É | É | 3 | tree + capture |
| mini | Spanish QWERTY | S | uppercase | Š | – | none | S | 3 | tree + capture |
| mini | German QWERTZ | E | uppercase | Ė Ê **É** È Ë | – | É | É | 3 | capture |
| mini | German QWERTZ | Y | uppercase | Ÿ | – | none | Y | 3 | tree + capture |
| mini | English QWERTY | e | landscape | ě ê **è** é ë | ė ē ẽ ę | è | è | 3 | tree + capture |
| mini | English QWERTY | o | landscape | ǒ ô **ò** ó ö | ő õ ø œ ō | ò | ò | 3 | tree + capture |
| 11in | French AZERTY | a | portrait | ä æ **à** â á | ā å ã ª | à | à | 3 | capture |
| 11in | French AZERTY | e | portrait | ę ê **é** è ë | ē ė | é | é | 3 | capture |
| 11in | French AZERTY | y | portrait | ÿ | – | none | y | 3 | capture |
| 11in | French AZERTY | u | portrait | ū ü **û** ù ú | – | û | û | 3 | tree + capture |
| 11in | French AZERTY | i | portrait | į ì **î** ï í | ī | î | î | 3 | tree + capture |
| 11in | French AZERTY | o | portrait | ó ö **ô** œ ò | ō ø õ º | ô | ô | 3 | capture |
| 11in | French AZERTY | c | portrait | č **ç** ć | – | ç | ç | 3 | tree + capture |
| 11in | French AZERTY | n | portrait | **ñ** ń | – | ñ | ñ | 3 | capture |
| 11in | English QWERTY | w | portrait | ŵ | – | none | w | 3 | tree + capture |
| 11in | English QWERTY | e | portrait | ě ê **è** é ë | ė ē ẽ ę | è | è | 3 | tree + capture |
| 11in | English QWERTY | r | portrait | ř | – | none | r | 3 | tree + capture |
| 11in | English QWERTY | t | portrait | þ **ț** ť | – | ț | ț | 3 | tree + capture |
| 11in | English QWERTY | y | portrait | ÿ **ý** ŷ | – | ý | ý | 3 | tree + capture |
| 11in | English QWERTY | u | portrait | ǔ û **ù** ú ü | ų ű ū ũ ů | ù | ù | 3 | tree + capture |
| 11in | English QWERTY | i | portrait | ǐ î **ì** í ï | ı ī ĩ į | ì | ì | 3 | tree + capture |
| 11in | English QWERTY | o | portrait | ǒ ô **ò** ó ö | ő õ ø œ ō | ò | ò | 3 | tree + capture |
| 11in | English QWERTY | a | portrait | ǎ â **à** á ä | ă å ã æ ā // ą | à | à | 3 | tree + capture |
| 11in | English QWERTY | s | portrait | š ș **ß** ş ś | – | ß | ß | 3 | tree + capture |
| 11in | English QWERTY | d | portrait | **ď** ð | – | ď | ď | 3 | tree + capture |
| 11in | English QWERTY | g | portrait | **ğ** ġ | – | ğ | ğ | 3 | tree + capture |
| 11in | English QWERTY | h | portrait | ħ | – | none | h | 3 | tree + capture |
| 11in | English QWERTY | k | portrait | ķ | – | none | k | 3 | tree + capture |
| 11in | English QWERTY | l | portrait | ľ **ł** ļ | – | ł | ł | 3 | tree + capture |
| 11in | English QWERTY | z | portrait | ż **ź** ž | – | ź | ź | 3 | tree + capture |
| 11in | English QWERTY | c | portrait | č **ç** ć ċ | – | ç | ç | 3 | tree + capture |
| 11in | English QWERTY | n | portrait | ņ **ñ** ń ň | – | ñ | ñ | 3 | tree + capture |
| 11in | Spanish QWERTY | e | portrait | ę ë **é** è ê | ē ė | é | é | 3 | tree + capture |
| 11in | Spanish QWERTY | u | portrait | ū ù **ú** ü û | – | ú | ú | 3 | tree + capture |
| 11in | Spanish QWERTY | i | portrait | į ì **í** ï î | ī | í | í | 3 | tree + capture |
| 11in | Spanish QWERTY | o | portrait | õ ö **ó** ò ô | ō œ ø º | ó | ó | 3 | tree + capture |
| 11in | Spanish QWERTY | a | portrait | ã ä **á** à â | ª æ ą å ā | á | á | 3 | tree + capture |
| 11in | Spanish QWERTY | s | portrait | š | – | none | s | 3 | tree + capture |
| 11in | Spanish QWERTY | d | portrait | đ | – | none | d | 3 | tree + capture |
| 11in | Spanish QWERTY | l | portrait | l·l | – | none | l | 3 | capture |
| 11in | Spanish QWERTY | c | portrait | č **ç** ć | – | ç | ç | 3 | tree + capture |
| 11in | Spanish QWERTY | n | portrait | ń | – | none | n | 3 | tree + capture |
| 11in | German QWERTZ | e | portrait | ė ê **é** è ë | – | é | é | 3 | tree + capture |
| 11in | German QWERTZ | u | portrait | ú **û** ù ū | – | û | û | 3 | tree + capture |
| 11in | German QWERTZ | i | portrait | ì í **î** ï ī | – | î | î | 3 | tree + capture |
| 11in | German QWERTZ | o | portrait | œ ó **ô** ò õ | ō ø | ô | ô | 3 | tree + capture |
| 11in | German QWERTZ | a | portrait | ã â **à** á æ | ā å | à | à | 3 | tree + capture |
| 11in | German QWERTZ | s | portrait | **ś** š | – | ś | ś | 3 | tree + capture |
| 11in | German QWERTZ | y | portrait | ÿ | – | none | y | 3 | tree + capture |
| 11in | German QWERTZ | c | portrait | č **ç** ć | – | ç | ç | 3 | tree + capture |
| 11in | German QWERTZ | n | portrait | **ñ** ń | – | ñ | ñ | 3 | tree + capture |
| 11in | German QWERTY | a | portrait | æ á **ä** à â | ā å ã | ä | ä | 3 | tree + capture |
| 11in | German QWERTY | o | portrait | õ ò **ö** ô ó | ō ø œ | ö | ö | 3 | tree + capture |
| 11in | German QWERTY | u | portrait | ū ù **ü** û ú | – | ü | ü | 3 | tree + capture |
| 11in | Spanish QWERTY without ñ | n | portrait | **ñ** ń | – | ñ | ñ | 3 | tree + capture |
| 11in | French AZERTY | E | uppercase | Ę Ê **É** È Ë | Ē Ė | É | É | 3 | tree + capture |
| 11in | French AZERTY | Y | uppercase | Ÿ | – | none | Y | 3 | tree + capture |
| 11in | English QWERTY | E | uppercase | Ě Ê **È** É Ë | Ė Ē Ẽ Ę | È | È | 3 | tree + capture |
| 11in | English QWERTY | R | uppercase | Ř | – | none | R | 3 | tree + capture |
| 11in | Spanish QWERTY | E | uppercase | Ę Ë **É** È Ê | Ē Ė | É | É | 3 | tree + capture |
| 11in | Spanish QWERTY | S | uppercase | Š | – | none | S | 3 | tree + capture |
| 11in | German QWERTZ | E | uppercase | Ė Ê **É** È Ë | – | É | É | 3 | tree + capture |
| 11in | German QWERTZ | Y | uppercase | Ÿ | – | none | Y | 3 | tree + capture |
| 11in | English QWERTY | e | landscape | ě ê **è** é ë | ė ē ẽ ę | è | è | 3 | tree + capture |
| 11in | English QWERTY | o | landscape | ǒ ô **ò** ó ö | ő õ ø œ ō | ò | ò | 3 | capture |
| 13in | French AZERTY | a | portrait | ã á **â** æ ä | ª ā å | â | â | 3 | capture |
| 13in | French AZERTY | e | portrait | ē ę **ê** ë ė | – | ê | ê | 3 | capture |
| 13in | French AZERTY | y | portrait | ÿ | – | none | y | 3 | capture |
| 13in | French AZERTY | u | portrait | ú **û** ü ū | – | û | û | 3 | capture |
| 13in | French AZERTY | i | portrait | į ì **î** ï í | ī | î | î | 3 | capture |
| 13in | French AZERTY | o | portrait | ó ö **ô** œ ò | ō ø õ º | ô | ô | 4 | capture |
| 13in | French AZERTY | c | portrait | **ć** č | – | ć | ć | 3 | capture |
| 13in | French AZERTY | n | portrait | **ñ** ń | – | ñ | ñ | 3 | capture |
| 13in | English QWERTY | w | portrait | ŵ | – | none | w | 3 | tree + capture |
| 13in | English QWERTY | e | portrait | ě ê **è** é ë | ė ē ẽ ę | è | è | 3 | tree + capture |
| 13in | English QWERTY | r | portrait | ř | – | none | r | 3 | tree + capture |
| 13in | English QWERTY | t | portrait | þ **ț** ť | – | ț | ț | 3 | tree + capture |
| 13in | English QWERTY | y | portrait | ÿ **ý** ŷ | – | ý | ý | 3 | tree + capture |
| 13in | English QWERTY | u | portrait | ǔ û **ù** ú ü | ų ű ū ũ ů | ù | ù | 3 | tree + capture |
| 13in | English QWERTY | i | portrait | ǐ î **ì** í ï | ı ī ĩ į | ì | ì | 3 | tree + capture |
| 13in | English QWERTY | o | portrait | ǒ ô **ò** ó ö | ő õ ø œ ō | ò | ò | 3 | tree + capture |
| 13in | English QWERTY | a | portrait | ǎ â **à** á ä | ă å ã æ ā // ą | à | à | 3 | tree + capture |
| 13in | English QWERTY | s | portrait | š ș **ß** ş ś | – | ß | ß | 3 | tree + capture |
| 13in | English QWERTY | d | portrait | **ď** ð | – | ď | ď | 3 | tree + capture |
| 13in | English QWERTY | g | portrait | **ğ** ġ | – | ğ | ğ | 3 | tree + capture |
| 13in | English QWERTY | h | portrait | ħ | – | none | h | 3 | tree + capture |
| 13in | English QWERTY | k | portrait | ķ | – | none | k | 3 | tree + capture |
| 13in | English QWERTY | l | portrait | ľ **ł** ļ | – | ł | ł | 3 | tree + capture |
| 13in | English QWERTY | z | portrait | ż **ź** ž | – | ź | ź | 3 | tree + capture |
| 13in | English QWERTY | c | portrait | č **ç** ć ċ | – | ç | ç | 3 | tree + capture |
| 13in | English QWERTY | n | portrait | ņ **ñ** ń ň | – | ñ | ñ | 3 | tree + capture |
| 13in | Spanish QWERTY | e | portrait | ę ë **é** è ê | ē ė | é | é | 3 | tree + capture |
| 13in | Spanish QWERTY | u | portrait | ū ù **ú** ü û | – | ú | ú | 3 | tree + capture |
| 13in | Spanish QWERTY | i | portrait | į ì **í** ï î | ī | í | í | 3 | tree + capture |
| 13in | Spanish QWERTY | o | portrait | õ ö **ó** ò ô | ō œ ø | ó | ó | 3 | tree + capture |
| 13in | Spanish QWERTY | a | portrait | ã ä **á** à â | ª æ ą å ā | á | á | 3 | tree + capture |
| 13in | Spanish QWERTY | s | portrait | š | – | none | s | 3 | tree + capture |
| 13in | Spanish QWERTY | d | portrait | đ | – | none | d | 3 | tree + capture |
| 13in | Spanish QWERTY | l | portrait | l·l | – | none | l | 3 | tree + capture |
| 13in | Spanish QWERTY | c | portrait | **ć** č | – | ć | ć | 3 | tree + capture |
| 13in | Spanish QWERTY | n | portrait | ń | – | none | n | 3 | tree + capture |
| 13in | German QWERTZ | e | portrait | ė ê **é** è ë | – | é | é | 3 | tree + capture |
| 13in | German QWERTZ | u | portrait | ú **û** ù ū | – | û | û | 3 | tree + capture |
| 13in | German QWERTZ | i | portrait | ì í **î** ï ī | – | î | î | 3 | tree + capture |
| 13in | German QWERTZ | o | portrait | œ ó **ô** ò õ | ō ø | ô | ô | 3 | tree + capture |
| 13in | German QWERTZ | a | portrait | ã â **à** á æ | ā å | à | à | 3 | tree + capture |
| 13in | German QWERTZ | s | portrait | **ś** š | – | ś | ś | 3 | tree + capture |
| 13in | German QWERTZ | y | portrait | ÿ | – | none | y | 3 | tree + capture |
| 13in | German QWERTZ | c | portrait | č **ç** ć | – | ç | ç | 3 | tree + capture |
| 13in | German QWERTZ | n | portrait | **ñ** ń | – | ñ | ñ | 3 | tree + capture |
| 13in | German QWERTY | a | portrait | æ á ä à â | ā ã å | none | a | 3 | capture |
| 13in | German QWERTY | o | portrait | õ ò ö ô ó | ō œ ø | none | o | 3 | capture |
| 13in | German QWERTY | u | portrait | ū ù ü û ú | – | none | u | 3 | capture |
| 13in | Spanish QWERTY without ñ | n | portrait | ñ ń | – | none | n | 3 | capture |
| 13in | French AZERTY | s | portrait | no menu | – | none | s | 3 | capture |
| 13in | French AZERTY | E | uppercase | Ę Ê **É** È Ë | Ē Ė | É | É | 3 | tree + capture |
| 13in | French AZERTY | Y | uppercase | Ÿ | – | none | Y | 3 | tree + capture |
| 13in | English QWERTY | E | uppercase | Ě Ê **È** É Ë | Ė Ē Ẽ Ę | È | È | 3 | tree + capture |
| 13in | English QWERTY | R | uppercase | Ř | – | none | R | 6 | tree + capture |
| 13in | Spanish QWERTY | E | uppercase | Ę Ë **É** È Ê | Ē Ė | É | É | 3 | tree + capture |
| 13in | Spanish QWERTY | S | uppercase | Š | – | none | S | 3 | tree + capture |
| 13in | German QWERTZ | E | uppercase | Ė Ê **É** È Ë | – | É | É | 3 | tree + capture |
| 13in | German QWERTZ | Y | uppercase | Ÿ | – | none | Y | 3 | tree + capture |
| 13in | English QWERTY | e | landscape | ě ê **è** é ë | ė ē ẽ ę | è | è | 3 | capture |
| 13in | English QWERTY | o | landscape | ǒ ô **ò** ó ö | ő õ ø œ ō | ò | ò | 3 | capture |

