# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `63e2b59a465488d4d81038853f856031ca890cb4`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tato1 | 150 | 1199 | 60 | 5.0% | 1.5% | 1.5% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tato1 | 5 | 5 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tato1 | 4981 | 169 (3.4%) | 3 | 1199 | 10 (0.8%) | `none` 9, `v` 1 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tato1 | letter | 4967 | 1.80 | 5.84 | 423.83 |
| en-tato1 | space | 1192 | 0.57 | 2.39 | 158.69 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tato1 | 1180 | 1012 | 120 | **16** | 20 | 0 | **12** | 8 | 6 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tato1 | broken | ziri | Ziri | Sir |
| en-tato1 | broken | rima | rima | roman |
| en-tato1 | broken | he'll | he'll | hell |
| en-tato1 | broken | ziri | Ziri | Air |
| en-tato1 | broken | kalman | kalman | kaplan |
| en-tato1 | broken | maruzen | maruzen | maureen |
| en-tato1 | broken | i'm | i'm | I |
| en-tato1 | broken | it's | It's | Its |
| en-tato1 | broken | tatoeba | tatoeba | tatiana |
| en-tato1 | broken | ziri | Ziri | Air |
| en-tato1 | broken | you'd | you'd | you |
| en-tato1 | broken | ziri | Ziri | Air |
| en-tato1 | broken | rima | rima | time |
| en-tato1 | broken | fadil | Fadil | Radio |
| en-tato1 | broken | ziri | Ziri | Ziti |
| en-tato1 | broken | it's | it's | its |
| en-tato1 | miscorrected | woke | oke | one |
| en-tato1 | miscorrected | tarantula | tarantulq | tara tula |
| en-tato1 | miscorrected | class | clss | boss |
| en-tato1 | miscorrected | needed | erded | added |
| en-tato1 | miscorrected | sami | Szmi | Semi |
| en-tato1 | miscorrected | don't | donnt | doubt |
| en-tato1 | miscorrected | xiaoming | iaoming | jamming |
| en-tato1 | miscorrected | yue | yie | his |
| en-tato1 | miscorrected | algerians | Algeruans | Algerian |
| en-tato1 | miscorrected | vase | vasz | case |
| en-tato1 | miscorrected | sinfulness | sibfulness | si fulness |
| en-tato1 | miscorrected | korean | lorran | morgan |
| en-tato1 | missed | kabyle | kavyle | kavyle |
| en-tato1 | missed | were | ere | ere |
| en-tato1 | missed | she'd | qhe'd | qhe'd |
| en-tato1 | missed | please | lease | lease |
| en-tato1 | missed | rob | fob | fob |
| en-tato1 | missed | in | on | on |
| en-tato1 | missed | didn't | fidn't | fidn't |
| en-tato1 | missed | alone | alo'e | alo'e |
| en-tato1 | missed | over | ver | ver |
| en-tato1 | missed | don't | son't | son't |
| en-tato1 | missed | crime | crome | Crome |
| en-tato1 | missed | were | ere | ere |
| en-tato1 | missed | could've | oyld've | oyld've |
| en-tato1 | missed | what | Hat | Hat |
| en-tato1 | missed | well | welk | Welk |
| en-tato1 | missed | i | O | O |
| en-tato1 | missed | has | haq | Haq |
| en-tato1 | missed | old | d | d |
| en-tato1 | missed | like | dressingike | dressingike |
| en-tato1 | missed | individual's | undicidual's | undicidual's |
| en-tato1 | glued | let him | youethum | youethum |
| en-tato1 | glued | do that | sothat | so that |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-tato1 | 1040 | 120 (11.5%) | 218 (21.0%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

