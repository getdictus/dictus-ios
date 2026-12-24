# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `63e2b59a465488d4d81038853f856031ca890cb4`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tato2 | 150 | 1194 | 60 | 5.0% | 1.4% | 1.4% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tato2 | 12 | 12 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tato2 | 4926 | 133 (2.7%) | 4 | 1194 | 14 (1.2%) | `none` 13, `v` 1 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tato2 | letter | 4916 | 1.79 | 5.83 | 388.31 |
| en-tato2 | space | 1184 | 0.56 | 2.48 | 158.54 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tato2 | 1168 | 1023 | 94 | **26** | 20 | 0 | **5** | 14 | 10 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tato2 | broken | ziri | Ziri | Air |
| en-tato2 | broken | rima | rima | roman |
| en-tato2 | broken | kabylie | kabylie | kylie |
| en-tato2 | broken | faeces | faeces | faces |
| en-tato2 | broken | it's | it's | its |
| en-tato2 | broken | ziri | Ziri | Ziti |
| en-tato2 | broken | it's | it's | is |
| en-tato2 | broken | preform | preform | perform |
| en-tato2 | broken | king's | king's | kings |
| en-tato2 | broken | ziri | Ziri | Sir |
| en-tato2 | broken | rima | rima | time |
| en-tato2 | broken | ziri | ziri | sir |
| en-tato2 | broken | rima | rima | roman |
| en-tato2 | broken | i'd | I'd | If |
| en-tato2 | broken | we're | We're | Were |
| en-tato2 | broken | ziri | Ziri | Air |
| en-tato2 | broken | rima | rima | time |
| en-tato2 | broken | ziri | Ziri | Ziti |
| en-tato2 | broken | i'd | I'd | If |
| en-tato2 | broken | mennad | Mennad | Me and |
| en-tato2 | broken | baya | baya | bay |
| en-tato2 | broken | she's | She's | Shed |
| en-tato2 | broken | it's | it's | it |
| en-tato2 | broken | we're | We're | Were |
| en-tato2 | broken | ziri | Ziri | Air |
| en-tato2 | broken | rima | rima | rim |
| en-tato2 | miscorrected | severed | eref | reef |
| en-tato2 | miscorrected | economy | eco'omy | eco'my |
| en-tato2 | miscorrected | who's | whols | whole |
| en-tato2 | miscorrected | food | fopd | good |
| en-tato2 | miscorrected | gold | gomd | good |
| en-tato2 | missed | severed | se | se |
| en-tato2 | missed | knob | k'ob | k'ob |
| en-tato2 | missed | is | i | I |
| en-tato2 | missed | bike | bi'e | bi'e |
| en-tato2 | missed | coming | comi'g | comi'g |
| en-tato2 | missed | this | thus | thus |
| en-tato2 | missed | was | wa | wa |
| en-tato2 | missed | butcher's | bugchet's | bugchet's |
| en-tato2 | missed | is | i | I |
| en-tato2 | missed | you've | Ylu've | Ylu've |
| en-tato2 | missed | can't | cat | cat |
| en-tato2 | missed | significantly | sig | sig |
| en-tato2 | missed | significantly | ificantly | ificantly |
| en-tato2 | missed | are | re | re |
| en-tato2 | missed | gold | fold | fold |
| en-tato2 | missed | understanding | undersga'ding | undersga'ding |
| en-tato2 | missed | they're | Tjey're | Tjey're |
| en-tato2 | missed | in | i | I |
| en-tato2 | missed | didn't | disn't | disn't |
| en-tato2 | missed | more | littleore | littleore |
| en-tato2 | glued | been canceled | beencanceled | bee canceled |
| en-tato2 | glued | you're exaggerating | you'reexacgerating | you'reexacgerating |
| en-tato2 | glued | teammates aren't | teammatesarennt | teammatesarennt |
| en-tato2 | glued | mennad knows | Mennadvknows | Mennadvknows |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tato2 | 1032 | 128 (12.4%) | 220 (21.3%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

