# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq1 | 119 | 929 | 44 | 4.7% | 1.2% | 1.2% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tatoq1 | 3 | 3 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tatoq1 | 3853 | 118 (3.1%) | 7 | 929 | 13 (1.4%) | `none` 13 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tatoq1 | letter | 3830 | 1.76 | 5.07 | 384.47 |
| en-tatoq1 | space | 923 | 0.58 | 2.30 | 106.60 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq1 | 911 | 795 | 81 | **8** | 16 | 0 | **11** | 9 | 6 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tatoq1 | broken | rima | rima | rims |
| en-tatoq1 | broken | ziri | Ziri | Ziti |
| en-tatoq1 | broken | xiaoming | xiaoming | xiao ing |
| en-tatoq1 | broken | yue | yue | the |
| en-tatoq1 | broken | ziri | Ziri | Ziti |
| en-tatoq1 | broken | skura | skura | akira |
| en-tatoq1 | broken | rima | rima | time |
| en-tatoq1 | broken | ziri | Ziri | Sir |
| en-tatoq1 | miscorrected | quick | Quck | Suck |
| en-tatoq1 | miscorrected | finger | finfer | finder |
| en-tatoq1 | miscorrected | amazing | azing | aging |
| en-tatoq1 | miscorrected | many | brokeany | broken |
| en-tatoq1 | miscorrected | brute | brufr | bruce |
| en-tatoq1 | miscorrected | working | eoeki | work |
| en-tatoq1 | miscorrected | remember | rembee | member |
| en-tatoq1 | miscorrected | name | ne | be |
| en-tatoq1 | miscorrected | when | whe | she |
| en-tatoq1 | miscorrected | vase | vsse | case |
| en-tatoq1 | miscorrected | familiar | fuliar | fuller |
| en-tatoq1 | missed | expression | e | e |
| en-tatoq1 | missed | expression | pression | pression |
| en-tatoq1 | missed | up | u | u |
| en-tatoq1 | missed | had | has | has |
| en-tatoq1 | missed | call | cll | cll |
| en-tatoq1 | missed | of | if | if |
| en-tatoq1 | missed | i | o | o |
| en-tatoq1 | missed | i | O | O |
| en-tatoq1 | missed | country | cou | cou |
| en-tatoq1 | missed | country | try | try |
| en-tatoq1 | missed | near | ear | ear |
| en-tatoq1 | missed | communicate | co | co |
| en-tatoq1 | missed | communicate | municate | municate |
| en-tatoq1 | missed | ziri | Iri | Iri |
| en-tatoq1 | missed | sami | Sai | Sai |
| en-tatoq1 | missed | get | vet | vet |
| en-tatoq1 | glued | in greece | ingreece | greece |
| en-tatoq1 | glued | wrote many phrases | wrotemanyphrases | wrotemanyphrases |
| en-tatoq1 | glued | am not | amnot | a not |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tatoq1 | 802 | 90 (11.2%) | 166 (20.7%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

