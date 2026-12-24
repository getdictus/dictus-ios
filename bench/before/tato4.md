# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `63e2b59a465488d4d81038853f856031ca890cb4`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tato4 | 150 | 1238 | 56 | 4.5% | 1.2% | 1.2% | 1 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tato4 | 13 | 13 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tato4 | 5247 | 138 (2.6%) | 3 | 1238 | 17 (1.4%) | `none` 15, `v` 2 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tato4 | letter | 5239 | 1.64 | 2.96 | 43.07 |
| en-tato4 | space | 1224 | 0.54 | 1.75 | 5.51 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tato4 | 1210 | 1068 | 100 | **16** | 17 | 0 | **9** | 11 | 6 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | skura | skura | sakura |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | rima | rima | time |
| en-tato4 | broken | nuja | nuja | nina |
| en-tato4 | broken | i'd | I'd | If |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | rima | rima | time |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | skura | skura | sakura |
| en-tato4 | broken | student's | student's | students |
| en-tato4 | broken | mennad | Mennad | Me nad |
| en-tato4 | broken | ziri | Ziri | Sir |
| en-tato4 | broken | let's | Let's | Lets |
| en-tato4 | broken | god's | god's | gods |
| en-tato4 | miscorrected | financial | fi'ancial | fi'social |
| en-tato4 | miscorrected | ziri | Zifi | Sir |
| en-tato4 | miscorrected | soundly | soundlt | sou dlt |
| en-tato4 | miscorrected | have | hve | the |
| en-tato4 | miscorrected | boys | oys | us |
| en-tato4 | miscorrected | transformed | tra'sformed | tra'formed |
| en-tato4 | miscorrected | draws | dras | was |
| en-tato4 | miscorrected | treat | teeat | great |
| en-tato4 | miscorrected | bag | ag | at |
| en-tato4 | missed | there's | therz's | therz's |
| en-tato4 | missed | of | if | if |
| en-tato4 | missed | in | on | on |
| en-tato4 | missed | they're | Tjey're | Tjey're |
| en-tato4 | missed | teaching | reaching | reaching |
| en-tato4 | missed | take | tale | tale |
| en-tato4 | missed | don't | t | t |
| en-tato4 | missed | was | ad | ad |
| en-tato4 | missed | girls | gurls | gurls |
| en-tato4 | missed | couldn't | cluldn't | cluldn't |
| en-tato4 | missed | stomach | stoma | stoma |
| en-tato4 | missed | stomach | h | h |
| en-tato4 | missed | ran | rn | rn |
| en-tato4 | missed | now | ow | ow |
| en-tato4 | missed | from | frm | frm |
| en-tato4 | missed | didn't | didb't | didb't |
| en-tato4 | missed | mozabite | mozabute | mozabute |
| en-tato4 | glued | this if | thisif | this |
| en-tato4 | glued | that to me | thattome | that time |
| en-tato4 | glued | these edits | theserdits | theserdits |
| en-tato4 | glued | never talks | nevertalks | nevertalks |
| en-tato4 | glued | what's going | what'sgoing | what'going |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tato4 | 1075 | 126 (11.7%) | 222 (20.7%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

