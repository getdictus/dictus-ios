# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, bilingual check, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words)

commit: `4e29e82f01d729545f3804cf343ab7e156ce5371`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-us | 58 | 417 | 16 | 3.8% | 1.1% | 1.1% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-us | 7 | 7 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-us | 1616 | 0 (0.0%) | 0 | 417 | 0 (0.0%) | - |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-us | letter | 1616 | 1.45 | 2.67 | 44.22 |
| en-us | space | 417 | 0.99 | 3.37 | 6.63 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-us | 417 | 338 | 63 | **6** | 9 | 0 | **1** | 0 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-us | broken | my | My | M'y |
| en-us | broken | chipotle | chipotle | chiotte |
| en-us | broken | tbh | Tbh | Tu |
| en-us | broken | idk | Idk | Ici |
| en-us | broken | ngl | Ngl | Nul |
| en-us | broken | texted | texted | textes |
| en-us | miscorrected | i'll | ill | il |
| en-us | missed | i'm | im | im |
| en-us | missed | we're | were | were |
| en-us | missed | start | strat | strat |
| en-us | missed | mom | mon | mon |
| en-us | missed | why | Hwy | Hwy |
| en-us | missed | we're | Were | Were |
| en-us | missed | i'm | Im | Im |
| en-us | missed | you're | youre | youre |
| en-us | missed | doing | doidn | doidn |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-us | 359 | 29 (8.1%) | 52 (14.5%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

