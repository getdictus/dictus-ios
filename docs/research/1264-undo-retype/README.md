# The word typed after a refused autocorrection (#1264): Apple measured

A word is autocorrected, the user erases the correction with backspace, then types
something in its place. Dictus kept whatever came next and put it in the user dictionary,
even a brand new typo. This compares Apple's keyboard on the same sequences and checks the
three rules #1264 asks for.

## Summary

| | Apple | Dictus before | Rule of #1264 |
|---|---|---|---|
| The same word again (`dictus`) | kept | kept | **1.** kept |
| Another word, whose correction is new (`ca` → ça) | corrected | kept as `ca` | **2.** corrected |
| Another word, whose correction is the refused one (`maeche` → marche) | kept, the refused word still offered in the bar | kept, nothing offered | **2.** next reading if it is as close, otherwise kept and offered |
| Learned: the same word | after one time | after one time | **3.** after two (the repetition threshold) |
| Learned: another word | **after one time**, typos included | after one time, typos included | **3.** never |

- **Rules 1 and 2 are Apple's behaviour**, plus one step: where Apple has only the refused
  correction to give, it stops; Dictus writes its next reading when that one is as close to
  the typed letters.
- **Rule 3 is better than Apple.** Apple learns the new typo after one refusal, then
  protects it everywhere, and in the end corrects *toward* it: `lqeche`, which gave `marche`
  at the start of the session, gives `maeche` at the end.
- No rule had to be changed. Two details come from Apple: the refused word stays in the bar
  for a tap, and the word is judged by what its correction is, not only by being another word.

## Apple's keyboard

Simulator iPhone 17, iOS 26.5 (Xcode 27.2), Apple's French AZERTY, title field of a new
reminder in Rappels, 2026-12-15. The simulator ships no French autocorrect: Apple's own
French language asset was installed by hand with `install-apple-french-sim.sh` from the
branch `docs/research-a-grave-vs-apple` (measured 2026-11-19). Check before the runs:
`tres prendrr ` gives `Très prendre `. Every key was pressed on its centre, and the text
read back after each space. Raw results: [`apple-runs.jsonl`](apple-runs.jsonl).

### Before any refusal

`troce` → trouve, `trouce` → trouve, `maeche` → marche, `marxhe` → marche, `lqeche` → marche,
`ca` → ça, `vc` → bcp, `soleik` → soleil, `soleiq` → soleil, `dictus` → do tus.

### Corrected, erased, then another word at the same place

| Typed | Apple wrote | Erased, then typed | That word alone gives | Apple wrote |
|---|---|---|---|---|
| `Avec dictus` | do tus | `dictus` | do tus | **dictus** |
| `La montagnr` | montagne | `montagnr` | montagne | **montagnr** |
| `Je trouce` | trouve | `troce` | trouve (refused) | **troce** |
| `Que lqeche` | marche | `maeche` | marche (refused) | **maeche** |
| `Le soleik` | soleil | `soleiq` | soleil (refused) | **soleiq** |
| `Des fois vc` | bcp | `ca` | ça | **ça** |
| `La voitude` | voiture | `maisob` | maison | **maison** |
| `La plagr` | plage, then two backspaces and `r` | `plagr` | plage (refused) | **plagr** |

So Apple does not suspend the place. It refuses one thing: writing again the correction that
was just erased. With `maeche` typed, its bar shows «maeche» | marche | marcher with nothing
highlighted, and the space keeps `maeche`.

This corrects #872's reading, which had only measured `soleik` / `soleiq` (the same
correction twice) and concluded that Apple keeps a nearby word.

### What Apple learned

Typed later in new reminders, with no refusal there:

| Typed | Before the refusals | After |
|---|---|---|
| `dictus` (insisted on) | do tus | dictus |
| `voitude` (insisted on once) | voiture | voitude |
| `troce`, `maeche`, `soleiq` (new typos) | trouve, marche, soleil | troce, maeche, soleiq |
| `bonjoit` (new typo, kept once after `bonjoir`) | bonjour | bonjoit |
| `lqeche` (never kept) | marche | **maeche** |
| `marxhe`, `trouce`, `soleik` (never kept) | marche, trouve, soleil | the same |

One kept word is enough, whether the user insisted or only made a second typo.

## What Dictus does now

1. **The same word** (case aside) is kept. It counts as one use in the user dictionary, so
   it is learned the second time the user insists on it, at another place
   (`UserDictionary.repetitionThreshold`, 2). Apple learns at once. The threshold is the
   issue's request, and the device log behind #1264 supports it: `trouce`, erased and typed
   again the same, was learned on the spot, and it is a typo. The Undo button and a tap on
   the typed word in the bar still teach at once: they are explicit.
2. **Another word** goes through the corrector as usual. If the answer is a correction
   refused at this place, the corrector's next reading is written, provided it is no farther
   from the typed letters than the refused one (accents aside). Otherwise the word stays and
   the bar offers the refused word and the others.
3. **Another word teaches nothing**: neither learned nor counted, corrected or kept.

The ranking of the candidates is not touched (#1265).

### The issue's words

Replayed on the Dictus keyboard, same simulator, French with English as the second language,
with the tap offsets of the device log behind the issue where the log has them:

| Log | Typed, corrected, erased | Then | Before (log) | Now |
|---|---|---|---|---|
| #160-161 | `lqeche` → marché | `maeche` | `maeche`, learned | **marche** |
| #200-202 | `trouce` → trouvé | `troce` | `troce`, learned | **trouve** |
| #152-153 | `vc` → de (va on the simulator) | `ca` | `ca`, learned | **ça** |
| | `soleik` → soleil | `soleiq` | kept, learned | kept, soleil offered in the bar, not learned: corrected further on |
| | `voitude` → voiture | `voitude` | kept, learned at once | kept; learned after the second time, at another place |

`troce` is close to a ranking case. The French corrector finds five readings it cannot choose
between (force, trois, trace, trouve, trucs). On the simulator the taps were all known, and
the spatial decoder chose trouve. In the log the word had been partly erased, no taps were
left, and the English `trove` was proposed instead. Now such a word is not learned and never
becomes `trouvé`, but which reading wins is #1265's subject.

## Limits

- Apple's French asset is the February 2026 simulator build, not the one an iPhone has
  downloaded since. The rule it shows (refuse the same correction, correct the rest) should
  not depend on the dictionary; the exact corrections may.
- Keys were pressed on their centres. A real thumb gives Apple's spatial model more to read.

## Check on an iPhone, five minutes

On Apple's French keyboard, in a new note each time. Reset first if the words were typed
before: Réglages › Général › Transférer ou réinitialiser › Réinitialiser › Réinitialiser le
dictionnaire du clavier.

1. Type `que lqeche` and a space. It is corrected. Erase the corrected word with backspace,
   type `maeche` and a space. Simulator: `maeche` stays.
2. New note: type `que maeche` and a space. Simulator: it stays, so it was learned.
3. New note: type `des fois vc` and a space, erase the correction, type `ca` and a space.
   Simulator: `ça`.
4. New note: type `avec dictus` and a space, erase the correction, type `dictus` and a space.
   Simulator: `dictus` stays.
