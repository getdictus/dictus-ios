# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, bilingual check, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words)

commit: `4e29e82f01d729545f3804cf343ab7e156ce5371`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| fr | 20 | 152 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| fr-1016 | 60 | 600 | 54 | 9.0% | 2.3% | 1.1% | 0 |
| fr-1109 | 6 | 14 | 2 | 14.3% | 5.5% | 5.5% | 0 |
| fr-1110-typos | 11 | 43 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| fr-device | 5 | 9 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| fr-elision-typos | 12 | 33 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| fr-slang | 14 | 60 | 0 | 0.0% | 0.0% | 0.0% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| fr | 669 | 13 (1.9%) | 0 | 152 | 0 (0.0%) | - |
| fr-1016 | 2733 | 70 (2.6%) | 0 | 600 | 6 (1.0%) | `none` 4, `b` 1, `v` 1 |
| fr-1109 | 63 | 2 (3.2%) | 0 | 14 | 0 (0.0%) | - |
| fr-1110-typos | 168 | 0 (0.0%) | 0 | 43 | 0 (0.0%) | - |
| fr-device | 34 | 2 (5.9%) | 0 | 6 | 0 (0.0%) | - |
| fr-elision-typos | 163 | 0 (0.0%) | 0 | 33 | 0 (0.0%) | - |
| fr-slang | 242 | 0 (0.0%) | 0 | 60 | 0 (0.0%) | - |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| fr | letter | 669 | 0.19 | 0.99 | 20.27 |
| fr | space | 152 | 0.60 | 2.87 | 5.59 |
| fr-1016 | letter | 2729 | 0.21 | 0.94 | 2.69 |
| fr-1016 | space | 594 | 0.62 | 3.25 | 7.31 |
| fr-1109 | letter | 63 | 0.27 | 1.66 | 2.70 |
| fr-1109 | space | 14 | 1.86 | 5.53 | 5.53 |
| fr-1110-typos | letter | 168 | 0.20 | 1.26 | 2.94 |
| fr-1110-typos | space | 43 | 0.67 | 4.53 | 7.71 |
| fr-device | letter | 34 | 0.74 | 1.71 | 1.84 |
| fr-device | space | 6 | 4.29 | 5.31 | 5.31 |
| fr-elision-typos | letter | 163 | 0.18 | 2.43 | 3.85 |
| fr-elision-typos | space | 33 | 0.91 | 2.56 | 5.85 |
| fr-slang | letter | 242 | 0.18 | 1.02 | 4.14 |
| fr-slang | space | 60 | 0.72 | 2.48 | 2.74 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 152 | 121 | 31 | **0** | 0 | 0 | **0** | 0 | 0 |
| fr-1016 | 588 | 385 | 149 | **0** | 32 | 26 | **22** | 6 | 6 |
| fr-1109 | 14 | 7 | 5 | **0** | 0 | 0 | **2** | 0 | 0 |
| fr-1110-typos | 43 | 37 | 6 | **0** | 0 | 0 | **0** | 0 | 0 |
| fr-device | 6 | 2 | 1 | **0** | 0 | 0 | **3** | 0 | 0 |
| fr-elision-typos | 33 | 24 | 9 | **0** | 0 | 0 | **0** | 0 | 0 |
| fr-slang | 60 | 60 | 0 | **0** | 0 | 0 | **0** | 0 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| fr-1016 | miscorrected | décalée | decee | devez |
| fr-1016 | miscorrected | énervée | enervee | énervé |
| fr-1016 | miscorrected | fenêtres | fenetres | centres |
| fr-1016 | miscorrected | envoyés | envoyes | envoyé |
| fr-1016 | miscorrected | four | foyr | pour |
| fr-1016 | miscorrected | achetés | achetes | adheres |
| fr-1016 | miscorrected | livrées | livrees | livrés |
| fr-1016 | miscorrected | énervée | enervee | énervé |
| fr-1016 | miscorrected | abîmée | abimee | animée |
| fr-1016 | miscorrected | envoyés | envoyes | envoyé |
| fr-1016 | miscorrected | reposée | reposee | déposée |
| fr-1016 | miscorrected | à | q | a |
| fr-1016 | miscorrected | achetés | achetes | adheres |
| fr-1016 | miscorrected | livrées | livrees | livrés |
| fr-1016 | miscorrected | rentrée | tentree | t'entrée |
| fr-1016 | miscorrected | énervée | znervee | énervé |
| fr-1016 | miscorrected | abîmée | abimee | animée |
| fr-1016 | miscorrected | envoyés | envoyes | envoyé |
| fr-1016 | miscorrected | d'une | d'ùe | d'un |
| fr-1016 | miscorrected | la | dea | de |
| fr-1016 | miscorrected | organisée | orgabisee | organiser |
| fr-1016 | miscorrected | achetés | achetzs | achètes |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | tard | yard | yard |
| fr-1016 | missed | sont | dont | dont |
| fr-1016 | missed | partagé | partage | partage |
| fr-1016 | missed | les | Lew | Lew |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | pâte | pate | pate |
| fr-1016 | missed | près | pre | pre |
| fr-1016 | missed | les | Oes | Oes |
| fr-1016 | missed | vérifiés | verifies | verifies |
| fr-1016 | missed | signés | signes | signes |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | invités | invites | invites |
| fr-1016 | missed | marché | marche | marche |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | partagé | partage | partage |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | pâte | pate | pate |
| fr-1016 | missed | signés | signes | signes |
| fr-1016 | missed | invités | invites | invites |
| fr-1016 | missed | marché | marche | marche |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | partagé | partage | partage |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | pâte | pate | pate |
| fr-1016 | missed | les | Kes | Kes |
| fr-1016 | missed | vérifiés | verifies | verifies |
| fr-1016 | missed | signés | signes | signes |
| fr-1016 | missed | à | a | a |
| fr-1016 | missed | invités | invites | invites |
| fr-1016 | missed | marché | marche | marche |
| fr-1016 | missed | déviation | deviation | deviation |
| fr-1109 | miscorrected | bien | bir | vie |
| fr-1109 | miscorrected | bien | bir | vie |
| fr-device | miscorrected | j'ai | Jaihate | J'ai hâte |
| fr-device | miscorrected | j'ai | J'aihate | J'ai hâte |
| fr-device | miscorrected | j'ai | J'ainhate | J'ai hâte |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| fr | 132 | 16 (12.1%) | 23 (17.4%) | 0 (0.0%) |
| fr-1016 | 534 | 66 (12.4%) | 113 (21.2%) | 0 (0.0%) |
| fr-1109 | 8 | 1 (12.5%) | 5 (62.5%) | 0 (0.0%) |
| fr-1110-typos | 32 | 4 (12.5%) | 7 (21.9%) | 0 (0.0%) |
| fr-device | 4 | 0 (0.0%) | 0 (0.0%) | 0 (0.0%) |
| fr-elision-typos | 21 | 1 (4.8%) | 4 (19.0%) | 0 (0.0%) |
| fr-slang | 46 | 1 (2.2%) | 2 (4.3%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

## Register of real cases (#500)

43 of 50 come out as the person meant. Each case is committed by the space bar in a field holding the text typed before it (`register.tsv`).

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
| fr | - | L'IA | L'IA | L'ai | - | L'IA | right |
| fr | le rôle de | l'ONU | l'ONU | l'ONU | - | l'ONU | right |
| fr | une question | d'UX | d'UX | d'un | - | d'UX | right |
| fr | envoie le | PDF | PDF | PDF | - | PDF | right |

