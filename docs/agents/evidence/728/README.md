# #728 dictation stats: simulator evidence

Run on 2026-11-29. iPhone 17 simulator, iOS 26.5, French, Debug build of `feature/728-dictation-stats` (and of `develop` at `f586e76a` for `10`). Created by `verify-dictus-ios` and deleted after the run. No model downloaded, which is why the model card asks for one.

**Data: the Debug hook, not a seeded store file.** The app was launched with `-DictusDebugSeedDictationStats YES`, which replaces the dictation tally with 21 made-up days (`DictationStats.debugSeedDays`: 2 260 words over the last 7 days, a gap 5 days ago, about 140 words per minute) and, the History being entitled and empty, adds 5 dictations (3 French, 2 English). The switch was turned on with `-DictusDebugDictationStats YES`.

| File | State | What it shows |
| --- | --- | --- |
| `02-home-figure-pro.png` | switch on, Pro (14-day trial) | Home figure: « 7 derniers jours · 2 260 mots dictés · environ 27 min gagnées », chevron, share button |
| `03-stats-screen-pro.png` | switch on, Pro | « Vos statistiques »: per-day bars (one empty day), streaks 5 and 15 days, speaking pace 140 words per minute |
| `04-stats-screen-pro-bottom.png` | same, scrolled | Totals since the start, languages 63 % French / 37 % English, privacy line, time-saved formula |
| `05-share-sheet.png` | switch on, Pro | The system share sheet opened from the screen's share button, with the image's preview |
| `06-share-image.png` | switch on | The exact PNG handed to the share sheet, 1080 × 1350, copied from the App Group (Debug builds write it there) |
| `07-home-figure-free.png` | switch on, free (trial ended from Settings › Debug) | Same figure, lock instead of chevron |
| `08-paywall-from-figure.png` | free, after tapping the figure | The paywall (prices show « … »: the slimmed simulator has no StoreKit) |
| `09-home-switch-off-branch.png` | switch off, free, this branch | Home without the figure |
| `10-home-develop.png` | free, `develop` build, same simulator | Home on `develop` |

`09` and `10` were compared pixel by pixel at full resolution (1206 × 2622, decoded to BMP): **identical**.

Time saved in `02`: 2 260 words ÷ 52.24 words per minute = 2 595 s of typing, minus 967 s of audio = 1 628 s, rounded down to 27 min (`TimeSavedEstimate`).

## After merging `develop` (39af0c49), 2026-11-30

Merge commit `177e4327` on `feature/728-dictation-stats`, new simulator, same recipe. `develop` (#1122) moved the 2.1 keyboard features out of Expériences; the dictation stats switch stays there.

| File | State | What it shows |
| --- | --- | --- |
| `11-experiments-switch-off.png` | fresh install | Réglages › Clavier › Expériences: « Toucher adaptatif » and « Statistiques de dictée sur l'Accueil », both off |
| `12-home-switch-off-after-merge.png` | switch off, Pro (14-day trial) | Home without the figure |

`12` against the pre-merge capture in the same state (the run's `01-home-switch-off.png`, not kept here): the cards are pixel-identical; only rows 2247 to 2620 of 2622 differ, the floating tab bar, which this PR does not touch.

## Languages detected from the text, after merging `develop` (99ba10a1), 2026-12-10

Commit `e414877f` on `feature/728-dictation-stats` (merge `499b65c1`), new simulator, Debug build, `-DictusDebugDictationStats YES -DictusDebugSeedDictationStats YES`, Pro through a running 14-day trial. The seed saves six dictations as automatic detection (`AUTO` in the History) and unmeasured, like records from before the measure: three French, two English, and « Oui, merci ! » (2 words).

| File | State | What it shows |
| --- | --- | --- |
| `13-home-trial-badge-stats-card.png` | switch on, trial | Home: the « Pro · 14 jours restants » badge under the wordmark (7bd68a5a) and the stats card |
| `14-stats-screen-top.png` | same | The stats screen, top |
| `15-stats-screen-languages.png` | same, scrolled | Langues: Français 63 %, Anglais 37 %, and « 1 dictée trop courte pour être classée » |

None of the six records carries a language: the shares come from `NLLanguageRecognizer` on each stored text, measured when the stats read them (`DictationLanguageCache`), and the History file was left as seeded (checked: `measuredLanguage` absent from all six).
