# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq2 | 108 | 850 | 39 | 4.6% | 1.4% | 1.4% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tatoq2 | 12 | 12 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tatoq2 | 3495 | 98 (2.8%) | 5 | 850 | 14 (1.6%) | `none` 14 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tatoq2 | letter | 3480 | 1.67 | 2.97 | 119.36 |
| en-tatoq2 | space | 841 | 0.54 | 1.61 | 2.98 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq2 | 827 | 729 | 65 | **9** | 12 | 0 | **12** | 12 | 11 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tatoq2 | broken | ziri | Ziri | Sir |
| en-tatoq2 | broken | rima | rima | roman |
| en-tatoq2 | broken | kabylie | kabylie | kylie |
| en-tatoq2 | broken | faeces | faeces | faces |
| en-tatoq2 | broken | rima | rima | rims |
| en-tatoq2 | broken | rima | rima | to a |
| en-tatoq2 | broken | ziri | Ziri | Sir |
| en-tatoq2 | broken | baya | baya | bay |
| en-tatoq2 | broken | rima | rima | to a |
| en-tatoq2 | miscorrected | waiting | waiti | wait |
| en-tatoq2 | miscorrected | ziri | zoru | sour |
| en-tatoq2 | miscorrected | consented | conse | cones |
| en-tatoq2 | miscorrected | from | fr | for |
| en-tatoq2 | miscorrected | unsaved | unsabed | undated |
| en-tatoq2 | miscorrected | gabriel | Fabrie | Fabric |
| en-tatoq2 | miscorrected | rima | ruma | run a |
| en-tatoq2 | miscorrected | mennad | Mennsd | Manned |
| en-tatoq2 | miscorrected | eating | eting | dying |
| en-tatoq2 | miscorrected | financial | fona | dona |
| en-tatoq2 | miscorrected | financial | xial | dial |
| en-tatoq2 | miscorrected | soon | soom | room |
| en-tatoq2 | missed | by | y | y |
| en-tatoq2 | missed | waiting | g | g |
| en-tatoq2 | missed | as | s | s |
| en-tatoq2 | missed | all | L | L |
| en-tatoq2 | missed | consented | ted | ted |
| en-tatoq2 | missed | ziri | Zori | Zori |
| en-tatoq2 | missed | in | on | on |
| en-tatoq2 | missed | of | if | if |
| en-tatoq2 | missed | safe | sade | sade |
| en-tatoq2 | missed | german | herman | herman |
| en-tatoq2 | missed | money | mo | mo |
| en-tatoq2 | missed | money | ey | ey |
| en-tatoq2 | glued | berber faster | bernerfaster | bernerfaster |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tatoq2 | 733 | 89 (12.1%) | 160 (21.8%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

