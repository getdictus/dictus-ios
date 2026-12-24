# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, bilingual check, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `63e2b59a465488d4d81038853f856031ca890cb4`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en | 20 | 157 | 3 | 1.9% | 0.7% | 0.7% | 0 |
| en-typos | 20 | 129 | 1 | 0.8% | 0.2% | 0.2% | 0 |
| en-r1 | 58 | 417 | 15 | 3.6% | 1.1% | 1.1% | 0 |
| en-r2 | 120 | 706 | 27 | 3.8% | 1.1% | 1.1% | 0 |
| en-1110-typos | 7 | 30 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| en-its | 8 | 33 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| en-retro-typos | 26 | 87 | 11 | 12.6% | 3.6% | 3.6% | 0 |
| en-held-typos | 15 | 76 | 0 | 0.0% | 0.0% | 0.0% | 0 |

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
| en | 629 | 19 (3.0%) | 1 | 157 | 3 (1.9%) | `none` 2, `v` 1 |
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
| en | letter | 628 | 1.66 | 3.84 | 70.47 |
| en | space | 155 | 0.92 | 2.93 | 5.80 |
| en-typos | letter | 491 | 2.42 | 10.15 | 500.92 |
| en-typos | space | 129 | 1.19 | 5.17 | 37.96 |
| en-r1 | letter | 1616 | 1.51 | 2.98 | 25.27 |
| en-r1 | space | 417 | 0.94 | 3.58 | 11.18 |
| en-r2 | letter | 2728 | 1.43 | 2.60 | 8.82 |
| en-r2 | space | 706 | 0.86 | 2.53 | 6.33 |
| en-1110-typos | letter | 112 | 1.50 | 2.74 | 6.90 |
| en-1110-typos | space | 30 | 0.56 | 3.40 | 3.42 |
| en-its | letter | 128 | 1.41 | 2.77 | 6.61 |
| en-its | space | 33 | 0.94 | 1.64 | 4.49 |
| en-retro-typos | letter | 317 | 1.51 | 2.76 | 7.86 |
| en-retro-typos | space | 87 | 0.85 | 1.29 | 1.40 |
| en-held-typos | letter | 290 | 1.43 | 2.84 | 9.16 |
| en-held-typos | space | 76 | 0.95 | 1.50 | 4.10 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en | 151 | 136 | 14 | **0** | 1 | 0 | **0** | 3 | 3 |
| en-typos | 129 | 92 | 36 | **0** | 0 | 0 | **1** | 0 | 0 |
| en-r1 | 417 | 338 | 64 | **6** | 8 | 0 | **1** | 0 | 0 |
| en-r2 | 706 | 614 | 65 | **9** | 15 | 0 | **3** | 0 | 0 |
| en-1110-typos | 30 | 27 | 3 | **0** | 0 | 0 | **0** | 0 | 0 |
| en-its | 33 | 28 | 5 | **0** | 0 | 0 | **0** | 0 | 0 |
| en-retro-typos | 87 | 63 | 13 | **3** | 8 | 0 | **0** | 0 | 0 |
| en-held-typos | 76 | 73 | 3 | **0** | 0 | 0 | **0** | 0 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en | missed | morning | thursdayirning | thursdayirning |
| en-r1 | broken | my | My | M'y |
| en-r1 | broken | chipotle | chipotle | chiotte |
| en-r1 | broken | tbh | Tbh | Tu |
| en-r1 | broken | idk | Idk | Ici |
| en-r1 | broken | ngl | Ngl | Nul |
| en-r1 | broken | texted | texted | textes |
| en-r1 | miscorrected | i'll | ill | il |
| en-r1 | missed | i'm | im | im |
| en-r1 | missed | we're | were | were |
| en-r1 | missed | start | strat | strat |
| en-r1 | missed | mom | mon | mon |
| en-r1 | missed | at | st | st |
| en-r1 | missed | why | Hwy | Hwy |
| en-r1 | missed | we're | Were | Were |
| en-r1 | missed | doing | doidn | doidn |
| en-r2 | broken | boba | boba | bon |
| en-r2 | broken | airfryer | airfryer | hairdryer |
| en-r2 | broken | tbh | Tbh | Tu |
| en-r2 | broken | ngl | ngl | nul |
| en-r2 | broken | idk | Idk | Ici |
| en-r2 | broken | brb | Brb | Ben |
| en-r2 | broken | texted | texted | textes |
| en-r2 | broken | Its | Its | It's |
| en-r2 | broken | Hell | Hell | He'll |
| en-r2 | miscorrected | coffee | cofee | cover |
| en-r2 | miscorrected | land | lamd | lame |
| en-r2 | miscorrected | Hey | Hry | Try |
| en-r2 | missed | We're | Were | Were |
| en-r2 | missed | store | stor | stor |
| en-r2 | missed | milk | mil | mil |
| en-r2 | missed | car | cat | cat |
| en-r2 | missed | dog | dig | dig |
| en-r2 | missed | at | st | st |
| en-r2 | missed | if | of | of |
| en-r2 | missed | our | out | out |
| en-r2 | missed | to | t | t |
| en-r2 | missed | in | n | n |
| en-r2 | missed | of | f | f |
| en-r2 | missed | on | o | o |
| en-r2 | missed | We're | Were | Were |
| en-r2 | missed | is | ia | ia |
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
| en-r1 | 359 | 29 (8.1%) | 53 (14.8%) | 0 (0.0%) |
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

