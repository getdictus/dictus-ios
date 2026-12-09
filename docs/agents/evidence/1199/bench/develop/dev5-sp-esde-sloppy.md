# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder)

commit: `d32922b94ba01d24bd79049323cea73e83786a74`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| es | 100 | 705 | 178 | 25.2% | 7.8% | 6.5% | 3 |
| de | 100 | 705 | 141 | 20.0% | 6.0% | 5.9% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| es | 3040 | 432 (14.2%) | 19 | 705 | 46 (6.5%) | `none` 36, `v` 8, `b` 2 |
| de | 3170 | 434 (13.7%) | 32 | 705 | 51 (7.2%) | `none` 40, `v` 8, `b` 2, `c` 1 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| es | letter | 2931 | 0.16 | 1.04 | 20.89 |
| es | space | 678 | 0.46 | 2.30 | 3.58 |
| de | letter | 3109 | 0.16 | 1.01 | 14.60 |
| de | space | 686 | 0.42 | 1.55 | 3.11 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 631 | 283 | 229 | **0** | 68 | 11 | **51** | 38 | 15 |
| de | 627 | 328 | 215 | **0** | 51 | 0 | **33** | 41 | 15 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| de | miscorrected | wann | Wsnm | Wenn |
| de | miscorrected | abgeben | abgene | abend |
| de | miscorrected | einkaufen | di | die |
| de | miscorrected | was | ws | es |
| de | miscorrected | dass | saas | das |
| de | miscorrected | komme | koe | sie |
| de | miscorrected | hat | ht | zu |
| de | miscorrected | groß | gtpss | große |
| de | miscorrected | vier | voer | hier |
| de | miscorrected | fährt | fjrt | fort |
| de | miscorrected | weiß | wisd | wird |
| de | miscorrected | rufe | euxe | eine |
| de | miscorrected | mir | machit | macht |
| de | miscorrected | heiß | heids | beide |
| de | miscorrected | heute | gwzte | hatte |
| de | miscorrected | bis | nis | uns |
| de | miscorrected | vier | ier | ihre |
| de | miscorrected | minuten | zehninuren | zeh minuten |
| de | miscorrected | weiß | eeisd | weise |
| de | miscorrected | ins | ine | in |
| de | miscorrected | sehr | decr | der |
| de | miscorrected | heiß | heiss | heiße |
| de | miscorrected | glück | glü | gib |
| de | miscorrected | verloren | verlirr | verlöre |
| de | miscorrected | nach | bxh | ich |
| de | miscorrected | komme | ime | in |
| de | miscorrected | geburtstag | gd | es |
| de | miscorrected | schuhe | huhd | hund |
| de | miscorrected | personen | oesonen | keinen |
| de | miscorrected | bericht | berixh | bereich |
| de | miscorrected | abgeben | abte | aber |
| de | miscorrected | heiß | hwiss | hause |
| de | miscorrected | ihrem | ijr | ihr |
| de | missed | einkaufen | kaufen | kaufen |
| de | missed | meine | mein | mein |
| de | missed | mach | nach | nach |
| de | missed | mich | mi | mi |
| de | missed | ins | ina | ina |
| de | missed | gehen | gegen | gegen |
| de | missed | so | do | do |
| de | missed | ihrem | ihre | ihre |
| de | missed | wann | San | San |
| de | missed | den | dem | dem |
| de | missed | noch | och | och |
| de | missed | ich | u | u |
| de | missed | ich | h | h |
| de | missed | meine | mei | mei |
| de | missed | meine | e | e |
| de | missed | an | am | am |
| de | missed | sehr | ehr | ehr |
| de | missed | schönes | s | s |
| de | missed | schönes | es | es |
| de | missed | müssen | Sieüwsem | Sieüwsem |
| de | missed | ich | I | I |
| de | missed | den | de | de |
| de | missed | mir | mit | mit |
| de | missed | an | am | am |
| de | missed | glück | k | k |
| de | missed | sie | Die | Die |
| de | missed | paar | pat | pat |
| de | missed | ich | I | I |
| de | missed | ich | h | h |
| de | missed | wann | Wa | Wa |
| de | missed | wann | n | n |
| de | missed | muss | nuss | nuss |
| de | missed | den | dem | dem |
| de | missed | gehen | gegen | gegen |
| de | missed | zeit | zeig | zeig |
| de | missed | mich | noch | noch |
| de | missed | an | a | a |
| de | missed | gehen | gehe | gehe |
| de | missed | so | do | do |
| de | missed | geburtstag | urtdtag | urtdtag |
| de | missed | müssen | müsse | müsse |
| de | missed | schuhe | s | s |
| de | missed | minuten | paarinuten | paarinuten |
| de | missed | werde | werfe | werfe |
| de | missed | muss | Wannus | Wannus |
| de | missed | abgeben | en | en |
| de | missed | ich | i | i |
| de | missed | ich | h | h |
| de | missed | an | n | n |
| de | missed | es | E | E |
| de | missed | sehr | seh | seh |
| de | glued | einen tisch | einentiscv | eine tisch |
| de | glued | weiß noch | weisanich | weisanich |
| de | glued | nach hause | nachzaus | nach haus |
| de | glued | ist zeit | ustzekt | uhrzeit |
| de | glued | mich an | han | han |
| de | glued | ich liebe | Ichkiebe | Schiebe |
| de | glued | wir haben glück | Wirhabenclück | Wirhabenclück |
| de | glued | ein paar minuten | winoaarvminutrn | winoaarvminutrn |
| de | glued | muss ich | issich | sich |
| de | glued | du mit | dumig | damit |
| de | glued | verloren habe | verlorrnvhabe | verlorrnvhabe |
| de | glued | ins kino | inakino | anakin |
| de | glued | wir haben | Eirhaben | Vorhaben |
| de | glued | sie hat | Siejat | Siehst |
| de | glued | ich komme | hvkomme | bekomme |
| de | glued | personen bestellt | oersonenbestellt | oersonenbestellt |
| de | glued | bitte mach | Bittemaxh | Bitte ach |
| de | glued | der stadt | ddrstadt | vorstadt |
| de | glued | heute morgen | heutemogw | heute oh |
| de | glued | der zug | Seruug | Fertig |
| de | glued | für das | fürfa | fürfa |
| de | glued | sie müssen | Siempssen | Sie essen |
| de | glued | dich morgen | dicgmotgen | dicgmotgen |
| de | glued | kino zu | kinotu | kino |
| de | glued | montag im | nächstenobzagvi | nächstenobzagvi |
| de | glued | bett bleiben | bettbmeiven | bett meinen |
| es | miscorrected | estación | estacii | estadio |
| es | miscorrected | haremos | hareks | harris |
| es | miscorrected | entregar | tregar | fregar |
| es | miscorrected | comprar | cprar | cobrar |
| es | miscorrected | preparando | prlara | prepara |
| es | miscorrected | podrías | Podeis | Podéis |
| es | miscorrected | nombre | bre | abre |
| es | miscorrected | llamaré | lamare | la are |
| es | miscorrected | llegué | lehue | pegue |
| es | miscorrected | minuto | nibuyo | ni uno |
| es | miscorrected | llamo | kkmo | como |
| es | miscorrected | mesa | unaeea | manera |
| es | miscorrected | entregar | ejtegar | enterar |
| es | miscorrected | café | afe | que |
| es | miscorrected | está | wats | esta |
| es | miscorrected | ocupada | ochpad | ocupado |
| es | miscorrected | llegue | quegue | juegue |
| es | miscorrected | llegué | legue | llegue |
| es | miscorrected | sé | ze | zé |
| es | miscorrected | qué | qys | que |
| es | miscorrected | llamo | lml | lo |
| es | miscorrected | mesa | unaesa | unas |
| es | miscorrected | mañana | Manja | Manos |
| es | miscorrected | taza | taq | tan |
| es | miscorrected | podrías | Podruaa | Podría |
| es | miscorrected | mañana | laanan | llaman |
| es | miscorrected | estará | watars | waters |
| es | miscorrected | qué | Qhe | Que |
| es | miscorrected | película | icula | igual |
| es | miscorrected | mañana | Manam | Manan |
| es | miscorrected | hermana | getmana | get ana |
| es | miscorrected | ocupada | ocupad | ocupar |
| es | miscorrected | cena | cen | en |
| es | miscorrected | tarde | trde | tres |
| es | miscorrected | llegué | llevye | llegue |
| es | miscorrected | estación | wsta | está |
| es | miscorrected | estación | ion | con |
| es | miscorrected | casi | Faso | Caso |
| es | miscorrected | están | ezta | está |
| es | miscorrected | estará | edtr | este |
| es | miscorrected | minuto | uninuyo | uni uno |
| es | miscorrected | semana | sem | se |
| es | miscorrected | estaré | estre | este |
| es | miscorrected | intención | ion | con |
| es | miscorrected | qué | Quw | Que |
| es | miscorrected | nueva | nue | que |
| es | miscorrected | taza | tazs | tasa |
| es | miscorrected | café | afe | que |
| es | miscorrected | está | eats | esta |
| es | miscorrected | ocupada | upads | para |
| es | miscorrected | número | nwro | pero |
| es | missed | está | esta | esta |
| es | missed | a | s | s |
| es | missed | minutos | cincoknutps | cincoknutps |
| es | missed | casi | Csi | Csi |
| es | missed | sé | z | z |
| es | missed | qué | que | que |
| es | missed | mañana | ma | ma |
| es | missed | mañana | ana | ana |
| es | missed | de | se | se |
| es | missed | qué | Que | Que |
| es | missed | la | l | l |
| es | missed | entregar | e | e |
| es | missed | está | est | est |
| es | missed | preparando | so | so |
| es | missed | darme | de | de |
| es | missed | nombre | no | no |
| es | missed | de | d | d |
| es | missed | mi | I | I |
| es | missed | está | est | est |
| es | missed | el | E | E |
| es | missed | el | e | e |
| es | missed | lunes | unes | unes |
| es | missed | a | s | s |
| es | missed | te | Re | Re |
| es | missed | ir | r | r |
| es | missed | hace | ha | ha |
| es | missed | hace | e | e |
| es | missed | qué | Que | Que |
| es | missed | cena | vena | vena |
| es | missed | a | s | s |
| es | missed | había | ha | ha |
| es | missed | había | ia | ia |
| es | missed | la | L | L |
| es | missed | el | w | w |
| es | missed | qué | Que | Que |
| es | missed | tu | ru | ru |
| es | missed | número | nero | nero |
| es | missed | apartamento | apartame | apartame |
| es | missed | apartamento | to | to |
| es | missed | está | esta | esta |
| es | missed | llegué | cuandogue | cuandogue |
| es | missed | las | Ls | Ls |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | lunes | unes | unes |
| es | missed | trabajo | rtabjp | rtabjp |
| es | missed | nos | os | os |
| es | missed | es | s | s |
| es | missed | está | esta | esta |
| es | missed | tu | ti | ti |
| es | missed | te | Ge | Ge |
| es | missed | el | E | E |
| es | missed | a | s | s |
| es | missed | la | l | l |
| es | missed | la | l | l |
| es | missed | mesa | mes | mes |
| es | missed | aquí | qui | qui |
| es | missed | todavía | Toda | Toda |
| es | missed | todavía | oa | oa |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | semana | a | a |
| es | missed | tengo | Te | Te |
| es | missed | tengo | go | go |
| es | missed | intención | inten | inten |
| es | missed | una | un | un |
| es | missed | nueva | z | z |
| es | missed | ocupada | k | k |
| es | glued | te llamaré | Tellare | Tellare |
| es | glued | llegué a | llegueva | llegue a |
| es | glued | el médico | Dlmedici | Medici |
| es | glued | estaré ocupado | estareocupado | estareocupado |
| es | glued | tengo intención | Tengointencion | Te contención |
| es | glued | minutos de la | minutpsvdela | minutpsvdela |
| es | glued | sé qué | seque | seque |
| es | glued | desde el | desdwel | desde |
| es | glued | tengo intención | Tengointemcion | Tengointemcion |
| es | glued | tu número | tunumero | número |
| es | glued | de la | dela | dela |
| es | glued | he terminado | beterminadi | determinado |
| es | glued | mañana si | manansai | mana sai |
| es | glued | hace buen | hacevbuen | hacevbuen |
| es | glued | llamaré mañana | llwmarevmsnans | llwmarevmsnans |
| es | glued | la mesa | lmesa | mesa |
| es | glued | aquí en | aqjien | a quien |
| es | glued | mañana desde | nananadesde | nana desde |
| es | glued | intención de | intejcionxe | intenciones |
| es | glued | ir mañana si | irmsnanavsu | irmsnanavsu |
| es | glued | apartamento está | apattamentoesta | apartamento esta |
| es | glued | mañana desde el | ananadrsdeel | ananadrsdeel |
| es | glued | de mi | di | di |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| es | 573 | 73 (12.7%) | 120 (20.9%) | 0 (0.0%) |
| de | 574 | 51 (8.9%) | 93 (16.2%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

