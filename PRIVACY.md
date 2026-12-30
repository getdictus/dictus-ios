# Politique de confidentialité — Dictus

*Dernière mise à jour : 29 décembre 2026*

## Résumé

Dictus est un clavier iOS de dictée vocale **100 % hors ligne**. Aucune donnée vocale, aucun texte dicté et aucune frappe ne quittent votre appareil. Jamais.

## Ce que fait Dictus

Dictus convertit votre voix en texte directement sur votre iPhone grâce à WhisperKit (Apple CoreML). Tout le traitement se fait localement, sans connexion internet.

## Pourquoi Dictus demande l'Accès complet

L'extension clavier iOS nécessite l'autorisation « Accès complet » (Full Access) **uniquement** pour accéder au microphone depuis le clavier. Sans cette autorisation, iOS interdit l'accès au micro dans une extension clavier.

Dictus n'utilise **aucune** des autres fonctionnalités rendues possibles par l'Accès complet :
- **Pas d'accès réseau** — aucune requête HTTP, aucun envoi de données
- **Pas de lecture du presse-papiers** — le contenu copié reste privé
- **Pas d'enregistrement des frappes** — seul le texte dicté est inséré
- **Pas d'accès aux contacts, à la localisation ou aux photos**

## Données stockées localement

Les seules données enregistrées sur votre appareil sont :
- **Préférences utilisateur** — langue, modèle sélectionné, réglages (via App Group UserDefaults)
- **Fichiers de modèles** — modèles de reconnaissance vocale téléchargés (WhisperKit CoreML)
- **Journaux de débogage** — logs techniques pour diagnostiquer les problèmes (aucun contenu de transcription). Ils nomment l'application depuis laquelle une dictée a été lancée — par exemple Messages ou WhatsApp — jamais ce qui y a été dicté
- **Journal de diagnostic** — pour chaque dictée, avec ou sans Dictus Pro, et pour chaque message vocal traité par un mode intelligent : le texte produit par la reconnaissance vocale, le texte après votre vocabulaire personnalisé, le texte corrigé, et des mesures techniques (langue, modèle, durées de traitement, résultat). Il sert à diagnostiquer la qualité de la transcription. Il est enregistré dans le conteneur partagé de l'app (App Group), sur votre appareil uniquement. L'app Dictus en efface les entrées de plus de 7 jours à chaque ouverture et chaque fois que vous y revenez (une entrée peut donc rester au-delà de 7 jours tant que l'app n'est pas ouverte) ; l'écran de diagnostic et son export ne montrent jamais que les 7 derniers jours. Vous pouvez le vider à tout moment depuis Réglages > Transcription > Effacer l'historique, qui efface aussi l'historique de dictée, ou depuis l'écran de diagnostic. Une entrée en cours d'écriture au moment même où vous effacez l'historique peut rester dans le fichier jusqu'à une ouverture ou un retour ultérieur dans l'app. Il n'est visible et exportable que depuis cet écran masqué, et n'est jamais envoyé
- **Enregistrement d'une dictée qui a échoué** — quand la transcription échoue, ou quand le mode intelligent d'une dictée faite dans l'app Dictus ne donne aucun texte, et seulement dans ces cas, l'audio de la dictée est gardé sur votre appareil, avec le nom du mode intelligent choisi s'il y en a un, pour que vous puissiez réessayer. Il reste dans l'espace privé de l'app Dictus, n'est pas inclus dans les sauvegardes et n'est jamais envoyé. Il est supprimé dès que la transcription réussit, avec son mode intelligent s'il y en a un (ou sans lui si la dictée est trop courte pour ce mode, ou si la liste obtenue a trop peu d'éléments), et que son texte est enregistré, quand vous le supprimez depuis l'accueil, avec Réglages > Transcription > Effacer l'historique, ou après 7 jours (à l'ouverture suivante de l'app). Une dictée de moins de 0,5 seconde n'est pas gardée. Dictus garde 5 enregistrements au maximum : au sixième, le plus court est supprimé, même avant 7 jours, et c'est le nouveau qui n'est pas gardé s'il est plus court que les 5 autres. Si l'historique de dictée n'est pas actif, ou si le texte retrouvé n'a pas pu y être enregistré, ce texte prend la place de l'audio, au même endroit, et il est supprimé après 7 jours (à l'ouverture suivante de l'app). Dictus garde 5 de ces textes au maximum : au sixième, le plus ancien est supprimé, même avant 7 jours. Vous pouvez les supprimer depuis l'accueil ou avec Effacer l'historique. L'audio d'une dictée réussie n'est jamais enregistré
- **Dernier texte que le clavier n'a pas pu taper** — quand vous avez quitté le champ avant la fin d'une dictée, par exemple. Dictus en garde un seul, texte uniquement, avec ou sans Dictus Pro et même si l'historique est désactivé, dans le conteneur partagé de l'app (App Group), sur votre appareil uniquement. Si le réglage « Coller la transcription » est activé, le clavier propose de le coller pendant 10 minutes, et le texte reste enregistré ensuite, sans limite de durée. S'il est désactivé, le clavier propose de l'ouvrir dans Dictus, sans limite de durée, jusqu'à ce que le texte soit supprimé. Il est supprimé quand vous le collez avec ce bouton, quand vous l'ouvrez dans Dictus depuis le clavier, quand vous commencez une nouvelle dictée ou avec Réglages > Transcription > Effacer l'historique.
- **Texte de votre dernière dictée** — avec ou sans Dictus Pro et même si l'historique est désactivé, le conteneur partagé de l'app (App Group) garde aussi le texte de votre dernière dictée, tapée ou non, sur votre appareil uniquement : c'est par là que l'app et le clavier se le transmettent. Il y reste jusqu'à ce qu'une dictée suivante le remplace, sans limite de durée. Réglages > Transcription > Effacer l'historique le supprime. Si une dictée est en cours d'insertion à ce moment-là, le clavier peut encore la taper, une seule fois au plus ; il ne la tape pas si vous avez quitté le champ ou si le délai est passé ; la dictée en cours d'insertion est effacée une fois terminée, tapée ou non ; si iOS a fermé Dictus entre-temps, elle est effacée dès que le clavier ne peut plus la taper : à l'ouverture suivante de l'app si ce délai est passé, sinon à la fin de ce délai, ou à votre retour dans l'app si iOS l'a suspendue entre-temps. Une dictée encore en cours d'enregistrement ou de transcription à ce moment-là compte comme une nouvelle dictée : son texte est gardé
- **Messages vocaux partagés avec Dictus** (Dictus Pro) — l'audio est gardé sur votre appareil jusqu'à sa transcription, puis supprimé. Si la transcription échoue et peut être retentée, il reste jusqu'à ce que vous ayez vu cet échec dans Dictus et fermé l'écran. Le texte, et le résultat de son mode intelligent s'il y en a un, vont dans l'historique de dictée. Si l'historique est désactivé, ils restent jusqu'à ce que vous fermiez l'écran de Dictus qui les présente ; si vous lisez le texte dans le clavier, ils sont supprimés au plus tard la prochaine fois que vous ouvrez l'app ou y revenez. Dictus garde ainsi 20 messages terminés au maximum, échecs compris : au-delà, le plus ancien est supprimé, même non lu. Une copie du texte est proposée au clavier pendant 15 minutes après sa dernière utilisation, puis supprimée à l'ouverture suivante de l'app. Réglages > Transcription > Effacer l'historique supprime tout, audio et texte, y compris un message en attente ou en cours de transcription. Un message que vous êtes en train de partager à ce moment-là compte comme un nouveau message : il est normalement gardé, mais il peut être perdu si son partage prend plus d'une minute. Si iOS interrompt un partage, son audio peut rester sur l'appareil, sans être transcrit ; Dictus le supprime quand vous ouvrez l'app, ou y revenez, plus d'une heure après. Rien n'est envoyé
- **Historique de dictée** (Dictus Pro) — vos 200 dernières transcriptions, texte uniquement, jamais l'audio. Rien n'est enregistré sans Dictus Pro actif (essai, abonnement ou achat à vie), et vous pouvez l'effacer à tout moment depuis Réglages > Transcription > Effacer l'historique, même après la fin de Dictus Pro. Ce bouton vide aussi le journal de diagnostic

Ces données ne quittent jamais votre appareil sauf si vous choisissez explicitement d'exporter les logs de débogage ou le journal de diagnostic.

## Collecte de données

**Dictus ne collecte aucune donnée.**

- Pas d'analytiques
- Pas de suivi (tracking)
- Pas de SDK tiers collectant des données
- Pas de publicité

L'étiquette de confidentialité App Store de Dictus est : **« Données non collectées »**.

## Sécurité

Toutes les données restent sur votre appareil. Il n'y a pas de serveur Dictus, pas de base de données cloud, pas de compte utilisateur.

## Contact

Pour toute question relative à la confidentialité :
**pierre@pivi.solutions**

---

# Privacy Policy — Dictus

*Last updated: December 29, 2026*

## Summary

Dictus is an iOS voice dictation keyboard that works **100% offline**. No voice data, no transcribed text, and no keystrokes ever leave your device. Period.

## What Dictus does

Dictus converts your voice to text directly on your iPhone using WhisperKit (Apple CoreML). All processing happens locally, with no internet connection required.

## Why Dictus requests Full Access

The iOS keyboard extension requires "Full Access" permission **solely** to access the microphone from the keyboard. Without this permission, iOS blocks microphone access in keyboard extensions.

Dictus does **not** use any of the other capabilities that Full Access enables:
- **No network access** — no HTTP requests, no data transmission
- **No clipboard reading** — your copied content stays private
- **No keystroke logging** — only dictated text is inserted
- **No access to contacts, location, or photos**

## Data stored locally

The only data saved on your device:
- **User preferences** — language, selected model, settings (via App Group UserDefaults)
- **Model files** — downloaded speech recognition models (WhisperKit CoreML)
- **Debug logs** — technical logs for diagnosing issues (no transcription content). They name the app a dictation was started from — Messages or WhatsApp, for instance — never what was dictated into it
- **Diagnostic journal** — for every dictation, with or without Dictus Pro, and for every voice message processed by a Smart Mode: the text produced by speech recognition, the text after your custom vocabulary, the polished text, and technical measurements (language, model, processing times, outcome). It is used to diagnose transcription quality. It is stored in the app's shared container (App Group), on your device only. The Dictus app removes entries older than 7 days each time it opens and each time you return to it (so an entry can stay past 7 days while the app is not opened); the diagnostic screen and its export only ever show the last 7 days. You can empty it at any time from Settings > Transcription > Clear history, which also erases the dictation history, or from the diagnostic screen. An entry being written at the very moment you clear the history can stay in the file until a later opening of the app or a later return to it. It is visible and exportable only from that hidden screen, and never sent
- **Recording of a failed dictation** — when a transcription fails, or when the Smart Mode of a dictation made in the Dictus app gives no text, and only then, the audio of the dictation is kept on your device, with the name of the Smart Mode you had chosen, if any, so you can try again. It stays in the Dictus app's private storage, is left out of backups and is never sent. It is deleted as soon as the transcription succeeds, with its Smart Mode if there is one (or without it if the dictation is too short for that mode, or if the list it gives has too few items), and its text is saved, when you delete it from Home, with Settings > Transcription > Clear history, or after 7 days (the next time the app opens). A dictation under 0.5 seconds is not kept. Dictus keeps at most 5 recordings: at the sixth, the shortest one is deleted, even before 7 days, and the new one is not kept if it is shorter than the 5 others. If dictation history is not active, or if the recovered text could not be saved there, that text takes the place of the audio, in the same storage, and it is deleted after 7 days (the next time the app opens). Dictus keeps at most 5 of these texts: at the sixth, the oldest one is deleted, even before 7 days. You can delete them from Home or with Clear history. The audio of a dictation that worked is never saved
- **Last text the keyboard could not type** — when you left the field before a dictation ended, for example. Dictus keeps only one, text only, with or without Dictus Pro and even with history off, in the app's shared container (App Group), on your device only. If the "Paste transcription" setting is on, the keyboard offers to paste it for 10 minutes, and the text stays saved after that, with no time limit. If it is off, the keyboard offers to open it in Dictus, with no time limit, until the text is deleted. It is deleted when you paste it with that button, when you open it in Dictus from the keyboard, when you start a new dictation, or with Settings > Transcription > Clear history.
- **Text of your last dictation** — with or without Dictus Pro and even with history off, the app's shared container (App Group) also keeps the text of your last dictation, typed or not, on your device only: this is how the app and the keyboard pass it to each other. It stays there until a later dictation replaces it, with no time limit. Settings > Transcription > Clear history deletes it. If a dictation is being inserted at that moment, the keyboard can still type it, once at most; it does not type it if you have left the field or if the time has passed; the dictation being inserted is erased once finished, typed or not; if iOS has closed Dictus in the meantime, it is erased as soon as the keyboard can no longer type it: at the next app opening if that time has passed, otherwise when it ends, or when you return to the app if iOS suspended it in the meantime. A dictation still being recorded or transcribed at that moment counts as a new one: its text is kept
- **Voice messages shared with Dictus** (Dictus Pro) — the audio is kept on your device until it is transcribed, then deleted. If the transcription fails and can be tried again, it stays until you have seen that failure in Dictus and closed the screen. The text, and the result of its Smart Mode if there is one, go to the dictation history. If history is off, they stay until you close the Dictus screen that shows them; if you read the text in the keyboard, they are deleted at the latest the next time you open the app or return to it. Dictus keeps at most 20 finished messages this way, failures included: beyond that, the oldest one is deleted, even unread. A copy of the text is offered to the keyboard for 15 minutes after its last use, then deleted the next time the app opens. Settings > Transcription > Clear history deletes all of it, audio and text, including a message waiting or being transcribed. A message you are sharing at that very moment counts as a new one: it is normally kept, but it can be lost if sharing it takes more than a minute. If iOS interrupts a share, its audio can stay on the device, without being transcribed; Dictus deletes it when you open the app, or return to it, more than an hour later. Nothing is sent
- **Dictation history** (Dictus Pro) — your last 200 transcriptions, text only, never the audio. Nothing is stored without active Dictus Pro (trial, subscription or lifetime purchase), and you can erase it at any time from Settings > Transcription > Clear history, including after Dictus Pro ends. That button empties the diagnostic journal too

This data never leaves your device unless you explicitly choose to export the debug logs or the diagnostic journal.

## Data collection

**Dictus collects no data.**

- No analytics
- No tracking
- No third-party SDKs collecting data
- No advertising

Dictus's App Store privacy nutrition label is: **"Data Not Collected"**.

## Security

All data stays on your device. There is no Dictus server, no cloud database, no user account.

## Contact

For any privacy-related questions:
**pierre@pivi.solutions**
