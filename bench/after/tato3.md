# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `63e2b59a465488d4d81038853f856031ca890cb4`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tato3 | 150 | 1204 | 46 | 3.8% | 1.1% | 1.1% | 1 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tato3 | 5 | 5 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tato3 | 5048 | 158 (3.1%) | 8 | 1204 | 22 (1.8%) | `none` 20, `v` 2 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tato3 | letter | 5041 | 1.79 | 5.75 | 302.17 |
| en-tato3 | space | 1190 | 0.56 | 2.43 | 93.27 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tato3 | 1164 | 1009 | 120 | **14** | 13 | 0 | **8** | 20 | 16 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tato3 | broken | ziri | ziri | air |
| en-tato3 | broken | samin | Samin | Salon |
| en-tato3 | broken | rima | rima | roman |
| en-tato3 | broken | mennad | Mennad | Me and |
| en-tato3 | broken | masaru | Masaru | Massey |
| en-tato3 | broken | mennad | Mennad | Me and |
| en-tato3 | broken | rima | rima | roman |
| en-tato3 | broken | ziri | Ziri | Air |
| en-tato3 | broken | rima | rima | roman |
| en-tato3 | broken | i'd | I'd | If |
| en-tato3 | broken | father's | father's | fathers |
| en-tato3 | broken | ziri | Ziri | Air |
| en-tato3 | broken | i'll | i'll | will |
| en-tato3 | broken | they'd | they'd | they |
| en-tato3 | miscorrected | figured | figurzd | figures |
| en-tato3 | miscorrected | raccoon | rac | arc |
| en-tato3 | miscorrected | raccoon | pon | pin |
| en-tato3 | miscorrected | damiano | Damjano | Damian |
| en-tato3 | miscorrected | not | ot | to |
| en-tato3 | miscorrected | oleg | Okeg | Okay |
| en-tato3 | miscorrected | cherry | herry | jerry |
| en-tato3 | miscorrected | whose | xhose | those |
| en-tato3 | missed | has | haq | Haq |
| en-tato3 | missed | punishment | punishme't | punishme't |
| en-tato3 | missed | standing | sta | sta |
| en-tato3 | missed | standing | ding | ding |
| en-tato3 | missed | light | might | might |
| en-tato3 | missed | yanni | Yan | Yan |
| en-tato3 | missed | yanni | i | I |
| en-tato3 | missed | an | a | a |
| en-tato3 | missed | an | a | a |
| en-tato3 | missed | why | hy | hy |
| en-tato3 | missed | out | put | put |
| en-tato3 | missed | you've | you'vr | you'vr |
| en-tato3 | missed | in | on | on |
| en-tato3 | glued | yanni and | Yanniand | Yan land |
| en-tato3 | glued | not born | notbprn | not pen |
| en-tato3 | glued | baths more | bathsmore | bathsmore |
| en-tato3 | glued | you can't | ypuvcan't | ypuvcan't |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tato3 | 1034 | 148 (14.3%) | 241 (23.3%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

