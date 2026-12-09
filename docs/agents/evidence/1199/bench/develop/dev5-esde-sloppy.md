# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain)

commit: `d32922b94ba01d24bd79049323cea73e83786a74`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| es | 100 | 705 | 227 | 32.2% | 10.1% | 8.6% | 5 |
| de | 100 | 705 | 187 | 26.5% | 7.6% | 7.5% | 1 |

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
| es | letter | 2931 | 0.16 | 1.05 | 18.21 |
| es | space | 678 | 0.14 | 2.12 | 3.15 |
| de | letter | 3109 | 0.16 | 1.00 | 14.74 |
| de | space | 686 | 0.14 | 1.75 | 2.91 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 631 | 283 | 203 | **0** | 91 | 11 | **54** | 38 | 4 |
| de | 627 | 328 | 192 | **0** | 72 | 0 | **35** | 41 | 4 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| de | miscorrected | morgen | mogem | mögen |
| de | miscorrected | wann | Wsnm | Wenn |
| de | miscorrected | abgeben | abgene | abend |
| de | miscorrected | was | ws | es |
| de | miscorrected | komme | koe | sie |
| de | miscorrected | hat | ht | zu |
| de | miscorrected | groß | gtpss | cross |
| de | miscorrected | vier | voer | hier |
| de | miscorrected | fährt | fjrt | fort |
| de | miscorrected | weiß | wisd | wird |
| de | miscorrected | rufe | euxe | eine |
| de | miscorrected | mir | machit | macht |
| de | miscorrected | heiß | heids | beide |
| de | miscorrected | heute | gwzte | hatte |
| de | miscorrected | diese | Duese | Düse |
| de | miscorrected | minuten | zehninuren | zeh minuten |
| de | miscorrected | weiß | eeisd | reise |
| de | miscorrected | ins | ine | in |
| de | miscorrected | sehr | decr | der |
| de | miscorrected | glück | glü | gib |
| de | miscorrected | eine | wume | wie |
| de | miscorrected | verloren | verlirr | verlier |
| de | miscorrected | nach | bxh | ich |
| de | miscorrected | komme | ime | und |
| de | miscorrected | geburtstag | gd | es |
| de | miscorrected | schuhe | huhd | hund |
| de | miscorrected | vier | voer | hier |
| de | miscorrected | personen | oesonen | keinen |
| de | miscorrected | zug | zuf | zur |
| de | miscorrected | abgeben | abte | aber |
| de | miscorrected | tasse | zaase | hasse |
| de | miscorrected | regnet | fegnt | fehlt |
| de | miscorrected | heiß | hwiss | hause |
| de | miscorrected | uns | jns | und |
| de | miscorrected | ihrem | ijr | ihr |
| de | missed | den | yen | yen |
| de | missed | du | fu | fu |
| de | missed | einkaufen | di | di |
| de | missed | einkaufen | kaufen | kaufen |
| de | missed | es | Ds | Ds |
| de | missed | meine | mein | mein |
| de | missed | mach | nach | nach |
| de | missed | mich | mi | mi |
| de | missed | ins | ina | ina |
| de | missed | zu | zi | zi |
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
| de | missed | bis | nis | nis |
| de | missed | im | il | il |
| de | missed | ich | I | I |
| de | missed | der | Dee | Dee |
| de | missed | vier | ier | ier |
| de | missed | in | on | on |
| de | missed | den | de | de |
| de | missed | mir | mit | mit |
| de | missed | an | am | am |
| de | missed | das | dad | dad |
| de | missed | glück | k | k |
| de | missed | sie | Die | Die |
| de | missed | paar | pat | pat |
| de | missed | ich | I | I |
| de | missed | ich | h | h |
| de | missed | wann | Wa | Wa |
| de | missed | wann | n | n |
| de | missed | muss | nuss | nuss |
| de | missed | den | dem | dem |
| de | missed | du | xu | xu |
| de | missed | gehen | gegen | gegen |
| de | missed | zeit | zeig | zeig |
| de | missed | mich | noch | noch |
| de | missed | an | a | a |
| de | missed | kino | lino | lino |
| de | missed | gehen | gehe | gehe |
| de | missed | so | do | do |
| de | missed | geburtstag | urtdtag | urtdtag |
| de | missed | müssen | müsse | müsse |
| de | missed | in | un | un |
| de | missed | schuhe | s | s |
| de | missed | minuten | paarinuten | paarinuten |
| de | missed | verspätung | versütung | versütung |
| de | missed | werde | werfe | werfe |
| de | missed | der | Det | Det |
| de | missed | muss | Wannus | Wannus |
| de | missed | ich | och | och |
| de | missed | bericht | berixh | berixh |
| de | missed | abgeben | en | en |
| de | missed | ich | i | i |
| de | missed | ich | h | h |
| de | missed | ich | och | och |
| de | missed | an | n | n |
| de | missed | es | E | E |
| de | missed | sehr | seh | seh |
| de | missed | dass | dads | dads |
| de | missed | sie | Sue | Sue |
| de | glued | ich komme | Ichvkomme | Ichvkomme |
| de | glued | einen tisch | einentiscv | eine tisch |
| de | glued | für vier | fürvier | turnier |
| de | glued | ich werde | Icjwerde | Icjwerde |
| de | glued | weiß noch | weisanich | weisanich |
| de | glued | nach hause | nachzaus | nachhause |
| de | glued | ist zeit | ustzekt | uhrzeit |
| de | glued | mich an | han | han |
| de | glued | ich liebe | Ichkiebe | Schiebe |
| de | glued | ist sehr | istsehr | ostsee |
| de | glued | wir haben glück | Wirhabenclück | Wirhabenclück |
| de | glued | eine wohnung | einewphnunc | einewphnunc |
| de | glued | ich komme | Icvjomme | Icvjomme |
| de | glued | ein paar minuten | winoaarvminutrn | winoaarvminutrn |
| de | glued | habe einen | vabeeinen | vabeeinen |
| de | glued | tisch für | tischfür | tischler |
| de | glued | muss ich | issich | sich |
| de | glued | du mit | dumig | damit |
| de | glued | verloren habe | verlorrnvhabe | verlorrnvhabe |
| de | glued | ins kino | inakino | anakin |
| de | glued | wir haben | Eirhaben | Vorhaben |
| de | glued | sie hat | Siejat | Siehst |
| de | glued | ich komme | hvkomme | bekomme |
| de | glued | ich habe | Ighgabe | Ighgabe |
| de | glued | personen bestellt | oersonenbestellt | oersonenbestellt |
| de | glued | bitte mach | Bittemaxh | Bitte ach |
| de | glued | der stadt | ddrstadt | vorstadt |
| de | glued | heute morgen | heutemogw | heute oh |
| de | glued | der zug | Seruug | Fertig |
| de | glued | für das | fürfa | fürfa |
| de | glued | liebe es | kiebees | lieber |
| de | glued | sie müssen | Siempssen | Sie essen |
| de | glued | dich morgen | dicgmotgen | dicgmotgen |
| de | glued | kino zu | kinotu | kino |
| de | glued | heute nicht | heutevnicht | heutevnicht |
| de | glued | montag im | nächstenobzagvi | nächstenobzagvi |
| de | glued | bett bleiben | bettbmeiven | bett meinen |
| es | miscorrected | estación | estacii | estadio |
| es | miscorrected | haremos | hareks | harris |
| es | miscorrected | entregar | tregar | fregar |
| es | miscorrected | preparando | prlara | plata |
| es | miscorrected | podrías | Podeis | Podéis |
| es | miscorrected | nombre | bre | te |
| es | miscorrected | llamaré | lamare | la are |
| es | miscorrected | llegué | lehue | pegue |
| es | miscorrected | minuto | nibuyo | ni uno |
| es | miscorrected | llamo | kkmo | como |
| es | miscorrected | dar | sar | ser |
| es | miscorrected | mesa | unaeea | manera |
| es | miscorrected | entregar | ejtegar | enterar |
| es | miscorrected | café | afe | que |
| es | miscorrected | está | wats | esta |
| es | miscorrected | darme | drme | deme |
| es | miscorrected | llegue | quegue | juegue |
| es | miscorrected | llamaré | llamarw | llamas |
| es | miscorrected | llegué | legue | pegue |
| es | miscorrected | todavía | Tofvoa | Todos |
| es | miscorrected | sé | ze | zé |
| es | miscorrected | qué | qys | que |
| es | miscorrected | lunes | lnez | les |
| es | miscorrected | llamo | lml | lo |
| es | miscorrected | mesa | unaesa | unas |
| es | miscorrected | mañana | Manja | Manos |
| es | miscorrected | taza | taq | tan |
| es | miscorrected | está | rst | es |
| es | miscorrected | mañana | laanan | llaman |
| es | miscorrected | salido | sspodo | esposo |
| es | miscorrected | estará | watars | waters |
| es | miscorrected | qué | Qhe | Que |
| es | miscorrected | película | icula | igual |
| es | miscorrected | hermana | getmana | get ana |
| es | miscorrected | gustaría | hustrua | historia |
| es | miscorrected | ocupada | ocupad | ocupar |
| es | miscorrected | cena | cen | en |
| es | miscorrected | llegué | llevye | llegue |
| es | miscorrected | estación | wsta | está |
| es | miscorrected | estación | ion | con |
| es | miscorrected | casi | Faso | Caso |
| es | miscorrected | están | ezta | está |
| es | miscorrected | estará | edtr | este |
| es | miscorrected | minuto | uninuyo | uni uno |
| es | miscorrected | semana | sem | de |
| es | miscorrected | estaré | estre | este |
| es | miscorrected | intención | ion | con |
| es | miscorrected | puede | pued | pues |
| es | miscorrected | qué | Quw | Que |
| es | miscorrected | nueva | nue | que |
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
| es | missed | el | ek | ek |
| es | missed | semana | seman | seman |
| es | missed | mañana | ma | ma |
| es | missed | mañana | ana | ana |
| es | missed | de | se | se |
| es | missed | qué | Que | Que |
| es | missed | la | l | l |
| es | missed | entregar | e | e |
| es | missed | ir | ie | ie |
| es | missed | comprar | cprar | cprar |
| es | missed | el | sl | sl |
| es | missed | está | est | est |
| es | missed | preparando | so | so |
| es | missed | darme | de | de |
| es | missed | nombre | no | no |
| es | missed | de | d | d |
| es | missed | mi | I | I |
| es | missed | está | est | est |
| es | missed | estación | esrvion | esrvion |
| es | missed | el | E | E |
| es | missed | el | e | e |
| es | missed | lunes | unes | unes |
| es | missed | a | s | s |
| es | missed | te | Re | Re |
| es | missed | ir | r | r |
| es | missed | si | ai | ai |
| es | missed | hace | ha | ha |
| es | missed | hace | e | e |
| es | missed | qué | Que | Que |
| es | missed | de | re | re |
| es | missed | nueva | nieva | nieva |
| es | missed | es | ea | ea |
| es | missed | mi | mo | mo |
| es | missed | taza | tzs | tzs |
| es | missed | ocupada | ochpad | ochpad |
| es | missed | cena | vena | vena |
| es | missed | a | s | s |
| es | missed | había | ha | ha |
| es | missed | había | ia | ia |
| es | missed | la | L | L |
| es | missed | el | w | w |
| es | missed | tiempo | toepo | toepo |
| es | missed | qué | Que | Que |
| es | missed | tu | ru | ru |
| es | missed | número | nero | nero |
| es | missed | un | um | um |
| es | missed | apartamento | apartame | apartame |
| es | missed | apartamento | to | to |
| es | missed | está | esta | esta |
| es | missed | la | ka | ka |
| es | missed | llegué | cuandogue | cuandogue |
| es | missed | las | Ls | Ls |
| es | missed | no | mo | mo |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | lunes | unes | unes |
| es | missed | trabajo | rtabjp | rtabjp |
| es | missed | nos | os | os |
| es | missed | es | s | s |
| es | missed | café | cafd | cafd |
| es | missed | está | esta | esta |
| es | missed | preparando | prsarando | prsarando |
| es | missed | tu | ti | ti |
| es | missed | tarde | trde | trde |
| es | missed | te | Ge | Ge |
| es | missed | el | E | E |
| es | missed | a | s | s |
| es | missed | la | l | l |
| es | missed | la | l | l |
| es | missed | mesa | mes | mes |
| es | missed | aquí | qui | qui |
| es | missed | todavía | Toda | Toda |
| es | missed | todavía | oa | oa |
| es | missed | no | bo | bo |
| es | missed | sé | se | se |
| es | missed | qué | que | que |
| es | missed | semana | a | a |
| es | missed | tengo | Te | Te |
| es | missed | tengo | go | go |
| es | missed | intención | inten | inten |
| es | missed | una | un | un |
| es | missed | nueva | z | z |
| es | missed | ir | if | if |
| es | missed | ocupada | k | k |
| es | missed | tu | yu | yu |
| es | glued | te llamaré | Tellare | Tellare |
| es | glued | llegué a | llegueva | llegues |
| es | glued | el médico | Dlmedici | Medici |
| es | glued | estaré ocupado | estareocupado | estareocupado |
| es | glued | tengo intención | Tengointencion | Te contención |
| es | glued | si hace | sihace | sihace |
| es | glued | minutos de la | minutpsvdela | minutpsvdela |
| es | glued | había salido | habiasalidi | habiasalidi |
| es | glued | las llaves | Lasllaves | Lasllaves |
| es | glued | sé qué | seque | seque |
| es | glued | desde el | desdwel | desde |
| es | glued | tengo intención | Tengointemcion | Tengointemcion |
| es | glued | me gustaría | Mevustaria | Mevustaria |
| es | glued | tu número | tunumero | número |
| es | glued | de la | dela | dela |
| es | glued | he terminado | beterminadi | determinado |
| es | glued | intención de | intencionbde | intenciones |
| es | glued | mañana si | manansai | mana sai |
| es | glued | hace buen | hacevbuen | hacevbuen |
| es | glued | me gustaría | Mevgustaria | Mevgustaria |
| es | glued | llamaré mañana | llwmarevmsnans | llwmarevmsnans |
| es | glued | la mesa | lmesa | mesa |
| es | glued | aquí en | aqjien | quién |
| es | glued | puedes venir | Luedesvenir | Luedesvenir |
| es | glued | te llamo | Gebllamo | Gebllamo |
| es | glued | mañana desde | nananadesde | nana desde |
| es | glued | intención de | intejcionxe | intenciones |
| es | glued | ir mañana si | irmsnanavsu | irmsnanavsu |
| es | glued | tu nombre | tuvnombre | tuvnombre |
| es | glued | apartamento está | apattamentoesta | apattamentoesta |
| es | glued | escribir el | escriborel | escribirle |
| es | glued | venir a | venira | venir |
| es | glued | mañana desde el | ananadrsdeel | ananadrsdeel |
| es | glued | de mi | di | di |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| es | 573 | 68 (11.9%) | 117 (20.4%) | 0 (0.0%) |
| de | 574 | 50 (8.7%) | 87 (15.2%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

