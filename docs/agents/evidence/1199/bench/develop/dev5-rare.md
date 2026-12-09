# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain)

commit: `d32922b94ba01d24bd79049323cea73e83786a74`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| fr | 100 | 455 | 96 | 21.1% | 8.0% | 7.7% | 1 |
| en | 100 | 425 | 57 | 13.4% | 5.7% | 5.7% | 3 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| fr | 1745 | 53 (3.0%) | 2 | 455 | 5 (1.1%) | `none` 5 |
| en | 1565 | 53 (3.4%) | 2 | 425 | 5 (1.2%) | `none` 5 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| fr | letter | 1742 | 0.16 | 0.74 | 18.66 |
| fr | space | 452 | 0.13 | 1.98 | 2.29 |
| en | letter | 1552 | 1.53 | 2.64 | 40.49 |
| en | space | 422 | 0.13 | 2.15 | 2.69 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 448 | 340 | 20 | **58** | 17 | 0 | **13** | 3 | 0 |
| en | 413 | 347 | 20 | **18** | 14 | 0 | **14** | 5 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| en | broken | kudzu | Kudzu | Kids |
| en | broken | wonky | wonky | only |
| en | broken | xylophone | xylophone | cellphone |
| en | broken | okapi | okapi | olap |
| en | broken | fjord | fjord | third |
| en | broken | kudzu | Kudzu | Kids |
| en | broken | wonky | wonky | only |
| en | broken | xylophone | xylophone | cellphone |
| en | broken | okapi | okapi | olap |
| en | broken | kudzu | Kudzu | Kids |
| en | broken | wonky | wonky | only |
| en | broken | okapi | okapi | olap |
| en | broken | fjord | fjord | third |
| en | broken | xylophone | xylophone | cellphone |
| en | broken | okapi | okapi | olap |
| en | broken | kudzu | Kudzu | Kids |
| en | broken | wonky | wonky | only |
| en | broken | okapi | okapi | olap |
| en | miscorrected | fjord | fjors | doors |
| en | miscorrected | jinx | ninx | mind |
| en | miscorrected | kefir | Kecir | Kevin |
| en | miscorrected | quokka | quokks | quirks |
| en | miscorrected | kefir | Lefir | Left |
| en | miscorrected | gyoza | gyoa | goa |
| en | miscorrected | vexed | vexes | sexes |
| en | miscorrected | newt | nwwr | new |
| en | miscorrected | dictus | fictus | focus |
| en | miscorrected | kudzu | Judzu | Judah |
| en | miscorrected | wonky | winky | windy |
| en | miscorrected | fjord | fjird | third |
| en | miscorrected | jazz | jzz | has |
| en | miscorrected | yak | uak | uk |
| en | missed | the | thr | thr |
| en | missed | kombucha | Kombuch | Kombuch |
| en | missed | and | nd | nd |
| en | missed | yak | yal | yal |
| en | missed | on | ob | ob |
| en | missed | of | oc | oc |
| en | missed | fjord | fjotd | fjotd |
| en | missed | quokka | quokla | quokla |
| en | missed | xylophone | xyophone | xyophone |
| en | missed | cumin | cin | cin |
| en | missed | a | S | S |
| en | missed | xylophone | xylophpne | xylophpne |
| en | missed | on | o | o |
| en | missed | my | y | y |
| en | glued | lynx and | lynxand | mundane |
| en | glued | quiz about | quizabout | quizabout |
| en | glued | pixel in | pixelin | pixelin |
| en | glued | ate a | ate | ate |
| en | glued | is tweed | istweed | istweed |
| fr | broken | kayak | kayak | natal |
| fr | broken | wapiti | wapiti | salit |
| fr | broken | kiwi | kiwi | lui |
| fr | broken | quiz | quiz | qui |
| fr | broken | toundra | toundra | tiendra |
| fr | broken | wok | wok | roi |
| fr | broken | qatar | qatar | star |
| fr | broken | pixel | pixel | miel |
| fr | broken | figma | figma | films |
| fr | broken | okapi | okapi | papi |
| fr | broken | kefir | kefir | kéfir |
| fr | broken | kayak | kayak | natal |
| fr | broken | wapiti | wapiti | salit |
| fr | broken | kiwi | kiwi | lui |
| fr | broken | quiz | quiz | qui |
| fr | broken | bretzel | bretzel | bretzels |
| fr | broken | wok | wok | roi |
| fr | broken | pixel | pixel | miel |
| fr | broken | figma | figma | films |
| fr | broken | gnou | gnou | fou |
| fr | broken | okapi | okapi | papi |
| fr | broken | kefir | kefir | kéfir |
| fr | broken | kayak | kayak | natal |
| fr | broken | wapiti | wapiti | salit |
| fr | broken | kiwi | kiwi | lui |
| fr | broken | quiz | quiz | qui |
| fr | broken | toundra | toundra | tiendra |
| fr | broken | wok | wok | roi |
| fr | broken | qatar | qatar | star |
| fr | broken | pixel | pixel | miel |
| fr | broken | figma | figma | films |
| fr | broken | gnou | gnou | fou |
| fr | broken | okapi | okapi | papi |
| fr | broken | kefir | kefir | kéfir |
| fr | broken | wapiti | wapiti | salit |
| fr | broken | kiwi | kiwi | lui |
| fr | broken | quiz | quiz | qui |
| fr | broken | bretzel | bretzel | bretzels |
| fr | broken | toundra | toundra | tiendra |
| fr | broken | wok | wok | roi |
| fr | broken | qatar | qatar | star |
| fr | broken | pixel | pixel | miel |
| fr | broken | figma | figma | films |
| fr | broken | gnou | gnou | fou |
| fr | broken | okapi | okapi | papi |
| fr | broken | kefir | kefir | kéfir |
| fr | broken | kayak | kayak | natal |
| fr | broken | wapiti | wapiti | salit |
| fr | broken | kiwi | kiwi | lui |
| fr | broken | quiz | quiz | qui |
| fr | broken | bretzel | bretzel | bretzels |
| fr | broken | toundra | toundra | tiendra |
| fr | broken | wok | wok | roi |
| fr | broken | qatar | qatar | star |
| fr | broken | figma | figma | films |
| fr | broken | gnou | gnou | fou |
| fr | broken | okapi | okapi | papi |
| fr | broken | kefir | kefir | kéfir |
| fr | miscorrected | bretzel | beetzel | bretzels |
| fr | miscorrected | zygote | zygoge | egypte |
| fr | miscorrected | gnou | h'ou | j'ou |
| fr | miscorrected | toundra | toundta | tiendra |
| fr | miscorrected | qatar | qqtar | star |
| fr | miscorrected | bretzel | brdtzrl | bretzels |
| fr | miscorrected | au | zu | du |
| fr | miscorrected | bien | nien | ni en |
| fr | miscorrected | kayak | katak | natal |
| fr | miscorrected | gyoza | ghoza | chose |
| fr | miscorrected | au | zu | du |
| fr | miscorrected | le | Lz | La |
| fr | miscorrected | sous | dous | vous |
| fr | missed | un | Ù | Ù |
| fr | missed | un | Ù | Ù |
| fr | missed | batracien | vatracien | vatracien |
| fr | missed | yuzu | yueu | yueu |
| fr | missed | au | ai | ai |
| fr | missed | batracien | batracizn | batracizn |
| fr | missed | au | qu | qu |
| fr | missed | la | ma | ma |
| fr | missed | podcast | poscast | poscast |
| fr | missed | un | In | In |
| fr | missed | un | U | U |
| fr | missed | hockey | ho | ho |
| fr | missed | hockey | key | key |
| fr | missed | dans | sans | sans |
| fr | missed | batracien | batracoen | batracoen |
| fr | missed | pixel | pixek | pixek |
| fr | missed | un | in | in |
| fr | glued | de zinc | dezinc | dezinc |
| fr | glued | du yuzu | Duyuzu | Dégueu |
| fr | glued | glace au | glaceau | glaces |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| fr | 353 | 40 (11.3%) | 45 (12.7%) | 0 (0.0%) |
| en | 318 | 37 (11.6%) | 65 (20.4%) | 0 (0.0%) |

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

