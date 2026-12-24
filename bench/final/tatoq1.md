# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq1 | 119 | 929 | 42 | 4.5% | 1.2% | 1.2% | 1 |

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
| en-tatoq1 | letter | 3830 | 1.67 | 2.93 | 47.87 |
| en-tatoq1 | space | 923 | 0.54 | 1.66 | 4.09 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq1 | 911 | 796 | 82 | **7** | 15 | 0 | **11** | 9 | 6 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tatoq1 | broken | rima | rima | rims |
| en-tatoq1 | broken | ziri | Ziri | Ziti |
| en-tatoq1 | broken | xiaoming | xiaoming | claiming |
| en-tatoq1 | broken | yue | yue | the |
| en-tatoq1 | broken | ziri | Ziri | Ziti |
| en-tatoq1 | broken | rima | rima | roman |
| en-tatoq1 | broken | ziri | Ziri | Sir |
| en-tatoq1 | miscorrected | quick | Quck | Suck |
| en-tatoq1 | miscorrected | amazing | azing | gazing |
| en-tatoq1 | miscorrected | many | brokeany | broken |
| en-tatoq1 | miscorrected | working | eoeki | work |
| en-tatoq1 | miscorrected | remember | rembee | member |
| en-tatoq1 | miscorrected | country | cou | you |
| en-tatoq1 | miscorrected | name | ne | be |
| en-tatoq1 | miscorrected | ziri | Iri | Irl |
| en-tatoq1 | miscorrected | when | whe | she |
| en-tatoq1 | miscorrected | vase | vsse | case |
| en-tatoq1 | miscorrected | sami | Sai | Said |
| en-tatoq1 | missed | expression | e | e |
| en-tatoq1 | missed | expression | pression | pression |
| en-tatoq1 | missed | up | u | u |
| en-tatoq1 | missed | his | jia | Jia |
| en-tatoq1 | missed | had | has | has |
| en-tatoq1 | missed | call | cll | cll |
| en-tatoq1 | missed | of | if | if |
| en-tatoq1 | missed | i | o | o |
| en-tatoq1 | missed | i | O | O |
| en-tatoq1 | missed | country | try | try |
| en-tatoq1 | missed | near | ear | ear |
| en-tatoq1 | missed | communicate | co | co |
| en-tatoq1 | missed | communicate | municate | municate |
| en-tatoq1 | missed | get | vet | vet |
| en-tatoq1 | missed | familiar | fuliar | fuliar |
| en-tatoq1 | glued | in greece | ingreece | ingreece |
| en-tatoq1 | glued | wrote many phrases | wrotemanyphrases | wrotemanyphrases |
| en-tatoq1 | glued | am not | amnot | a not |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tatoq1 | 802 | 91 (11.3%) | 168 (20.9%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

