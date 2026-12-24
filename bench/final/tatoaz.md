# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| en-tato1 | 150 | 1199 | 60 | 5.0% | 1.4% | 1.4% | 0 |
| en-tato2 | 150 | 1194 | 60 | 5.0% | 1.4% | 1.4% | 0 |
| en-tato3 | 150 | 1204 | 50 | 4.2% | 1.2% | 1.2% | 2 |
| en-tato4 | 150 | 1238 | 52 | 4.2% | 1.1% | 1.1% | 1 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en-tato1 | 5 | 5 | 0 |
| en-tato2 | 12 | 12 | 0 |
| en-tato3 | 5 | 5 | 0 |
| en-tato4 | 13 | 13 | 0 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| en-tato1 | 4981 | 169 (3.4%) | 3 | 1199 | 10 (0.8%) | `none` 9, `v` 1 |
| en-tato2 | 4926 | 133 (2.7%) | 4 | 1194 | 14 (1.2%) | `none` 13, `v` 1 |
| en-tato3 | 5048 | 158 (3.1%) | 8 | 1204 | 22 (1.8%) | `none` 20, `v` 2 |
| en-tato4 | 5247 | 138 (2.6%) | 3 | 1238 | 17 (1.4%) | `none` 15, `v` 2 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| en-tato1 | letter | 4967 | 1.48 | 2.39 | 90.65 |
| en-tato1 | space | 1192 | 0.40 | 1.33 | 3.17 |
| en-tato2 | letter | 4916 | 1.52 | 2.56 | 5.29 |
| en-tato2 | space | 1184 | 0.42 | 1.41 | 3.73 |
| en-tato3 | letter | 5041 | 1.55 | 2.57 | 13.39 |
| en-tato3 | space | 1190 | 0.46 | 1.46 | 3.40 |
| en-tato4 | letter | 5239 | 1.47 | 2.33 | 12.30 |
| en-tato4 | space | 1224 | 0.40 | 1.28 | 10.04 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| en-tato1 | 1180 | 1012 | 120 | **16** | 20 | 0 | **12** | 8 | 6 |
| en-tato2 | 1168 | 1023 | 94 | **26** | 20 | 0 | **5** | 14 | 10 |
| en-tato3 | 1164 | 1007 | 118 | **16** | 13 | 0 | **10** | 20 | 16 |
| en-tato4 | 1210 | 1068 | 103 | **16** | 16 | 0 | **7** | 11 | 6 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en-tato1 | broken | ziri | Ziri | Sir |
| en-tato1 | broken | rima | rima | roman |
| en-tato1 | broken | he'll | he'll | hell |
| en-tato1 | broken | ziri | Ziri | Air |
| en-tato1 | broken | maruzen | maruzen | maureen |
| en-tato1 | broken | i'm | i'm | I |
| en-tato1 | broken | it's | It's | Its |
| en-tato1 | broken | tatoeba | tatoeba | tatiana |
| en-tato1 | broken | ziri | Ziri | Air |
| en-tato1 | broken | you'd | you'd | you |
| en-tato1 | broken | skura | skura | sura |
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
| en-tato3 | broken | ziri | ziri | air |
| en-tato3 | broken | samin | Samin | Salon |
| en-tato3 | broken | skura | skura | sura |
| en-tato3 | broken | rima | rima | roman |
| en-tato3 | broken | mennad | Mennad | Me and |
| en-tato3 | broken | masaru | Masaru | Massey |
| en-tato3 | broken | mennad | Mennad | Me and |
| en-tato3 | broken | rima | rima | roman |
| en-tato3 | broken | ziri | Ziri | Air |
| en-tato3 | broken | rima | rima | roman |
| en-tato3 | broken | skura | skura | sura |
| en-tato3 | broken | i'd | I'd | If |
| en-tato3 | broken | father's | father's | fathers |
| en-tato3 | broken | ziri | Ziri | Air |
| en-tato3 | broken | i'll | i'll | will |
| en-tato3 | broken | they'd | they'd | they |
| en-tato3 | miscorrected | sami | Sqmi | Semi |
| en-tato3 | miscorrected | figured | figurzd | figures |
| en-tato3 | miscorrected | raccoon | rac | arc |
| en-tato3 | miscorrected | raccoon | pon | pin |
| en-tato3 | miscorrected | damiano | Damjano | Damian |
| en-tato3 | miscorrected | not | ot | to |
| en-tato3 | miscorrected | oleg | Okeg | Okay |
| en-tato3 | miscorrected | cherry | herry | jerry |
| en-tato3 | miscorrected | whose | xhose | those |
| en-tato3 | miscorrected | didn't | didnnt | riding |
| en-tato3 | missed | has | haq | Haq |
| en-tato3 | missed | punishment | punishme't | punishme't |
| en-tato3 | missed | standing | sta | sta |
| en-tato3 | missed | standing | ding | ding |
| en-tato3 | missed | light | might | might |
| en-tato3 | missed | yanni | Yan | Yan |
| en-tato3 | missed | yanni | i | I |
| en-tato3 | missed | an | a | a |
| en-tato3 | missed | an | a | a |
| en-tato3 | missed | why | hy | hy |
| en-tato3 | missed | out | put | put |
| en-tato3 | missed | you've | you'vr | you'vr |
| en-tato3 | missed | in | on | on |
| en-tato3 | glued | yanni and | Yanniand | Yanniand |
| en-tato3 | glued | not born | notbprn | not pen |
| en-tato3 | glued | baths more | bathsmore | bathsmore |
| en-tato3 | glued | you can't | ypuvcan't | ypuvcan't |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | skura | skura | sura |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | rima | rima | time |
| en-tato4 | broken | nuja | nuja | nina |
| en-tato4 | broken | i'd | I'd | If |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | rima | rima | time |
| en-tato4 | broken | ziri | Ziri | Air |
| en-tato4 | broken | skura | skura | sura |
| en-tato4 | broken | student's | student's | students |
| en-tato4 | broken | mennad | Mennad | Me and |
| en-tato4 | broken | ziri | Ziri | Sir |
| en-tato4 | broken | let's | Let's | Lets |
| en-tato4 | broken | god's | god's | gods |
| en-tato4 | miscorrected | ziri | Zifi | Wifi |
| en-tato4 | miscorrected | have | hve | he |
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
| en-tato1 | 1040 | 120 (11.5%) | 218 (21.0%) | 0 (0.0%) |
| en-tato2 | 1032 | 128 (12.4%) | 220 (21.3%) | 0 (0.0%) |
| en-tato3 | 1034 | 147 (14.2%) | 240 (23.2%) | 0 (0.0%) |
| en-tato4 | 1075 | 126 (11.7%) | 222 (20.7%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

