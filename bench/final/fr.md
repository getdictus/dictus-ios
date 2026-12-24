# Keyboard measurement: Dictus (replay, 402x216 pt grid, hit test: plain, spatial decoder, bilingual check, Apple's dictionary in English, English capital I, English contractions, letter before the apostrophe, everyday French words, field standard)

commit: `ba439a0b3dcb4d635ac6445cb7a7074067fcbaba`

## Final text

| lang | sentences | words | wrong words | word error rate | char error rate | char error rate, accents ignored | glued words |
|---|---:|---:|---:|---:|---:|---:|---:|
| fr | 20 | 152 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| fr-1110-typos | 11 | 43 | 0 | 0.0% | 0.0% | 0.0% | 0 |
| fr-1265 | 33 | 70 | 6 | 8.6% | 2.6% | 1.5% | 0 |
| fr-slang | 14 | 60 | 0 | 0.0% | 0.0% | 0.0% | 0 |

Word errors are a word-level edit distance against the intended sentence; a glued word is a final token that is two consecutive intended words without the space. Ignoring accents leaves the errors that are not a missing accent: with no autocorrect at work, they are the keyboard's wrong keys.

## Taps

| lang | letter taps | wrong letter | of which a stray space | space taps | missed space | missed space landed on |
|---|---:|---:|---:|---:|---:|---|
| fr | 669 | 13 (1.9%) | 0 | 152 | 0 (0.0%) | - |
| fr-1110-typos | 168 | 0 (0.0%) | 0 | 43 | 0 (0.0%) | - |
| fr-1265 | 307 | 0 (0.0%) | 0 | 70 | 0 (0.0%) | - |
| fr-slang | 242 | 0 (0.0%) | 0 | 60 | 0 (0.0%) | - |

## Engine time per keystroke (ms)

The suggestion work a letter triggers and the autocorrect a space triggers, run one after the other on the replay's thread. Simulator on a Mac: compare runs with each other, never with a device.

| lang | key | taps | p50 | p95 | max |
|---|---|---:|---:|---:|---:|
| fr | letter | 669 | 0.18 | 0.94 | 15.39 |
| fr | space | 152 | 0.86 | 2.63 | 5.80 |
| fr-1110-typos | letter | 168 | 0.16 | 0.92 | 1.26 |
| fr-1110-typos | space | 43 | 0.59 | 2.85 | 3.29 |
| fr-1265 | letter | 307 | 0.58 | 0.97 | 1.78 |
| fr-1265 | space | 70 | 2.05 | 3.43 | 4.74 |
| fr-slang | letter | 242 | 0.16 | 0.84 | 1.53 |
| fr-slang | space | 60 | 1.23 | 2.21 | 2.68 |

## Autocorrect, per word the space bar committed

| lang | words | typed right, kept | typed wrong, fixed | **broken** (typed right, changed) | missed (typed wrong, kept) | of which accent only | **miscorrected** | glued | glued, split back |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 152 | 121 | 31 | **0** | 0 | 0 | **0** | 0 | 0 |
| fr-1110-typos | 43 | 37 | 6 | **0** | 0 | 0 | **0** | 0 | 0 |
| fr-1265 | 70 | 35 | 30 | **0** | 1 | 0 | **4** | 0 | 0 |
| fr-slang | 60 | 60 | 0 | **0** | 0 | 0 | **0** | 0 | 0 |

Wrong autocorrections are the two bold columns. A stray space splits one intended word over two commits; those halves count as typed wrong.

## Every word that did not come out right

| lang | outcome | intended | typed | final |
|---|---|---|---|---|
| fr-1265 | miscorrected | marché | mqrche | marche |
| fr-1265 | miscorrected | marché | mqrche | marche |
| fr-1265 | miscorrected | marché | lqrche | marche |
| fr-1265 | miscorrected | année | annes | an es |
| fr-1265 | missed | marche | lqeche | lqeche |

## Next-word prediction, after each space

| lang | spaces with a next word | next word first | next word in the bar (top 3) | bar empty |
|---|---:|---:|---:|---:|
| fr | 132 | 16 (12.1%) | 23 (17.4%) | 0 (0.0%) |
| fr-1110-typos | 32 | 4 (12.5%) | 7 (21.9%) | 0 (0.0%) |
| fr-1265 | 37 | 0 (0.0%) | 3 (8.1%) | 0 (0.0%) |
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

