# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, bilingual check, field standard)

commit: `6a6402a3cb7f3929b4650f5ebb91b10679012c2f`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| fr | 20 | 152 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| fr-1016 | 60 | 600 | 44 | 7.3% | 1.9% | 0.8% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| fr | 669 | 13 (1.9%) | 0 | 152 | 0 (0.0%) | - |
| fr-1016 | 2733 | 70 (2.6%) | 0 | 600 | 6 (1.0%) | `none` 4, `b` 1, `v` 1 |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| fr | letter | 669 | 0.20 | 1.21 | 85.96 |
| fr | space | 152 | 0.91 | 3.96 | 12.86 |
| fr-1016 | letter | 2729 | 0.21 | 1.03 | 6.08 |
| fr-1016 | space | 594 | 0.75 | 3.64 | 8.39 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 152 | 121 | 31 | **0** | 0 | 0 | **0** | 0 | 0 |
| fr-1016 | 588 | 385 | 159 | **0** | 32 | 26 | **12** | 6 | 6 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| fr-1016 | miscorrected | décalée | decee | devez |
| fr-1016 | miscorrected | fenêtres | fenetres | centres |
| fr-1016 | miscorrected | four | foyr | pour |
| fr-1016 | miscorrected | achetés | achetes | adheres |
| fr-1016 | miscorrected | à | q | a |
| fr-1016 | miscorrected | achetés | achetes | adheres |
| fr-1016 | miscorrected | rentrée | tentree | t'entrée |
| fr-1016 | miscorrected | énervée | znervee | énervé |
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

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| fr | 132 | 16 (12.1%) | 23 (17.4%) | 0 (0.0%) |
| fr-1016 | 534 | 66 (12.4%) | 113 (21.2%) | 0 (0.0%) |

The bar is what `predictNextWords` returns after the space, from the text the field holds then (autocorrections included). A hit saves the typist the whole next word.

## Register of real cases (#500)

41 of 50 come out as the person meant. Each case is committed by the space bar in a field holding the text typed before it (`register.tsv`).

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

