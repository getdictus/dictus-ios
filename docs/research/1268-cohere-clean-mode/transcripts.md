# Cohere Nano, verbatim vs clean: transcripts (#1268)

Same recordings, same model files, same build (`tools/stt-model-bench`, FluidAudio 0.18.6,
`q8`, language forced), warm pass, Mac. **V** is what Dictus ships today (verbatim), **C** the
clean transcript mode. Polished lines are one run of the shipped Natural polish (Apple
Foundation Models, `polish-harness show`) on each.

Only clips that are safe to publish are here: the scripted filler set built by
`tools/stt-model-bench/fillers/make-corpus.sh`, and the ElevenLabs clips of dictus-test-voices.
Pierre's own recordings are in a private repository, so their transcripts are not reproduced;
the failing cases are quoted, a few words each, in [the study](../1268-cohere-clean-mode.md).

## Scripted fillers (macOS `say`, Thomas and Samantha)

### `fr-f01.wav`

- said: Euh, je voulais te dire que la réunion de demain est, euh, décalée à quinze heures.
- clean reference: Je voulais te dire que la réunion de demain est décalée à quinze heures.
- **V:** Euh, je voulais te dire que la réunion de demain est, euh, décalée à 15 heures.
- **C:** Je voulais te dire que la réunion de demain est, décalée à 15 heures.
- V polished: Euh, je voulais te dire que la réunion de demain est décalée à 15 heures.
- C polished: Je voulais te dire que la réunion de demain est décalée à 15 heures.

### `fr-f02.wav`

- said: Alors, hum, il faut que que je rappelle le client avant midi.
- clean reference: Alors, il faut que je rappelle le client avant midi.
- **V:** Alors, hum, il faut que que je rappelle le client avant midi.
- **C:** Alors, il faut que que je rappelle le client avant midi.
- V polished: Alors, il faut que je rappelle le client avant midi.
- C polished: Alors, il faut que je rappelle le client avant midi.

### `fr-f03.wav`

- said: Je pense que le le bug vient de la, euh, de la synchronisation.
- clean reference: Je pense que le bug vient de la synchronisation.
- **V:** Je pense que le le bug vient de la, euh, de la synchronisation.
- **C:** Je pense que le le bug vient de la, de la synchronisation.
- V polished: Je pense que le bug vient de là, de la synchronisation.
- C polished: Je pense que le bug vient de là, de la synchronisation.

### `fr-f04.wav`

- said: Tu peux, euh, tu peux m'envoyer le fichier ce soir ?
- clean reference: Tu peux m'envoyer le fichier ce soir ?
- **V:** Tu peux, euh, tu peux m'envoyer le fichier ce soir ?
- **C:** Tu peux, tu peux m'envoyer le fichier ce soir ?
- V polished: Tu peux, tu peux m'envoyer le fichier ce soir ?
- C polished: Tu peux m'envoyer le fichier ce soir ?

### `fr-f05.wav`

- said: Bon, euh, on n'a pas encore validé le budget, mais ça avance.
- clean reference: Bon, on n'a pas encore validé le budget, mais ça avance.
- **V:** Bon, euh, on n'a pas encore validé le budget, mais ça avance.
- **C:** Bon, on n'a pas encore validé le budget, mais ça avance.
- V polished: Bon, on n'a pas encore validé le budget, mais ça avance.
- C polished: Bon, on n'a pas encore validé le budget, mais ça avance.

### `fr-f06.wav`

- said: Hum, je ne suis pas sûr que ce soit une bonne idée.
- clean reference: Je ne suis pas sûr que ce soit une bonne idée.
- **V:** Hum, je ne suis pas sûr que ce soit une bonne idée.
- **C:** Je ne suis pas sûr que ce soit une bonne idée.
- V polished: Hum, je ne suis pas sûr que ce soit une bonne idée.
- C polished: Je ne suis pas sûr que ce soit une bonne idée.

### `fr-f07.wav`

- said: Il faudrait, euh, ajouter deux, non, trois lignes au tableau.
- clean reference: Il faudrait ajouter deux, non, trois lignes au tableau.
- **V:** Il faudrait, eux, ajouter deux, non, trois lignes au tableau.
- **C:** Il faudrait, eux, ajouter deux, non, trois lignes au tableau.
- V polished: Il faudrait, eux, ajouter deux, non, trois lignes au tableau.
- C polished: Il faudrait, eux, ajouter deux, non, trois lignes au tableau.

### `fr-f08.wav`

- said: En fait, euh, je crois que je vais, je vais rester à la maison demain.
- clean reference: En fait, je crois que je vais rester à la maison demain.
- **V:** En fait, euh, je crois que je vais, je vais rester à la maison demain.
- **C:** En fait, je crois que je vais, je vais rester à la maison demain.
- V polished: En fait, je crois que je vais rester à la maison demain.
- C polished: En fait, je crois que je vais rester à la maison demain.

### `fr-f09.wav`

- said: Je ne, euh, je ne veux pas livrer sans les tests.
- clean reference: Je ne veux pas livrer sans les tests.
- **V:** Je ne, euh, je ne veux pas livrer sans les tests.
- **C:** Je ne, eux, je ne veux pas livrer sans les tests.
- V polished: Je ne veux pas livrer sans les tests.
- C polished: Je ne, eux, je ne veux pas livrer sans les tests.

### `en-f01.wav`

- said: Um, I wanted to tell you that the meeting tomorrow is, uh, moved to three pm.
- clean reference: I wanted to tell you that the meeting tomorrow is moved to three pm.
- **V:** Um, I wanted to tell you that the meeting tomorrow is, uh, moved to 3 p.m.
- **C:** I wanted to tell you that the meeting tomorrow is, moved to 3 p.m.
- V polished: Um, I wanted to tell you that the meeting tomorrow is moved to 3 p.m.
- C polished: I wanted to tell you that the meeting tomorrow is moved to 3 p.m.

### `en-f02.wav`

- said: So, uh, I need to to call the client before noon.
- clean reference: So, I need to call the client before noon.
- **V:** So, uh, I need to, to call the client before noon.
- **C:** So, I need to call the client before noon.
- V polished: So, I need to call the client before noon.
- C polished: So, I need to call the client before noon.

### `en-f03.wav`

- said: I think the the bug comes from the, um, from the sync code.
- clean reference: I think the bug comes from the sync code.
- **V:** I think that the bug comes from the, uh, um, from the sync code.
- **C:** I think that the bug comes from the, from the sync code.
- V polished: I think that the bug comes from the sync code.
- C polished: I think that the bug comes from the sync code.

### `en-f04.wav`

- said: Can you, uh, can you send me the file tonight?
- clean reference: Can you send me the file tonight?
- **V:** Can you, uh, can you send me the file tonight?
- **C:** Can you, can you send me the file tonight?
- V polished: Can you send me the file tonight?
- C polished: Can you send me the file tonight?

### `en-f05.wav`

- said: Well, um, we haven't approved the budget yet, but it's getting there.
- clean reference: Well, we haven't approved the budget yet, but it's getting there.
- **V:** Well, um, we haven't approved the budget yet, but it's getting there.
- **C:** Well, we haven't approved the budget yet, but it's getting there.
- V polished: Well, we haven't approved the budget yet, but it's getting there.
- C polished: Well, we haven't approved the budget yet, but it's getting there.

### `en-f06.wav`

- said: Uh, I'm not sure that's a good idea.
- clean reference: I'm not sure that's a good idea.
- **V:** Uh, I'm not sure that's a good idea.
- **C:** I'm not sure that's a good idea.
- V polished: I'm not sure that's a good idea.
- C polished: I'm not sure that's a good idea.

### `en-f07.wav`

- said: We should, um, add two, no, three rows to the table.
- clean reference: We should add two, no, three rows to the table.
- **V:** We should, um, add two, no, three rows to the table.
- **C:** We should, add two, no, three rows to the table.
- V polished: We should add two, three rows to the table.
- C polished: We should add two, no, three rows to the table.

### `en-f08.wav`

- said: Actually, uh, I think I'll, I'll stay home tomorrow.
- clean reference: Actually, I think I'll stay home tomorrow.
- **V:** Actually, uh, I think I'll, I'll stay home tomorrow.
- **C:** Actually, I think I'll stay home tomorrow.
- V polished: Actually, I think I'll stay home tomorrow.
- C polished: Actually, I think I'll stay home tomorrow.

### `en-f09.wav`

- said: I don't, uh, I don't want to ship it without the tests.
- clean reference: I don't want to ship it without the tests.
- **V:** I don't, ah, I don't want to ship it without the tests.
- **C:** I don't, I don't want to ship it without the tests.
- V polished: I don't want to ship it without the tests.
- C polished: I don't want to ship it without the tests.

## ElevenLabs clips of dictus-test-voices

### `elevenlabs/fr/fr-01-spoken-punctuation.wav`

- **V:** Salut Camille, je serai en retard ce matin.
- **C:** identical

### `elevenlabs/fr/fr-02-appointment-numbers.wav`

- **V:** Le rendez-vous est fixé au 14 mars à 9h30, salle 212.
- **C:** identical

### `elevenlabs/fr/fr-03-shopping.wav`

- **V:** Pensez à acheter du pain, des tomates et un peu de fromage en rentrant.
- **C:** identical

### `elevenlabs/fr/fr-04-question-mark.wav`

- **V:** Pouvez-vous m'envoyer le compte-rendu de la réunion avant ce soir ? Point d'interrogation.
- **C:** identical

### `elevenlabs/en/en-01-move-meeting.wav`

- **V:** Hey Sarah, can we move tomorrow's meeting to three thirty in the afternoon?
- **C:** identical

### `elevenlabs/en/en-02-reminder.wav`

- **V:** Remind me to call the dentist and pick up the package from the post office.
- **C:** identical

### `elevenlabs/en/en-03-train-edinburgh.wav`

- **V:** The train from Edinburgh arrives at Platform 4 around noon.
- **C:** identical

### `elevenlabs/fr/fr-long-01-workday-sync-fix.wav`

- **V:** Bonjour à tous. Petit point sur ma journée. Ce matin, j'ai repris le problème de synchronisation qu'on traîne depuis la semaine dernière. J'ai créé une nouvelle branche à partir de Develop pour isoler le correctif parce que je ne voulais pas mélanger ça avec le reste. Après deux bonnes heures de recherche, j'ai fini par trouver l'origine du bug. Quand l'utilisateur ferme l'application pendant un enregistrement, le fichier temporaire n'est jamais supprimé et au lancement suivant, on relie des données à moitié écrites. La correction elle-même tient en une vingtaine de lignes, mais j'ai préféré ajouter trois tests pour être sûr que le problème ne revienne pas. J'ai ouvert la pull request vers 14h et Julien a déjà laissé quelques remarques, surtout sur le nom des fonctions. Rien de bloquant. Je pense pouvoir faire le merge demain matin, une fois que les tests auront tourné sur le téléphone de test. Cet après-midi, j'ai aussi relu la documentation de l'écran des réglages et j'ai noté deux phrases qui ne sont plus vraies depuis la dernière version. Je les corrige ce soir. Pour demain, il me reste à préparer la démo de jeudi et à trier les retours des testeurs. Il y en a une quinzaine qui sont arrivés depuis lundi. Si quelqu'un a cinq minutes pour relire mes changements avant midi, ce serait parfait. Merci et bonne soirée.
- **C:** identical

### `elevenlabs/en/en-long-01-workday-retry-fix.wav`

- **V:** Quick update for the team before I log off. Most of today went into the offline sync work. This morning, I finally tracked down the crash we saw on Monday. It only happened when the device lost its connection in the middle of an upload, and the retry logic kept the old request around, so the second attempt sent an expired token and the server rejected it. The fix was smaller than I expected, about 40 lines, but I rewrote the retry helper so it builds a fresh request every time instead of reusing the old one. I added unit tests for the three failure cases we know about, and they all pass locally. I pushed the branch around three and opened a pull request against develop. The build is green, but I'd like a second pair of eyes on the error handling before we merge, because it touches the login flow as well. After that, I spent an hour on the settings screen. The toggle for haptic feedback wasn't saving its state after a restart, which turned out to be a typo in the preferences key. That one is already merged. Tomorrow morning, I'm going to profile memory usage in the keyboard extension, since we're getting close to the limit again. And in the afternoon, I'll write the release notes for the next beta. If anyone has time before noon, please review the sync pull request. Thanks, and have a good evening.
- **C:** identical

