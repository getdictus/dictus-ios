# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, bilingual check, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words)

commit: `eb756b3c002d580a3a08056e8fa93b74429c730e`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-us | 120 | 706 | 26 | 3.7% | 1.1% | 1.1% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-us | 10 | 10 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-us | 2728 | 0 (0.0%) | 0 | 706 | 0 (0.0%) | - |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-us | letter | 2728 | 1.52 | 2.86 | 117.66 |
| en-us | space | 706 | 0.96 | 2.88 | 8.18 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-us | 706 | 613 | 67 | **10** | 13 | 0 | **3** | 0 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-us | broken | boba | boba | bons |
| en-us | broken | airfryer | airfryer | hairdryer |
| en-us | broken | tbh | Tbh | Tu |
| en-us | broken | ngl | ngl | nul |
| en-us | broken | idk | Idk | Ici |
| en-us | broken | brb | Brb | Ben |
| en-us | broken | wagged | wagged | danger |
| en-us | broken | texted | texted | textes |
| en-us | broken | Its | Its | It's |
| en-us | broken | Hell | Hell | He'll |
| en-us | miscorrected | game | gme | the |
| en-us | miscorrected | coffee | cofee | cover |
| en-us | miscorrected | Hey | Hry | Try |
| en-us | missed | We're | Were | Were |
| en-us | missed | store | stor | stor |
| en-us | missed | milk | mil | mil |
| en-us | missed | car | cat | cat |
| en-us | missed | dog | dig | dig |
| en-us | missed | if | of | of |
| en-us | missed | our | out | out |
| en-us | missed | to | t | t |
| en-us | missed | in | n | n |
| en-us | missed | of | f | f |
| en-us | missed | on | o | o |
| en-us | missed | We're | Were | Were |
| en-us | missed | don't | dont | dont |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-us | 586 | 62 (10.6%) | 111 (18.9%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

