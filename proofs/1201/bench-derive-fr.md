# Nano vs Parakeet vs Turbo on French drift (#1201, #1164)

Question: does Cohere Transcribe 2 Nano do better than Parakeet v3 in French, especially on the clips where Parakeet drifts into English or hallucinates?

**Answer: yes.** Parakeet drifts on 10 of the 56 French clips. Nano stays in French on all 10, and on the 9 French clips with a reference its pooled WER is 4.2 % against 28.5 % for Parakeet and 8.0 % for Turbo. Nano produced no invented sentence and no wrong number on any clip. Turbo hallucinated one looped sentence and returned nothing on two short clips.

## Method

- **Clips:** every French clip of `getdictus/dictus-test-voices` at `304ff27` (56 clips, 28.9 min): `elevenlabs/fr/` (5 TTS clips) and `pierre/fr/` + `pierre/a-verifier/fr/` (51 recordings of the maintainer). All are decoded so that Parakeet's drift is found by measurement, not by guessing.
- **Clip sources in the issues:** #552 used `moi` and sample1-3 (`pierre/fr/fr-01`, `fr-05`, `fr-06`, `fr-07`). #623 used Lecture1-3 and Natural1/3 (`fr-02`, `fr-03`, `fr-04`, `fr-08`, `fr-09`). #1068 used the 54 corpus clips that contain numbers, but it published no list and its harness was deleted, so the number check below covers every clip. #562, #554, #863 and #932 cite no corpus file.
- **Engines,** with `tools/stt-model-bench` of PR #1201 at `447d5ed4`, release build, unchanged:
  - Nano: `cohere-transcribe-2.0-nano-coreml/q8`, FluidAudio 0.18.6, language forced to French, capped-window recovery on. This is the app's path.
  - Parakeet: TDT v3, FluidAudio 0.18.6, `ASRConfig(parallelChunkConcurrency: 1)`.
  - Turbo: `openai_whisper-large-v3-v20240930_turbo_632MB`, WhisperKit 0.18.0, language forced.
- **Corpus wrapper:** a scratch manifest lists the 56 clips, with an empty `text` for the clips that have no reference, because the tool only decodes clips that carry one. The audio is read in place through symlinks.
- **WER** (clips with a reference): the `tokens`/`align` functions that `score.py` uses (lowercase, punctuation stripped, numbers not normalised), on the `warm` pass.
- **Clips without a reference:**
  1. Count common English function words (`the`, `you`, `is`, `that`…) per engine.
  2. Align Parakeet's output against Nano's and Turbo's.
  3. Read every flagged passage by hand.
  4. Then the reverse check: look for any Nano span of 3 or more words that neither Parakeet nor Turbo supports.
  5. Then compare the digits each engine writes.
- **Machine:** Apple M4 Pro, macOS 27, Swift 6.4.2, on 2026-12-09. Warm-pass speed on this Mac: Parakeet 111× real time, Nano 40×, Turbo 16×. A Mac's speed says nothing about an iPhone's.
- **Privacy:** the test-voices repo is private and holds personal recordings. Below are short excerpts only. Names, work content and personal content are masked.

## Pooled WER, French clips with a reference (9 clips, 924 words)

| | Nano | Parakeet v3 | Turbo |
|---|---|---|---|
| All 9 clips | **4.2 %** (39) | 28.5 % (263) | 8.0 % (74) |
| Without the 2 drifted clips (`fr-long-01`, `pierre/fr/fr-01`) | **4.8 %** (23 / 482) | 7.5 % (36) | 11.0 % (53) |

Nano counts spoken fillers (`euh`) and repetitions as words, which the references leave out. Its WER pays for that, and it stays the lowest anyway. On `fr-04-question-mark` its 15.4 % is the hyphen in `compte-rendu`, an artefact of the normalisation: the text is right.

## Where Parakeet drifts: excerpts side by side

| Clip | Parakeet v3 | Nano | Turbo |
|---|---|---|---|
| `elevenlabs/fr/fr-long-01` (TTS) | "petit point on my journey. This time I've repeated" | "Petit point sur ma journée. Ce matin, j'ai repris" | same as Nano |
| `pierre/fr/fr-01` | "The marchand de fruits" | "Le marchand de fruits" | same as Nano |
| `pierre/fr/fr-01` | a 25-word sentence missing ([masqué], personal content) | sentence present | sentence present |
| `pierre/fr/fr-03` | "la deriving of Swift 6. Swift 6 has been present during" | "la dernière version avant l'arrivée de Swift 6. Swift 6 a été présenté" | same as Nano |
| `pierre/fr/fr-06` | "And what is that when you did a mother in angle" | "quand tu disais des mots en anglais" | same as Nano |
| `pierre/fr/fr-23` | "and procedure for girl the SEO" | "en gros, une procédure pour gérer le SEO" | same as Nano |
| `pierre/fr/fr-24` | "je vais **jamais** utiliser à la main. At the base it was free" | "je vais l'utiliser à la main. A la base, c'était fait" | same as Nano |
| `pierre/fr/fr-30` | "une incohérence en It's not qu'on arrive" | "une incohérence en fait. Il faudrait vraiment qu'on arrive" | same as Nano |
| `pierre/fr/fr-37` | "et là I have de your consequence or [masqué]" | "et là, j'ai besoin de ton conseil ou bien [masqué]" | same as Nano |
| `pierre/fr/fr-37` | [masqué] number missing | number present | number present |
| `pierre/fr/fr-41` | "parce que the model is in angle" | "parce que le modèle est en anglais" | same as Nano |
| `pierre/fr/fr-42` | "**I think** in fact" | "Je **ne** pense **pas**, en fait" | "Je pense pas en fait" |

Twice the drift reverses the meaning (`fr-24`, `fr-42`) instead of only garbling it.

## Other engines' failures

| Clip | Failure |
|---|---|
| `pierre/fr/fr-03` | **Turbo hallucinates:** after "LLVM" it adds a looped sentence that is not in the audio ("…le compilateur de Swift utilise LLM et VM", twice). Turbo WER 27.0 %. |
| `pierre/fr/fr-10` (3 s) | **Turbo returns nothing.** Nano and Parakeet agree on the sentence. |
| `pierre/fr/fr-32` (0.9 s) | **Parakeet and Turbo return nothing.** Nano returns a 4-word sentence that matches the clip's name. |
| `pierre/a-verifier/fr/fr-06` | Turbo writes "J'ai le droit de l'essayer" where Nano and Parakeet have "j'ai trop hâte de l'essayer". |
| Nano | No span of 3 or more words unsupported by both other engines, except agreement forms ("aux petits oignons") and one 4-word false start that the others drop. No invented sentence. |

## Numbers (#1068)

On every clip, Nano writes the same digits as Parakeet and Turbo (`9h30`, `212`, `2014`, `5.10`, `135`, `180`…). It spells out none of them in words. The only lost number is Parakeet's, inside its drift on `fr-37`.

## Per clip

| Clip | Length | Source | WER Nano | WER Parakeet | WER Turbo | English words N / P / T | Verdict |
|---|---|---|---|---|---|---|---|
| `elevenlabs/fr/fr-01-spoken-punctuation.wav` | 4 s | folder `elevenlabs/fr/` | 20.0 % | 20.0 % | 20.0 % | 0 / 0 / 0 | no drift |
| `elevenlabs/fr/fr-02-appointment-numbers.wav` | 5 s | folder `elevenlabs/fr/` | 23.1 % | 23.1 % | 23.1 % | 0 / 0 / 0 | no drift |
| `elevenlabs/fr/fr-03-shopping.wav` | 4 s | folder `elevenlabs/fr/` | 0.0 % | 0.0 % | 0.0 % | 0 / 0 / 0 | no drift |
| `elevenlabs/fr/fr-04-question-mark.wav` | 5 s | folder `elevenlabs/fr/` | 15.4 % | 0.0 % | 15.4 % | 0 / 0 / 0 | no drift |
| `elevenlabs/fr/fr-long-01-workday-sync-fix.wav` | 72 s | #1164 bench (`long-codeswitch`) | 1.8 % | 76.8 % | 0.9 % | 1 / 63 / 1 | **Parakeet drifts** over the whole clip; Nano, Turbo clean |
| `pierre/fr/fr-01-reading-text-bloc1.wav` | 85 s | #552, #623 (`moi`) | 5.6 % | 24.3 % | 8.9 % | 2 / 8 / 2 | **Parakeet drifts** and **drops a sentence**; Nano, Turbo clean |
| `pierre/fr/fr-02-reading-wikipedia-swift-part1.wav` | 61 s | #623 (Lecture1) | 0.6 % | 4.2 % | 3.0 % | 0 / 1 / 0 | no drift |
| `pierre/fr/fr-03-reading-wikipedia-swift-part2.wav` | 68 s | #623 (Lecture2) | 8.5 % | 13.5 % | 27.0 % | 0 / 5 / 0 | **Parakeet drifts** (1 sentence); **Turbo hallucinates** a looped sentence |
| `pierre/fr/fr-04-reading-wikipedia-swift-part3.wav` | 58 s | #623 (Lecture3) | 2.4 % | 4.1 % | 2.4 % | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-05-model-comparison-notes.wav` | 107 s | #552 (sample1) | — | — | — | 3 / 3 / 3 | no drift |
| `pierre/fr/fr-06-streaming-model-notes.wav` | 87 s | #552 (sample2) | — | — | — | 0 / 24 / 0 | **Parakeet drifts** (~30 s); Nano, Turbo clean |
| `pierre/fr/fr-07-new-branch-feature.wav` | 17 s | #552 (sample3) | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-08-long-dictation-test.wav` | 73 s | #623 (Natural1) | — | — | — | 0 / 2 / 0 | isolated Parakeet intrusions (`and`, `that`) |
| `pierre/fr/fr-09-roadmap-update.wav` | 77 s | #623 (Natural3) | — | — | — | 1 / 2 / 1 | no drift |
| `pierre/fr/fr-10-sound-pleasant.wav` | 3 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | **Turbo returns nothing** |
| `pierre/fr/fr-11-sound-feedback.wav` | 9 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-12-top-pill.wav` | 2 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-13-pleasant-feel.wav` | 5 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-14-single-word.wav` | 2 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-15-app-sounds-review.wav` | 52 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-16-record-sounds.wav` | 9 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-17-hear-sounds-question.wav` | 5 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-18-recording-started.wav` | 7 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-19-computer-sound-question.wav` | 7 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-20-computer-sound.wav` | 5 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-21-recording-launched.wav` | 4 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-22-assistant-checkin.wav` | 14 s | folder `pierre/fr/` | — | — | — | 1 / 2 / 2 | no drift |
| `pierre/fr/fr-23-seo-kit-agent.wav` | 44 s | folder `pierre/fr/` | — | — | — | 1 / 5 / 1 | **Parakeet drifts** (1 passage) |
| `pierre/fr/fr-24-seo-kit-agent-followup.wav` | 32 s | folder `pierre/fr/` | — | — | — | 0 / 7 / 0 | **Parakeet drifts** (2 passages, meaning reversed) |
| `pierre/fr/fr-25-pull-request-issue-closing.wav` | 19 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-26-assistant-tools-advice.wav` | 70 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-27-apple-integration.wav` | 10 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-28-voice-to-voice.wav` | 9 s | folder `pierre/fr/` | — | — | — | 0 / 2 / 0 | no drift ("voice to voice" is spoken in English) |
| `pierre/fr/fr-29-keep-tool.wav` | 5 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-30-android-onboarding-bug.wav` | 64 s | folder `pierre/fr/` | — | — | — | 1 / 5 / 1 | **Parakeet drifts** (1 passage) |
| `pierre/fr/fr-31-store-verification-logic.wav` | 8 s | folder `pierre/fr/` | — | — | — | 1 / 1 / 1 | no drift |
| `pierre/fr/fr-32-not-understanding.wav` | 1 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | Parakeet and Turbo return nothing; Nano returns the sentence |
| `pierre/fr/fr-33-what-to-do.wav` | 2 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-34-privacy-concern.wav` | 12 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-35-company-identifier.wav` | 20 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-36-privacy-again.wav` | 6 s | folder `pierre/fr/` | — | — | — | 1 / 1 / 1 | no drift |
| `pierre/fr/fr-37-issue-triage-bot.wav` | 63 s | folder `pierre/fr/` | — | — | — | 1 / 9 / 1 | **Parakeet drifts** (2 passages, loses a number) |
| `pierre/fr/fr-38-issue-triage-followup.wav` | 10 s | folder `pierre/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/fr/fr-39-overnight-research-request.wav` | 37 s | folder `pierre/fr/` | — | — | — | 2 / 2 / 2 | no drift |
| `pierre/fr/fr-40-memory-limit-question.wav` | 13 s | folder `pierre/fr/` | — | — | — | 1 / 1 / 1 | no drift |
| `pierre/fr/fr-41-competitor-keyboard-test.wav` | 46 s | folder `pierre/fr/` | — | — | — | 0 / 11 / 0 | **Parakeet drifts** (1 passage) |
| `pierre/fr/fr-42-two-priorities.wav` | 73 s | folder `pierre/fr/` | — | — | — | 1 / 17 / 1 | **Parakeet drifts** (1 passage, meaning reversed) |
| `pierre/fr/fr-43-keyboard-priority.wav` | 54 s | folder `pierre/fr/` | — | — | — | 2 / 2 / 2 | no drift |
| `pierre/a-verifier/fr/fr-01-pause-text-a.wav` | 20 s | folder `pierre/a-verifier/fr/` | — | — | — | 1 / 1 / 1 | no drift |
| `pierre/a-verifier/fr/fr-02-pause-text-b.wav` | 17 s | folder `pierre/a-verifier/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/a-verifier/fr/fr-03-natural-paragraphs.wav` | 26 s | folder `pierre/a-verifier/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/a-verifier/fr/fr-04-smart-modes-thoughts.wav` | 60 s | folder `pierre/a-verifier/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/a-verifier/fr/fr-05-premium-features-thoughts.wav` | 48 s | folder `pierre/a-verifier/fr/` | — | — | — | 0 / 1 / 0 | no drift |
| `pierre/a-verifier/fr/fr-06-feature-feedback.wav` | 7 s | folder `pierre/a-verifier/fr/` | — | — | — | 0 / 0 / 1 | Turbo: one wrong phrase ("le droit" for "trop hâte") |
| `pierre/a-verifier/fr/fr-07-voice-note-translation-bug.wav` | 35 s | folder `pierre/a-verifier/fr/` | — | — | — | 0 / 0 / 0 | no drift |
| `pierre/a-verifier/fr/fr-09-release-plan.wav` | 72 s | folder `pierre/a-verifier/fr/` | — | — | — | 3 / 3 / 4 | no drift |

"English words" counts common English function words in the output. On French audio, a count well above the other engines marks a drift. "—" means the clip has no reference transcript, so no WER.
