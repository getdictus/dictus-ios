# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq4 | 113 | 916 | 38 | 4.1% | 1.1% | 1.1% | 1 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tatoq4 | 7 | 7 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tatoq4 | 3896 | 133 (3.4%) | 4 | 916 | 6 (0.7%) | `none` 6 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tatoq4 | letter | 3881 | 1.76 | 5.16 | 325.99 |
| en-tatoq4 | space | 914 | 0.58 | 2.29 | 44.90 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tatoq4 | 905 | 775 | 100 | **6** | 10 | 0 | **14** | 5 | 3 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tatoq4 | broken | rima | rima | time |
| en-tatoq4 | broken | nuja | nuja | numa |
| en-tatoq4 | broken | rima | rima | time |
| en-tatoq4 | broken | skura | skura | akira |
| en-tatoq4 | broken | mennad | Mennad | Me nad |
| en-tatoq4 | broken | ziri | Ziri | Sir |
| en-tatoq4 | miscorrected | sami | Ssmi | Semi |
| en-tatoq4 | miscorrected | selective | sele | se le |
| en-tatoq4 | miscorrected | gum | hum | him |
| en-tatoq4 | miscorrected | skura | skurs | slurs |
| en-tatoq4 | miscorrected | berber | nerber | nerve |
| en-tatoq4 | miscorrected | ziri | Zuru | Guru |
| en-tatoq4 | miscorrected | soundly | soundlg | sound |
| en-tatoq4 | miscorrected | got | hp | go |
| en-tatoq4 | miscorrected | men | mwn | man |
| en-tatoq4 | miscorrected | hijab | hija | hina |
| en-tatoq4 | miscorrected | room | ro | or |
| en-tatoq4 | miscorrected | during | duri | due |
| en-tatoq4 | miscorrected | prick | privk | privy |
| en-tatoq4 | miscorrected | bog | biv | big |
| en-tatoq4 | missed | selective | tive | tive |
| en-tatoq4 | missed | rules | ruled | ruled |
| en-tatoq4 | missed | ziri | Ziti | Ziti |
| en-tatoq4 | missed | have | gave | gave |
| en-tatoq4 | missed | sell | sel | sel |
| en-tatoq4 | missed | out | our | our |
| en-tatoq4 | missed | me | e | e |
| en-tatoq4 | missed | during | g | g |
| en-tatoq4 | missed | mozabite | moxabite | moxabite |
| en-tatoq4 | missed | school | schoo | Schoo |
| en-tatoq4 | glued | it have | itgave | it gave |
| en-tatoq4 | glued | these delicious | thesedelicious | thesedelicious |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tatoq4 | 798 | 100 (12.5%) | 173 (21.7%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

