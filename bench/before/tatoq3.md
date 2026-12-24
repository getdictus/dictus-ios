# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq3 | 118 | 939 | 40 | 4.3% | 1.0% | 1.0% | 1 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tatoq3 | 3 | 3 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tatoq3 | 3974 | 114 (2.9%) | 2 | 939 | 15 (1.6%) | `none` 12, `v` 3 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tatoq3 | letter | 3963 | 1.75 | 4.87 | 377.59 |
| en-tatoq3 | space | 926 | 0.57 | 2.09 | 94.01 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq3 | 915 | 801 | 84 | **9** | 12 | 0 | **9** | 10 | 9 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tatoq3 | broken | ziri | ziri | ziti |
| en-tatoq3 | broken | rima | rima | to a |
| en-tatoq3 | broken | mennad | Mennad | Me nad |
| en-tatoq3 | broken | masaru | Masaru | Massey |
| en-tatoq3 | broken | ziri | Ziri | Ziti |
| en-tatoq3 | broken | rima | rima | to a |
| en-tatoq3 | broken | rima | rima | to a |
| en-tatoq3 | broken | skura | skura | akira |
| en-tatoq3 | broken | damiano | Damiano | Damian |
| en-tatoq3 | miscorrected | ziri | Ziro | Sir |
| en-tatoq3 | miscorrected | samin | Aamin | Admin |
| en-tatoq3 | miscorrected | wants | wnts | ants |
| en-tatoq3 | miscorrected | mennad | Menmad | Me mad |
| en-tatoq3 | miscorrected | hatched | jatched | matched |
| en-tatoq3 | miscorrected | early | eay | day |
| en-tatoq3 | miscorrected | make | ake | and |
| en-tatoq3 | miscorrected | whose | qhose | those |
| en-tatoq3 | miscorrected | in | im | I'm |
| en-tatoq3 | missed | kept | ket | ket |
| en-tatoq3 | missed | all | al | al |
| en-tatoq3 | missed | i | O | O |
| en-tatoq3 | missed | saw | saa | saa |
| en-tatoq3 | missed | light | ight | ight |
| en-tatoq3 | missed | this | thus | thus |
| en-tatoq3 | missed | ride | fide | fide |
| en-tatoq3 | missed | lot | aot | aot |
| en-tatoq3 | missed | comical | co | co |
| en-tatoq3 | missed | comical | ical | ical |
| en-tatoq3 | missed | says | days | days |
| en-tatoq3 | missed | anyone | antone | Antone |
| en-tatoq3 | glued | ink cartridge | inkcartridge | inkcartridge |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tatoq3 | 812 | 113 (13.9%) | 190 (23.4%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

