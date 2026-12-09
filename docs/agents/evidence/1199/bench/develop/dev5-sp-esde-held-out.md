# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder)

commit: `d32922b94ba01d24bd79049323cea73e83786a74`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| es | 200 | 1410 | 112 | 7.9% | 1.9% | 1.0% | 1 |
| de | 200 | 1410 | 34 | 2.4% | 0.6% | 0.6% | 1 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| es | 6080 | 177 (2.9%) | 6 | 1410 | 19 (1.3%) | `none` 18, `v` 1 |
| de | 6340 | 185 (2.9%) | 4 | 1410 | 23 (1.6%) | `none` 21, `v` 2 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| es | letter | 6047 | 0.15 | 1.03 | 16.37 |
| es | space | 1397 | 0.40 | 1.37 | 3.64 |
| de | letter | 6330 | 0.15 | 0.96 | 11.71 |
| de | space | 1391 | 0.39 | 1.21 | 3.11 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 1378 | 973 | 311 | **0** | 74 | 52 | **20** | 15 | 7 |
| de | 1371 | 1174 | 170 | **0** | 19 | 0 | **8** | 17 | 13 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| de | miscorrected | vier | viee | hier |
| de | miscorrected | fährt | hrz | hat |
| de | miscorrected | mir | mur | nur |
| de | miscorrected | ruf | Tuf | Tut |
| de | miscorrected | tasse | tase | dass |
| de | miscorrected | gehen | grgen | gegen |
| de | miscorrected | bett | dtt | der |
| de | miscorrected | bericht | vericht | gericht |
| de | missed | paar | par | par |
| de | missed | ich | Och | Och |
| de | missed | an | ab | ab |
| de | missed | wir | Wie | Wie |
| de | missed | sie | Die | Die |
| de | missed | wenn | wen | wen |
| de | missed | es | e | e |
| de | missed | sehr | ehr | ehr |
| de | missed | heiß | heows | heows |
| de | missed | zug | zig | zig |
| de | missed | komme | ko | ko |
| de | missed | komme | me | me |
| de | missed | bleiben | blei | blei |
| de | missed | bleiben | en | en |
| de | missed | dich | doch | doch |
| de | missed | ruf | Rif | Rif |
| de | missed | uns | ins | ins |
| de | missed | zug | zig | zig |
| de | missed | bis | bi | bi |
| de | glued | heute nicht | heutenicgt | heute ich |
| de | glued | mir einkaufen | mireinkaufen | mireinkaufen |
| de | glued | in zehn | omzehn | zehn |
| de | glued | haben glück | habenglück | habe glück |
| es | miscorrected | taza | taa | ata |
| es | miscorrected | qué | Qye | Que |
| es | miscorrected | mañana | llamaréanana | lla arianna |
| es | miscorrected | mañana | mqbna | magna |
| es | miscorrected | mañana | anana | a nana |
| es | miscorrected | sé | ss | se |
| es | miscorrected | qué | Qye | Que |
| es | miscorrected | llegué | legue | llegue |
| es | miscorrected | qué | wue | que |
| es | miscorrected | llamaré | lamare | la are |
| es | miscorrected | qué | wue | que |
| es | miscorrected | llaves | laces | haces |
| es | miscorrected | semana | sema | seña |
| es | miscorrected | buen | vuen | vu en |
| es | miscorrected | mesa | laesa | pasa |
| es | miscorrected | mañana | anana | a nana |
| es | miscorrected | intención | tencion | atención |
| es | miscorrected | dar | dsr | ser |
| es | miscorrected | esta | esya | está |
| es | miscorrected | nueva | nue | que |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | llaves | laves | laves |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | estaré | estate | estate |
| es | missed | te | Ye | Ye |
| es | missed | qué | Que | Que |
| es | missed | está | esta | esta |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | está | esta | esta |
| es | missed | te | Re | Re |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | qué | Que | Que |
| es | missed | está | esta | esta |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | qué | que | que |
| es | missed | está | esta | esta |
| es | missed | sé | se | se |
| es | missed | el | l | l |
| es | missed | ir | jr | jr |
| es | missed | qué | Que | Que |
| es | missed | el | e | e |
| es | missed | café | cage | cage |
| es | missed | está | esta | esta |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | sé | se | se |
| es | missed | qué | Que | Que |
| es | missed | el | e | e |
| es | missed | está | esta | esta |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | la | a | a |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | semana | a | a |
| es | missed | esta | est | est |
| es | missed | qué | Que | Que |
| es | missed | está | esta | esta |
| es | missed | cena | vena | vena |
| es | missed | y | t | t |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | si | di | di |
| es | missed | buen | burn | burn |
| es | missed | qué | Que | Que |
| es | missed | está | esta | esta |
| es | missed | la | l | l |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | casi | Caso | Caso |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | intención | i | i |
| es | missed | qué | Que | Que |
| es | missed | está | esta | esta |
| es | missed | llegué | llegue | llegue |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | qué | Que | Que |
| es | missed | nueva | a | a |
| es | missed | taza | a | a |
| es | missed | está | esta | esta |
| es | missed | número | nero | nero |
| es | glued | por la | orla | oral |
| es | glued | están sobre | estanvsovrw | esta sobre |
| es | glued | me gustaría | Egustaria | Gustaría |
| es | glued | mañana voy | Mananavoy | Mana voy |
| es | glued | la mañana | lamanana | mañana |
| es | glued | una mesa | unamesa | una esa |
| es | glued | ocupada preparando | ocupadapreparando | ocupadapreparando |
| es | glued | cenar esta | cenaresya | ce apesta |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| es | 1197 | 174 (14.5%) | 268 (22.4%) | 0 (0.0%) |
| de | 1192 | 125 (10.5%) | 216 (18.1%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

