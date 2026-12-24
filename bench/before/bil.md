# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, bilingual check, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en | 20 | 157 | 2 | 1.3% | 0.9% | 0.9% | 0 |
| en-typos | 20 | 129 | 1 | 0.8% | 0.2% | 0.2% | 0 |
| en-r1 | 58 | 417 | 17 | 4.1% | 1.2% | 1.2% | 0 |
| en-r2 | 120 | 706 | 27 | 3.8% | 1.2% | 1.2% | 0 |
| en-1110-typos | 7 | 30 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| en-its | 8 | 33 | 1 | 3.0% | 1.9% | 1.9% | 0 |
| en-retro-typos | 26 | 87 | 11 | 12.6% | 3.6% | 3.6% | 0 |
| en-held-typos | 15 | 76 | 1 | 1.3% | 0.8% | 0.8% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en | 3 | 3 | 0 |
| en-typos | 6 | 6 | 0 |
| en-r1 | 7 | 7 | 0 |
| en-r2 | 10 | 10 | 0 |
| en-held-typos | 1 | 1 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en | 629 | 20 (3.2%) | 1 | 157 | 3 (1.9%) | `none` 2, `v` 1 |
| en-typos | 491 | 0 (0.0%) | 0 | 129 | 0 (0.0%) | - |
| en-r1 | 1616 | 0 (0.0%) | 0 | 417 | 0 (0.0%) | - |
| en-r2 | 2728 | 0 (0.0%) | 0 | 706 | 0 (0.0%) | - |
| en-1110-typos | 112 | 0 (0.0%) | 0 | 30 | 0 (0.0%) | - |
| en-its | 128 | 0 (0.0%) | 0 | 33 | 0 (0.0%) | - |
| en-retro-typos | 317 | 0 (0.0%) | 0 | 87 | 0 (0.0%) | - |
| en-held-typos | 290 | 0 (0.0%) | 0 | 76 | 0 (0.0%) | - |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en | letter | 627 | 1.52 | 2.79 | 96.76 |
| en | space | 155 | 0.86 | 3.02 | 4.79 |
| en-typos | letter | 491 | 1.43 | 2.89 | 13.01 |
| en-typos | space | 129 | 0.71 | 1.96 | 5.58 |
| en-r1 | letter | 1616 | 1.39 | 2.53 | 12.53 |
| en-r1 | space | 417 | 0.93 | 3.30 | 6.46 |
| en-r2 | letter | 2728 | 1.40 | 2.56 | 6.04 |
| en-r2 | space | 706 | 0.91 | 2.65 | 6.48 |
| en-1110-typos | letter | 112 | 1.66 | 3.50 | 6.74 |
| en-1110-typos | space | 30 | 0.65 | 3.84 | 3.87 |
| en-its | letter | 128 | 1.43 | 2.89 | 5.61 |
| en-its | space | 33 | 0.99 | 2.36 | 3.70 |
| en-retro-typos | letter | 317 | 1.69 | 3.10 | 7.74 |
| en-retro-typos | space | 87 | 0.93 | 1.59 | 1.79 |
| en-held-typos | letter | 290 | 1.52 | 2.86 | 8.38 |
| en-held-typos | space | 76 | 1.01 | 1.65 | 3.16 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en | 151 | 135 | 14 | **0** | 0 | 0 | **2** | 3 | 3 |
| en-typos | 129 | 92 | 36 | **0** | 0 | 0 | **1** | 0 | 0 |
| en-r1 | 417 | 337 | 63 | **7** | 9 | 0 | **1** | 0 | 0 |
| en-r2 | 706 | 612 | 67 | **11** | 13 | 0 | **3** | 0 | 0 |
| en-1110-typos | 30 | 27 | 3 | **0** | 0 | 0 | **0** | 0 | 0 |
| en-its | 33 | 27 | 5 | **1** | 0 | 0 | **0** | 0 | 0 |
| en-retro-typos | 87 | 63 | 13 | **3** | 8 | 0 | **0** | 0 | 0 |
| en-held-typos | 76 | 72 | 3 | **1** | 0 | 0 | **0** | 0 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en | miscorrected | morning | irning | ironing |
| en | miscorrected | my | finishy | finish |
| en-held-typos | broken | wagged | wagged | danger |
| en-its | broken | wagged | wagged | danger |
| en-r1 | broken | my | My | M'y |
| en-r1 | broken | chipotle | chipotle | chiotte |
| en-r1 | broken | tbh | Tbh | Tu |
| en-r1 | broken | coworker | coworker | colorier |
| en-r1 | broken | idk | Idk | Ici |
| en-r1 | broken | ngl | Ngl | Nul |
| en-r1 | broken | texted | texted | textes |
| en-r1 | miscorrected | i'll | ill | il |
| en-r1 | missed | i'm | im | im |
| en-r1 | missed | we're | were | were |
| en-r1 | missed | start | strat | strat |
| en-r1 | missed | mom | mon | mon |
| en-r1 | missed | why | Hwy | Hwy |
| en-r1 | missed | we're | Were | Were |
| en-r1 | missed | i'm | Im | Im |
| en-r1 | missed | you're | youre | youre |
| en-r1 | missed | doing | doidn | doidn |
| en-r2 | broken | boba | boba | bons |
| en-r2 | broken | airfryer | airfryer | hairdryer |
| en-r2 | broken | tbh | Tbh | Tu |
| en-r2 | broken | ngl | ngl | nul |
| en-r2 | broken | idk | Idk | Ici |
| en-r2 | broken | brb | Brb | Ben |
| en-r2 | broken | wagged | wagged | danger |
| en-r2 | broken | texted | texted | textes |
| en-r2 | broken | coworker | coworker | colorier |
| en-r2 | broken | Its | Its | It's |
| en-r2 | broken | Hell | Hell | He'll |
| en-r2 | miscorrected | game | gme | the |
| en-r2 | miscorrected | coffee | cofee | cover |
| en-r2 | miscorrected | Hey | Hry | Try |
| en-r2 | missed | We're | Were | Were |
| en-r2 | missed | store | stor | stor |
| en-r2 | missed | milk | mil | mil |
| en-r2 | missed | car | cat | cat |
| en-r2 | missed | dog | dig | dig |
| en-r2 | missed | if | of | of |
| en-r2 | missed | our | out | out |
| en-r2 | missed | to | t | t |
| en-r2 | missed | in | n | n |
| en-r2 | missed | of | f | f |
| en-r2 | missed | on | o | o |
| en-r2 | missed | We're | Were | Were |
| en-r2 | missed | don't | dont | dont |
| en-retro-typos | broken | dont | dont | don't |
| en-retro-typos | broken | its | Its | It's |
| en-retro-typos | broken | hell | Hell | He'll |
| en-retro-typos | missed | we're | Were | Were |
| en-retro-typos | missed | you're | Your | Your |
| en-retro-typos | missed | there | Their | Their |
| en-retro-typos | missed | their | There | There |
| en-retro-typos | missed | than | then | then |
| en-retro-typos | missed | lose | loose | loose |
| en-retro-typos | missed | too | to | to |
| en-retro-typos | missed | she'd | Shed | Shed |
| en-typos | miscorrected | will | wll | well |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en | 134 | 16 (11.9%) | 27 (20.1%) | 0 (0.0%) |
| en-typos | 109 | 20 (18.3%) | 30 (27.5%) | 0 (0.0%) |
| en-r1 | 359 | 29 (8.1%) | 52 (14.5%) | 0 (0.0%) |
| en-r2 | 586 | 62 (10.6%) | 111 (18.9%) | 0 (0.0%) |
| en-1110-typos | 23 | 1 (4.3%) | 5 (21.7%) | 0 (0.0%) |
| en-its | 25 | 3 (12.0%) | 6 (24.0%) | 0 (0.0%) |
| en-retro-typos | 61 | 8 (13.1%) | 12 (19.7%) | 0 (0.0%) |
| en-held-typos | 61 | 9 (14.8%) | 13 (21.3%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

## Register of real cases (#500)

11 of 11 come out as the person meant. Each case is committed by the space bar in a field holding the text typed before it (`register.tsv`).

| lang | before | typed | expected | reported | lexicon | final | |
|---|---|---|---|---|---|---|---|
| en | send it on | whatsap | WhatsApp | whats | - | WhatsApp | right |
| en | - | Whatsap | WhatsApp | Whats | - | WhatsApp | right |
| en | my | iphon | iPhone | upon | - | iPhone | right |
| en | watch it on | youtub | YouTube | youth | - | YouTube | right |
| en | - | Youtub | YouTube | Youth | - | YouTube | right |
| en | he sent a | telegram | telegram | - | - | telegram | right |
| en | once | upon | upon | upon | - | upon | right |
| en | the | youth | youth | youth | - | youth | right |
| en | call my | phone | phone | phone | - | phone | right |
| en | call my | ihone | phone | phone | - | phone | right |
| en | - | Iphon | iPhone | Upon | - | iPhone | right |

