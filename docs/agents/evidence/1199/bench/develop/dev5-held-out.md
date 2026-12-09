# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain)

commit: `d32922b94ba01d24bd79049323cea73e83786a74`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| fr | 200 | 1520 | 64 | 4.2% | 1.2% | 1.0% | 4 |
| en | 200 | 1570 | 77 | 4.9% | 1.1% | 1.1% | 4 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en | 27 | 0 | 27 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| fr | 6690 | 189 (2.8%) | 5 | 1520 | 19 (1.2%) | `none` 17, `v` 2 |
| en | 6290 | 189 (3.0%) | 3 | 1570 | 21 (1.3%) | `none` 17, `v` 4 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| fr | letter | 6675 | 0.17 | 0.89 | 15.52 |
| fr | space | 1506 | 0.14 | 0.84 | 3.37 |
| en | letter | 6276 | 1.37 | 2.47 | 57.38 |
| en | space | 1552 | 0.08 | 0.99 | 2.74 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 1488 | 1148 | 301 | **0** | 19 | 2 | **20** | 16 | 3 |
| en | 1531 | 1358 | 127 | **0** | 38 | 0 | **8** | 20 | 2 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en | miscorrected | in | im | i'm |
| en | miscorrected | station | tatuon | tation |
| en | miscorrected | moved | beenoved | bee over |
| en | miscorrected | four | gour | your |
| en | miscorrected | battery | attery | artery |
| en | miscorrected | sent | aenr | went |
| en | miscorrected | leaving | leavi | leave |
| en | miscorrected | monday | mondy | money |
| en | missed | ten | ren | ren |
| en | missed | way | wat | wat |
| en | missed | the | thr | thr |
| en | missed | we | wd | wd |
| en | missed | the | Ths | Ths |
| en | missed | my | y | y |
| en | missed | an | sn | sn |
| en | missed | do | dl | dl |
| en | missed | phone | hone | hone |
| en | missed | me | mw | mw |
| en | missed | ten | yen | yen |
| en | missed | let | Ket | Ket |
| en | missed | is | id | id |
| en | missed | could | Coils | Coils |
| en | missed | movie | mo | mo |
| en | missed | movie | ie | ie |
| en | missed | can | cab | cab |
| en | missed | bread | bred | bred |
| en | missed | i | j | j |
| en | missed | for | cor | cor |
| en | missed | kids | kidd | kidd |
| en | missed | an | sn | sn |
| en | missed | out | our | our |
| en | missed | the | thr | thr |
| en | missed | if | id | id |
| en | missed | see | swe | swe |
| en | missed | we | Ee | Ee |
| en | missed | on | om | om |
| en | missed | am | an | an |
| en | missed | let | Ket | Ket |
| en | missed | leaving | g | g |
| en | missed | can | cn | cn |
| en | missed | to | ti | ti |
| en | missed | of | od | od |
| en | missed | an | n | n |
| en | missed | can | van | van |
| en | missed | really | rally | rally |
| en | missed | we | Ws | Ws |
| en | glued | the train | Thevtrain | Thevtrain |
| en | glued | still have | stilkhave | stilkhave |
| en | glued | city centre | citycentre | citycentre |
| en | glued | the doctor | Thedoctor | Thedoctor |
| en | glued | we are | wevare | wevare |
| en | glued | an hour | snhour | shout |
| en | glued | i am | Iam | Iam |
| en | glued | message i | messageo | message |
| en | glued | arrived an | arrivedan | arrived |
| en | glued | i think | Ithink | Think |
| en | glued | report before | reportbefore | report store |
| en | glued | up some | upvsome | upvsome |
| en | glued | i will | iqill | will |
| en | glued | city centre | citycentre | citycentre |
| en | glued | minutes late | monuteslate | monuteslate |
| en | glued | i think | Ithonk | Think |
| en | glued | times for | timesfit | timesfit |
| en | glued | doctor can | doctorvcan | doctorvcan |
| fr | miscorrected | reçu | rexu | deux |
| fr | miscorrected | la | budgeta | budget |
| fr | miscorrected | tes | ges | les |
| fr | miscorrected | du | di | d'i |
| fr | miscorrected | décalée | dexalee | désolée |
| fr | miscorrected | du | di | d'i |
| fr | miscorrected | décalée | alee | les |
| fr | miscorrected | téléphone | tephone | répond |
| fr | miscorrected | fait | faig | faut |
| fr | miscorrected | table | rable | râble |
| fr | miscorrected | table | tae | te |
| fr | miscorrected | médecin | medr | mère |
| fr | miscorrected | train | traî | vrai |
| fr | miscorrected | mon | mo | m'o |
| fr | miscorrected | du | fu | tu |
| fr | miscorrected | nous | Nois | N'ois |
| fr | miscorrected | appartement | appartent | appartient |
| fr | miscorrected | tu | Ti | T'i |
| fr | miscorrected | journée | jpur | jour |
| fr | miscorrected | journée | ee | de |
| fr | missed | matin | latin | latin |
| fr | missed | pour | pouf | pouf |
| fr | missed | la | ma | ma |
| fr | missed | la | a | a |
| fr | missed | te | re | re |
| fr | missed | mon | on | on |
| fr | missed | décalée | de | de |
| fr | missed | à | a | a |
| fr | missed | mon | on | on |
| fr | missed | est | et | et |
| fr | missed | arrivé | arrive | arrive |
| fr | missed | une | ùe | ùe |
| fr | missed | du | su | su |
| fr | missed | médecin | in | in |
| fr | missed | pain | main | main |
| fr | missed | réunion | reuniô | reuniô |
| fr | missed | nous | bous | bous |
| fr | missed | un | in | in |
| fr | missed | décalée | decalde | decalde |
| fr | glued | décalée à | decaleea | décalées |
| fr | glued | de retard | ddretard | retard |
| fr | glued | des tomates | destomates | destomates |
| fr | glued | quatre personnes | quatrepersonbes | quatrepersonbes |
| fr | glued | de retard | deretard | retard |
| fr | glued | appartement près | appartementpres | appartementpres |
| fr | glued | du cinéma | ducinema | ducinema |
| fr | glued | bien reçu | bienrecu | bienvenu |
| fr | glued | retrouve devant | retrouvevdevant | retrouvevdevant |
| fr | glued | oublié tes | oublievtes | oubliettes |
| fr | glued | ce matin | cematin | demain |
| fr | glued | près du | presdu | presse |
| fr | glued | presque déchargé | presquedecharge | presquedecharge |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| fr | 1306 | 152 (11.6%) | 220 (16.8%) | 0 (0.0%) |
| en | 1352 | 172 (12.7%) | 278 (20.6%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

## Register of real cases (#500)

52 of 61 come out as the person meant. Each case is committed by the space bar in a field holding the text typed before it (`register.tsv`).

| lang | before | typed | expected | reported | lexicon | final | |
|---|---|---|---|---|---|---|---|
| fr | il | ma | m'a | ma | - | m'a | right |
| fr | comment as tu | troubz | trouvé | trouve | - | trouve | wrong |
| fr | ce que tu as | dais | fait | dais | - | dais | wrong |
| fr | - | vocaux | vocaux | bocaux | - | vocaux | right |
| fr | - | styke | stylé | style | - | style | wrong |
| fr | - | styké | stylé | style | - | style | wrong |
| fr | bien | arruves | arrivés | arrives | - | arrivés | right |
| fr | - | stylé | stylé | style | - | stylé | right |
| fr | - | mok | moi | m'ok | - | m'ok | wrong |
| fr | il | ma | m'a | ma | ma | m'a | right |
| fr | il | zofiak | Zofiak | - | Zofiak | Zofiak | right |
| fr | une | pierre | pierre | - | Pierre | pierre | right |
| fr | je veux | qqc | quelque chose | - | qqc=quelque chose | quelque chose | right |
| fr | le a ne marche pas les | voczux | vocaux | bocaux | - | bocaux | wrong |
| fr | quand on saisit | voczux | vocaux | bocaux | - | bocaux | wrong |
| fr | - | cœur | cœur | cour | - | cœur | right |
| fr | le | cœur | cœur | cour | - | cœur | right |
| fr | ma | sœur | sœur |  | - | sœur | right |
| fr | une | œuvre | œuvre |  | - | œuvre | right |
| fr | un | œil | œil |  | - | œil | right |
| fr | un | nœud | nœud |  | - | nœud | right |
| fr | un | vœu | vœu |  | - | vœu | right |
| fr | du | bœuf | bœuf |  | - | bœuf | right |
| fr | - | Œuvre | Œuvre |  | - | Œuvre | right |
| fr | - | Œil | Œil |  | - | Œil | right |
| fr | - | Cœur | Cœur |  | - | Cœur | right |
| fr | un curriculum | vitæ | vitæ |  | - | vitæ | right |
| fr | ex | æquo | æquo |  | - | æquo | right |
| fr | le | coeur | coeur |  | - | coeur | right |
| fr | vas avoir des problème | z | a | z | - | a | right |
| fr | on passe au plan | B | B | - | - | B | right |
| fr | le mot commence par | l'h | l'h | - | - | l'h | right |
| fr | la lettre | b | b | - | - | b | right |
| fr | il | t | y | t | T | y | right |
| fr | il | t | y | - | - | y | right |
| fr | il y | a | a | - | a | a | right |
| fr | j'ai envoyé sur | whatsap | WhatsApp | whatsapp | - | WhatsApp | right |
| fr | - | Whatsap | WhatsApp | Whatsapp | - | WhatsApp | right |
| fr | mon | iphon | iPhone | siphon | - | iPhone | right |
| fr | une vidéo sur | youtub | YouTube | foutu | - | YouTube | right |
| fr | un | telegram | telegram | - | - | telegram | right |
| fr | le | siphon | siphon | siphon | - | siphon | right |
| fr | c'est | foutu | foutu | foutu | - | foutu | right |
| fr | le | clou | clou | clou | - | clou | right |
| fr | j'ai cassé | l'iphon | l'iPhone | l'iphon | - | l'iPhone | right |
| fr | - | Iphon | iPhone | Siphon | - | iPhone | right |
| fr | - | L'IA | L'IA | L'ai | - | L'ai | wrong |
| fr | le rôle de | l'ONU | l'ONU | l'ONU | - | l'ONU | right |
| fr | une question | d'UX | d'UX | d'un | - | d'un | wrong |
| fr | envoie le | PDF | PDF | PDF | - | PDF | right |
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

