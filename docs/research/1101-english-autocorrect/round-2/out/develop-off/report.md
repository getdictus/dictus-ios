# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain)

commit: `4e29e82f01d729545f3804cf343ab7e156ce5371`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-us | 120 | 706 | 43 | 6.1% | 1.5% | 1.5% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-us | 10 | 0 | 10 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-us | 2728 | 0 (0.0%) | 0 | 706 | 0 (0.0%) | - |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-us | letter | 2728 | 1.49 | 2.73 | 419.43 |
| en-us | space | 706 | 0.08 | 1.04 | 3.81 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-us | 706 | 614 | 49 | **9** | 31 | 0 | **3** | 0 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-us | broken | Venmo | venmo | venom |
| en-us | broken | boba | boba | bona |
| en-us | broken | airfryer | airfryer | hairdryer |
| en-us | broken | tbh | Tbh | Thb |
| en-us | broken | idk | Idk | Idl |
| en-us | broken | brb | Brb | Ben |
| en-us | broken | texted | texted | tested |
| en-us | broken | coworker | coworker | coworkers |
| en-us | broken | Its | Its | It's |
| en-us | miscorrected | game | gme | the |
| en-us | miscorrected | works | worls | world |
| en-us | miscorrected | Hey | Hry | Try |
| en-us | missed | won't | wont | wont |
| en-us | missed | I'd | Id | Id |
| en-us | missed | We'll | Well | Well |
| en-us | missed | We're | Were | Were |
| en-us | missed | Let's | Lets | Lets |
| en-us | missed | it's | its | its |
| en-us | missed | we'll | well | well |
| en-us | missed | she'll | shell | shell |
| en-us | missed | store | stor | stor |
| en-us | missed | milk | mil | mil |
| en-us | missed | fun | funn | funn |
| en-us | missed | coffee | cofee | cofee |
| en-us | missed | Happy | Hapy | Hapy |
| en-us | missed | it's | its | its |
| en-us | missed | car | cat | cat |
| en-us | missed | dog | dig | dig |
| en-us | missed | to | ro | ro |
| en-us | missed | at | st | st |
| en-us | missed | in | jn | jn |
| en-us | missed | if | of | of |
| en-us | missed | our | out | out |
| en-us | missed | is | ia | ia |
| en-us | missed | do | fo | fo |
| en-us | missed | to | t | t |
| en-us | missed | in | n | n |
| en-us | missed | of | f | f |
| en-us | missed | on | o | o |
| en-us | missed | We're | Were | Were |
| en-us | missed | Let's | Lets | Lets |
| en-us | missed | if | fi | fi |
| en-us | missed | is | ia | ia |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| en-us | 586 | 61 (10.4%) | 105 (17.9%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

