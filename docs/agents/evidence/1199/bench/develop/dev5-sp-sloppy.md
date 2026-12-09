# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder)

commit: `d32922b94ba01d24bd79049323cea73e83786a74`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| fr | 100 | 760 | 150 | 19.7% | 6.3% | 5.7% | 1 |
| en | 100 | 785 | 114 | 14.5% | 4.2% | 4.2% | 2 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Capital I mid-sentence (#1103)

| lang | `i`, `i'm`, `i'll`, `i've`, `i'd` mid-sentence, right | with the capital | lowercase |
|---|---:|---:|---:|
| en | 12 | 0 | 12 |

Case-sensitive, unlike the sections above: Apple's keyboard writes `I` and `I'm` there.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| fr | 3345 | 475 (14.2%) | 19 | 760 | 57 (7.5%) | `none` 43, `v` 13, `b` 1 |
| en | 3145 | 410 (13.0%) | 20 | 785 | 54 (6.9%) | `none` 44, `v` 5, `b` 5 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| fr | letter | 3290 | 0.20 | 0.88 | 18.94 |
| fr | space | 722 | 0.65 | 1.74 | 3.93 |
| en | letter | 3081 | 1.50 | 2.46 | 39.63 |
| en | space | 751 | 0.42 | 1.58 | 3.85 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 666 | 313 | 257 | **0** | 34 | 1 | **62** | 49 | 24 |
| en | 693 | 403 | 216 | **0** | 47 | 0 | **27** | 47 | 27 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en | miscorrected | has | hsd | had |
| en | miscorrected | leaving | lesvi | levi |
| en | miscorrected | asleep | aeep | keep |
| en | miscorrected | cheese | chese | these |
| en | miscorrected | monday | ononday | ono day |
| en | miscorrected | on | ob | in |
| en | miscorrected | around | arou | atom |
| en | miscorrected | sent | zent | went |
| en | miscorrected | cheese | cheds | chess |
| en | miscorrected | your | youd | you'd |
| en | miscorrected | tonight | onighr | knight |
| en | miscorrected | thursday | thirady | thirsty |
| en | miscorrected | train | teain | tea in |
| en | miscorrected | hour | hiur | your |
| en | miscorrected | apartment | artnent | artnet |
| en | miscorrected | you | uih | hit |
| en | miscorrected | asleep | slewp | sleep |
| en | miscorrected | tomatoes | tomtoss | to toss |
| en | miscorrected | next | nd | and |
| en | miscorrected | your | uur | our |
| en | miscorrected | running | runmong | run ong |
| en | miscorrected | moved | mo | no |
| en | miscorrected | sent | aent | want |
| en | miscorrected | battery | attery | artery |
| en | miscorrected | minutes | teninutes | te minutes |
| en | miscorrected | will | opl | ill |
| en | miscorrected | monday | kondu | money |
| en | missed | in | on | on |
| en | missed | call | ca | ca |
| en | missed | leaving | g | g |
| en | missed | i | u | u |
| en | missed | table | ta | ta |
| en | missed | table | le | le |
| en | missed | an | n | n |
| en | missed | buy | uy | uy |
| en | missed | late | aye | aye |
| en | missed | up | u | u |
| en | missed | has | had | had |
| en | missed | i | O | O |
| en | missed | could | Cod | Cod |
| en | missed | i | O | O |
| en | missed | yet | y | y |
| en | missed | come | ome | ome |
| en | missed | phone | pho | pho |
| en | missed | phone | e | e |
| en | missed | talk | tall | tall |
| en | missed | about | a | a |
| en | missed | bread | bred | bred |
| en | missed | in | i | i |
| en | missed | has | had | had |
| en | missed | to | t | t |
| en | missed | an | am | am |
| en | missed | my | y | y |
| en | missed | times | ties | ties |
| en | missed | come | ci | ci |
| en | missed | come | e | e |
| en | missed | next | t | t |
| en | missed | i | O | O |
| en | missed | pick | lick | lick |
| en | missed | has | gas | gas |
| en | missed | moved | ed | ed |
| en | missed | i | J | J |
| en | missed | an | a | a |
| en | missed | check | che | che |
| en | missed | check | k | k |
| en | missed | asleep | sleep | sleep |
| en | missed | we | W | W |
| en | missed | you | Yu | Yu |
| en | missed | can | am | am |
| en | missed | can | Fan | Fan |
| en | missed | meet | met | met |
| en | missed | call | cal | cal |
| en | missed | talk | tsk | tsk |
| en | missed | your | tour | tour |
| en | glued | i am | Iam | Iam |
| en | glued | around noon | snpon | snpon |
| en | glued | moved to | movefvto | moveto |
| en | glued | been asleep for | bewbazleepfor | bewbazleepfor |
| en | glued | we will | Weqill | Will |
| en | glued | the doctor can | Thedpctorcan | Thedpctorcan |
| en | glued | about ten | outbten | out ten |
| en | glued | a table | avtae | after |
| en | glued | if i | ifi | if |
| en | glued | bread on | breadon | reason |
| en | glued | the document | thedocenr | thedocenr |
| en | glued | finish my | finiay | finish |
| en | glued | see me | seeme | seems |
| en | glued | monday afternoon | mondayafternpln | mondayafternpln |
| en | glued | i am | Iam | Iam |
| en | glued | up some | ulsome | some |
| en | glued | the document i | thesocumwnti | thesocumwnti |
| en | glued | train arrived | trainarribed | trai arrived |
| en | glued | have to | havetp | have |
| en | glued | report before | report | report |
| fr | miscorrected | dix | diw | dis |
| fr | miscorrected | rappelle | rapprr | rapper |
| fr | miscorrected | décalée | decalez | décalez |
| fr | miscorrected | jeudi | jeudu | jeu du |
| fr | miscorrected | fait | daoy | faut |
| fr | miscorrected | allons | akm | au |
| fr | miscorrected | nous | ous | lus |
| fr | miscorrected | les | vérifiered | vérifier |
| fr | miscorrected | cinéma | cibea | cobra |
| fr | miscorrected | déjà | dej | des |
| fr | miscorrected | couchés | coucheq | couches |
| fr | miscorrected | tes | ges | les |
| fr | miscorrected | en | eb | et |
| fr | miscorrected | prendre | febdre | rendre |
| fr | miscorrected | décalée | fecalee | déclaré |
| fr | miscorrected | demain | dain | main |
| fr | miscorrected | tu | Ti | T'i |
| fr | miscorrected | reçu | re | ré |
| fr | miscorrected | reçu | u | y |
| fr | miscorrected | document | sovuent | souvent |
| fr | miscorrected | encore | pre | pré |
| fr | miscorrected | du | fu | tu |
| fr | miscorrected | enfants | fants | gants |
| fr | miscorrected | couchés | gouches | touchés |
| fr | miscorrected | viendrai | viendru | viendra |
| fr | miscorrected | dix | dow | dos |
| fr | miscorrected | allons | q | a |
| fr | miscorrected | le | reçud | reçue |
| fr | miscorrected | réservé | eedefve | réserve |
| fr | miscorrected | une | ub | un |
| fr | miscorrected | dois | fos | vos |
| fr | miscorrected | heure | gure | dire |
| fr | miscorrected | tomates | tomtes | toutes |
| fr | miscorrected | déchargé | decjarge | décharge |
| fr | miscorrected | lundi | mjndo | monde |
| fr | miscorrected | devant | ang | an |
| fr | miscorrected | pense | pe | me |
| fr | miscorrected | pense | we | le |
| fr | miscorrected | nous | ous | pus |
| fr | miscorrected | le | Lz | La |
| fr | miscorrected | je | Be | Bé |
| fr | miscorrected | sont | so | s'o |
| fr | miscorrected | couchés | coucves | couches |
| fr | miscorrected | viendrai | drai | vrai |
| fr | miscorrected | parlerons | oarlero | parler |
| fr | miscorrected | du | dy | d'y |
| fr | miscorrected | clés | vles | les |
| fr | miscorrected | le | Ke | Je |
| fr | miscorrected | dix | di | d'i |
| fr | miscorrected | fait | fqit | faut |
| fr | miscorrected | matin | ceatub | destin |
| fr | miscorrected | reçu | re | ré |
| fr | miscorrected | reçu | u | y |
| fr | miscorrected | le | ke | je |
| fr | miscorrected | nous | ous | pus |
| fr | miscorrected | personnes | ersonne | personne |
| fr | miscorrected | retard | rerard | regard |
| fr | miscorrected | près | res | des |
| fr | miscorrected | une | ùe | le |
| fr | miscorrected | fromage | frafe | grave |
| fr | miscorrected | mon | Mô | M'ô |
| fr | miscorrected | semaine | saone | saine |
| fr | missed | le | me | me |
| fr | missed | gare | hard | hard |
| fr | missed | allons | s | s |
| fr | missed | appartement | appzfyrlnt | appzfyrlnt |
| fr | missed | centre | ventre | ventre |
| fr | missed | du | si | si |
| fr | missed | mon | In | In |
| fr | missed | me | le | le |
| fr | missed | fin | fun | fun |
| fr | missed | se | e | e |
| fr | missed | la | ma | ma |
| fr | missed | le | me | me |
| fr | missed | une | y | y |
| fr | missed | une | r | r |
| fr | missed | encore | en | en |
| fr | missed | enfants | e | e |
| fr | missed | clés | les | les |
| fr | missed | de | se | se |
| fr | missed | soir | soie | soie |
| fr | missed | allons | allo | allo |
| fr | missed | train | rain | rain |
| fr | missed | encore | e | e |
| fr | missed | trouvé | trouve | trouve |
| fr | missed | sont | dont | dont |
| fr | missed | heure | heur | heur |
| fr | missed | viendrai | vie | vie |
| fr | missed | parlerons | s | s |
| fr | missed | réservé | eewercr | eewercr |
| fr | missed | mon | min | min |
| fr | missed | pas | as | as |
| fr | missed | lundi | recevoirundi | recevoirundi |
| fr | missed | en | é | é |
| fr | missed | fin | fi | fi |
| fr | missed | de | se | se |
| fr | glued | devant la | debantvl | devant l |
| fr | glued | je viendrai | jevuendrai | reviendrai |
| fr | glued | parlerons du | parleonsdu | parleonsdu |
| fr | glued | lundi en | lundien | indien |
| fr | glued | la gare | lqgar | lqgar |
| fr | glued | il fait | Ildait | Lisait |
| fr | glued | je pense | Jepenq | Dépend |
| fr | glued | encore finir | corrvfini | corrvfini |
| fr | glued | tu pourrais vérifier | Tjvpourraosvberigier | Tjvpourraosvberigier |
| fr | glued | les horaires | leshoaores | leshoaores |
| fr | glued | les enfants | Lrdenfz't | Lrdenfz't |
| fr | glued | était presque | eyaitvpresqie | eyaitvpresqie |
| fr | glued | tes clés sur | tesclewsur | tesclewsur |
| fr | glued | prendre le | prensrle | prendre |
| fr | glued | se retrouve devant | dzretrouvede | dzretrouvede |
| fr | glued | la gare | lqvgare | langage |
| fr | glued | avant vendredi | avngbensredi | avngbensredi |
| fr | glued | un appartement | jnappartement | appartement |
| fr | glued | sont déjà | tdenz | tenez |
| fr | glued | tu as | Tuad | Tuer |
| fr | glued | lundi en | lundoen | indien |
| fr | glued | passer prendre | pasderprender | pasderprender |
| fr | glued | dois encore | doisencor | doisencor |
| fr | glued | du budget | du | du |
| fr | glued | clés sur | clessur | clessur |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| fr | 619 | 59 (9.5%) | 91 (14.7%) | 0 (0.0%) |
| en | 643 | 75 (11.7%) | 126 (19.6%) | 0 (0.0%) |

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

