# Dictus Pro: purchase, hub and trial

- **ID:** `pro.subscription`
- **Tier:** Pro
- **Targets:** DictusApp + DictusCore
- **Screens:** `app.pro.hub`, `app.paywall`, `app.pro.trial-announcement`, `app.settings.appearance`, `app.settings.app-icon` — see [screens.md](screens.md)

## Sub-features

- `pro.hub`: Dictus Pro hub, for the running trial, subscribers and lifetime owners (#216, #913): the large hero (glowing icon tile, « Dictus Pro », « Votre voix, sans limites »), the four large cards with « Activé » / « Désactivé » and a chevron, each pushing its feature screen (with its own bar and `BackButton`), and the cross floating top left (`proHub.close`, no navigation bar). During the trial the cards are followed by « Plus que N jours d’essai gratuit » with the end date, then « Continuer avec Dictus Pro » (`proHub.continueToOffers`), which opens the paywall in a full-screen cover; its cross returns to the hub. Subscriber and lifetime: the membership card, nothing to sell.
- `pro.paywall`: The paywall, for Free (no trial) and the end of the trial, and the offers the trial hub opens; one screen with no scroll down to an iPhone SE (#913). No navigation bar: the cross floats top left (`paywall.close`). The large hero at the top (icon tile and « Dictus Pro », no tagline; a smaller tile on an iPhone SE, the same geometry as the hub so the logo does not move when the hub opens it), the headline, four checkmark lines (informational: no chevron, not tappable), yearly and lifetime as radio rows, the monthly behind « Voir toutes les formules » (inserted without animation), then the pinned footer: « Continuer avec Dictus Pro », the billed price line, « Restaurer les achats · Saisir un code », « Conditions d’utilisation · Confidentialité ». The content spreads over the height (no gap above the CTA on a tall iPhone). The lifetime scope line under the rows always keeps its height and shows by opacity while « À vie » is selected, so selecting a plan moves nothing; its ⓘ opens the full sentence. Selecting a plan animates only the radio, the card border and the price line.
- `pro.restore`: Restore purchases.
- `pro.redeem-code`: « Saisir un code » / « Redeem a code », under Restore purchases (#787): opens Apple's offer code sheet. Shown wherever plans are sold, like Restore.
- `pro.trial`: A 14-day trial announced at the end of onboarding.
- `pro.trial-end`: End-of-trial paywall (the paywall only, no hub), one screen since #913: « Votre essai est terminé », a one-line recap (« En 14 jours : 6 638 mots dictés, 1 h 22 min gagnées », each value left out at zero), the plans, « Garder Dictus Pro » and « Continuer gratuitement ».
- `pro.demo`: « Voir la démonstration » on each Pro feature's page.
- `pro.accent-color`: Réglages → Apparence (#1186, #1195, picker reworked in #1235, palette v2 in #1248), on every build, the App Store one included, since the « Couleurs d’accent Pro » switch was retired (Pierre, 2026-12-18): a preview card (the logo, a Dynamic Island sample, the keyboard's top bar with its mic pill, a filled button; `settings.appearance.preview`), then « Couleur d’accent » with eight tiles in this order: Bleu, Rose, Pêche, Miel, Menthe, Lagon, Lavande, Ardoise (`settings.appearance.swatch.<blue|rose|peach|honey|mint|lagoon|lavender|slate>`). There is no « Personnalisée » tile and no « Bleu ajusté » switch any more (#1248). Rule v2 (`AccentDerivation`): each colour is **one value in light and dark mode** — the fill (mic pill, buttons, badges, « Coller », the logo's centre bar, the download disc, the trial capsule) and the colour's own very dark ink on it; a pastel is a fill, never text, so text in the colour reads as its ink in light mode and the pastel in dark mode, and titles (« Dictus Pro » on Accueil, the hub and the paywall) are black or white with an underline in the colour. Ardoise is a mid slate gray `#70757C` with white on it, the colour for people who want none. In dark mode the colour's very dark family replaces navy (`dictusBackground`/`dictusSurface`, the swipe-back screen, the Live Activity banner; lavender `#120C1C`, slate `#111214`); light backgrounds are unchanged. The selected tab (« Accueil », « Réglages »…) is drawn in the fill (`Color.dictusTabSelectedFollowsAccent`, one line to turn back to black/white). On every build, the acting return key takes the accent's fill with its ink, Dictus blue `#3D7EFF` instead of the system blue on Bleu; its glyph turns to the key's text colour while pressed (#1249). Bleu keeps the shipped values (gradient title, blue glyphs, navy dark mode). With Pro, a tap stores the colour and the whole app repaints at once, and the Live Activity at its next update, not instantly. The keyboard follows (#1186 PR 3, `AccentRefresh`): a keyboard on screen repaints its mic pill and « Coller » on the app's Darwin ping (`com.pivi.dictus.accentChanged`); the return key repaints on the same ping (`AccentTheme.didChange`, #1305), and reads its fill and ink again when a press ends (#1249). Pro starting or ending while the app runs sends the same ping (`MainTabView`), so a keyboard left open follows it; Pro ending while the app is not running reaches the keyboard at its next appearance. The swipe trail stays Apple's grey (#1218). Without Pro, a « PRO » badge, and a tap tries the colour on the preview and in the app only until the screen is left: nothing is stored, the keyboard stays blue.
- `pro.app-icon`: Réglages → Apparence → « Icône de l’app » (#1237), a setting of its own, independent of the accent, on every build too: the row under the colours shows the chosen icon and its name (`settings.appearance.appIcon`) and opens the icon tiles, Bleu Dictus (default, the primary and App Store icon) then Rose, Abricot, Miel, Pistache, Menthe, Lagon, Lavande, Lilas and, once PR #1255 is merged, Ardoise (`settings.appIcon.<dictusBlue|rose|apricot|honey|pistachio|mint|lagoon|lavender|lilac|slate>`). Since #1248 every icon is built as the Dictus logo, the same in light and dark mode: a dark tile of the hue, a light centre bar, white side bars at 45 % and 65 % (Ardoise: a near-black blue-gray tile `#23272C → #101419` with a light gray bar). With Pro, a tap stores the choice and iOS switches the Home Screen icon after its own alert (« Vous avez modifié l’icône de « Dictus » »), which no public API hides. A refused change puts the previous tile back and says « L’icône n’a pas pu être changée. ». Without Pro the tiles are locked, footer « Disponible avec Dictus Pro ». Pro ending brings the primary icon back (one alert, `AppIconSwitcher.entitlementRefreshed`); Pro returning restores the chosen icon.

## How to get to it (user POV)

1. Dictus → Réglages → Dictus Pro (once Pro is on sale): the paywall for Free and after the trial, the Pro hub during the trial and for subscribers.
2. Choose a plan; or start the trial offered at the end of onboarding.

## Driving it with axe + Argent

```bash
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.debugProEntitlementForced -bool YES
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Dictus Pro, Pro actif"
.claude/skills/verify-dictus-ios/scripts/evidence.sh pro-hub
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id proHub.close
```

Trial hub, then the paywall it opens (#913):

```bash
# Réglages → Developer → « Forget the trial (Keychain, mirror, counters, paywall) », then « Start a fresh 14-day trial »
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Dictus Pro, Pro · 14 jours restants"
.claude/skills/verify-dictus-ios/scripts/evidence.sh pro-hub-trial
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id proHub.continueToOffers   # on an iPhone SE, scroll the hub first
.claude/skills/verify-dictus-ios/scripts/evidence.sh pro-hub-offers
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id paywall.close              # back to the hub
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id proHub.close
```

Trial states can be forced from Réglages → Developer → « Reverse trial (#593) » (Debug builds).

Home's « Dictus Pro » card, blank-area tap (#1331). Tap between the text and the chevron, never the text: the text answered even while the rest of the card did not. Run it on an iPhone and on an iPad, where the blank part is most of the card.

```bash
# iPad: DICTUS_VERIFY_DEVICE_TYPE=com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB before launch.sh
.claude/skills/verify-dictus-ios/scripts/launch.sh --skip-onboarding
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.debugProEntitlementForced -bool YES
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-label "Commencer mon essai gratuit"   # only if the trial announcement is up
axe tap -x 300 -y 588 --udid <udid>          # iPhone 17; iPad Pro 13-inch in portrait: -x 600 -y 862
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-id proHub.close
```

The points are for a device with no model and the trial running. With another Home, read the card's frame (`axe describe-ui`, label « Dictus Pro, 4 fonctionnalités actives ») and tap at its mid-height, about 85 pt from its right edge on an iPhone, near its middle on an iPad. Before and after captures: [`proofs/1331`](https://github.com/getdictus/dictus-ios/tree/proofs/1331/proofs/1331).

Accent colour and app icon (#1186, #1235), Debug build in the simulator. Every step needs Pro active: without Pro the tiles can be tried but nothing is stored. A TestFlight build does not read `dictus.debugProEntitlementForced`, and `drive.sh` does not reach a physical device: there, Pro comes from a real entitlement (a sandbox subscription or the trial), and the steps below are followed by hand: the eight tiles of Apparence (Ardoise last) in light and dark mode, the keyboard's return key, mic pill and « Coller » in the colour, then « Icône de l’app ».

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.debugProEntitlementForced -bool YES
.claude/skills/verify-dictus-ios/scripts/drive.sh relaunch
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.appearance        # scroll to « Clavier » first
.claude/skills/verify-dictus-ios/scripts/evidence.sh appearance-picker              # preview card, eight tiles (the last « Ardoise »), « Icône de l’app » row
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.appearance.swatch.lavender   # blue, rose, peach, honey, mint, lagoon, lavender, slate
.claude/skills/verify-dictus-ios/scripts/evidence.sh appearance-lavender           # lavender fill with dark violet ink, selected tab « Réglages » in lavender
```

Stored values from before #1248 (#1238 mapping, extended): write one and relaunch, Apparence shows the colour it maps to. `violet` → Lavande, `orchid` → Rose, `teal` → Lagon, `gold` → Miel, `graphite` and `charcoal` (#1248's first round) → Ardoise, `custom` (the removed free picker) → Bleu:

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh set-default dictus.accent.palette -string charcoal  # set-default relaunches the app
.claude/skills/verify-dictus-ios/scripts/drive.sh tab Réglages
axe swipe --start-x 200 --start-y 650 --end-x 200 --end-y 300 --udid <udid>          # Réglages opens at its top: bring « Apparence » on screen, or tap-id refuses it
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.appearance
.claude/skills/verify-dictus-ios/scripts/evidence.sh appearance-charcoal-reads-slate   # « Ardoise » selected
```

Return key and pill in the colour (#1248): `drive.sh select-keyboard` in Safari's address bar, type one letter so the return key acts (Go), screenshot: the return key and the mic pill are drawn in the fill with the colour's ink, in light and in dark mode. « Coller » needs a capture of its own: suggestions take the bar's centre before it (`ToolbarCentreSlot`), so the letter typed above hides it. With Full Access on, copy fresh text (`xcrun simctl pbcopy <udid>`), open the keyboard on an empty field with no suggestion showing, then screenshot the pill. The keys are inside the keyboard's remote view, so the screenshot is the evidence. A colour changed while the keyboard stays open moves the pill at once (Darwin ping) and the return key after its next press, or at the next opening.

App icon (#1237), from the Apparence screen. A fresh install starts on Bleu Dictus, so Rose is a change and iOS shows its alert; if Rose is already the icon, `AppIconSwitcher` makes no call and no alert comes: pick another icon first and dismiss its alert.

```bash
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.appearance.appIcon
M=$(.claude/skills/verify-dictus-ios/scripts/drive.sh log-mark)
.claude/skills/verify-dictus-ios/scripts/drive.sh tap-id settings.appIcon.rose      # dictusBlue, rose, apricot, honey, pistachio, mint, lagoon, lavender, lilac, slate (#1255)
.claude/skills/verify-dictus-ios/scripts/evidence.sh app-icon-alert                 # iOS alert with the rose icon
axe tap -x 201 -y 506 --udid <udid>                                                 # « OK »: the alert is SpringBoard's and not in the app's tree, so tap-label OK fails (iPhone 17, 2026-12-14)
.claude/skills/verify-dictus-ios/scripts/drive.sh wait-log 'AppIconSwitcher.*icon=AppIcon-Rose.* ok' 10 "$M"   # only lines after this change
xcrun simctl terminate <udid> com.pivi.dictus                                       # back to the Home Screen; `axe button home` and a bottom-edge swipe left Dictus in front (2026-12-14)
.claude/skills/verify-dictus-ios/scripts/evidence.sh home-icon-rose
```

## Gotchas

- **Prices need simslim's `store` category.** On the slimmed device `launch.sh` creates, `loadProducts` fails with « Impossible de communiquer avec une application d'aide » (StoreKit's daemon is disabled) and the paywall's buy button stays at « … ». `simslim on <udid> --keep com.apple.remindd --except store` (reboots the device, keeps the install) brings the prices back: on 2026-10-22 an iPhone 17 / iOS 26.5 device showed Yearly $39.99 and Lifetime $79.99 (US storefront). That proves the paywall renders its plans, not that App Store Connect serves the real prices to a French account: that stays a device check.
- **Not driven in the simulator:** a purchase or a restore.
- **Redeem a code (#787):** on the paywall (Free, or the offers opened from the trial hub), `drive.sh tap-id paywall.redeemCode`, in the pinned footer: no scroll. With simslim's `store` category on, Apple's sheet opens (« Activer l'offre » / « Redeem Offer », a Code field, Continuer); its cross sits at about (363, 100) pt and closing logs `storeKit action=offerCodeSheetClosed details=result=success`. On the default slimmed device the sheet cannot open and the log says `subscriptionError action=offerCodeRedemption error=Impossible de communiquer avec une application d’aide.` Redeeming a code is not driven: it needs a sandbox offer code from App Store Connect on an iPhone. Captures: `docs/agents/evidence/787/`.
- **Trial states (#593):** the end-of-onboarding announcement raises itself (`proTrial action=announcementShown details=kind=newUser`). Réglages → Developer → « Reverse trial (#593) » drives the rest: « Move to the last 2 days » (Home card, Settings badge and the keyboard panel's « Pro · 2 days left » pill), « End the trial now » (end-of-trial paywall, one screen since #913; seed `dictus.dictationTally` in the App Group with `{"<yyyy-MM-dd>": {words, audioSeconds}}` for the recap line to show), « Forget the trial » + « Forget What's new » then relaunch (What's new, then `kind=existingUser`).
- **An ineligible device cannot be simulated.** `SmartModeAvailability.deviceIsCapable` reads Apple Intelligence availability, which a simulator takes from the host Mac: a device created as `iPad-Pro--11-inch-` (A12X, `iPad8,1`) still reports capable and shows every promotion. The ineligible branch is covered by `ProTrialTests.testAnIneligibleDeviceNeverStartsATrialAndIsNeverPromotedTo` and the `deviceCanRunSmartModes: false` cases of `OnboardingStepTests` and `WhatsNewTests`; the device check stays on the iPad.
- **Reinstall over an ended trial (#837):** the Keychain record survives `xcrun simctl uninstall`, the App Group does not. Seed with « End the trial now », uninstall, reinstall, `set-default dictus.onboardingStep -string completion`, tap `onboarding.primary`: the **ordinary** paywall opens, no « essai terminé », no recap. Log: `proTrial action=restoredEndedBeforeInstall` at launch, then `endOfTrialPaywallShown details=framing=standard`. Closing it (cross or « Continuer gratuitement ») shows the monthly offer once, as the end-of-trial paywall does; the same ordinary paywall opened from Réglages or Home never does. An install that lived through its trial still logs `framing=trialEnded`.
- Do not set `dictus.proActive`: `SubscriptionManager` resets it at launch.
- **The four paywall entry points (#279)** show together only for a non-subscriber with no running trial: « End the trial now », then « Continuer gratuitement ». Home Pro card, Home locked « Historique » hint, Réglages → Dictus Pro, and the keyboard panel's « Dictus Pro » pill (☰ held, left of the gear). The pill opens `dictus://open?source=keyboard&intent=pro`: the log shows `<KBD> … openDictusApp details=intent=pro` then `<APP> … keyboardProIntent`. Captures of all four in FR, EN and iPad: `docs/agents/screens/279/`.
- **English device:** `drive.sh full-access` and `select-keyboard` look for French system labels. On `--lang en` they are « Allow Full Access », « Allow » / « Don’t Allow », « Next keyboard » and « Dictus, Multiple languages ».
- **iPad:** The app runs natively. Read the current window frames after resizing or rotating. The paywall and hub close at the upper right, clear of the window controls. In Safari the Dictus bar sits under the system shortcut bar, about 66 pt below `inputView`'s top, so `kbd` offsets miss it. The pill opens Dictus as a window over Safari, and Safari's keyboard covers the paywall's plans until Dictus is brought forward.
- **One screen (#913):** the paywall and the hub switch to the compact hero and tighter spacing when the screen is under 700 pt tall (iPhone SE: about 650 pt under the status bar). Fit measured on iPhone 17 Pro Max, iPhone 17 and iPhone SE (3rd generation), FR/EN/DE/ES, light and dark. Known limit: on an iPhone SE, the offers opened from the trial hub with all three plans shown and « À vie » selected scroll a little (the days-left line takes the room).
- **Same hero on hub and paywall (#913):** measured hero frame, hub → offers: iPhone 17 Pro Max y = 70.0 on both, « Dictus Pro » bottom 214.1 on both; iPhone SE y = 22.0, bottom 104.0. Plan switching measured with the headline's frame (unchanged through Annuel → À vie → Annuel). Recordings: `docs/agents/evidence/913/plan-switch-iphone17promax.mp4`, `plan-switch-iphonese.mp4`.
- **Captures (#913):** the current screens are in `docs/agents/evidence/913/`: `after-free-light-iphone17promax-fr.png`, `after-free-light-iphonese-fr.png`, `after-trial-ended-light-iphone17promax-fr.png`, `after-trial-ended-light-iphonese-fr.png`, `after-hero-trial-hub-iphone17promax-fr.png`, `after-hero-trial-offers-iphone17promax-fr.png` (and `-iphonese-`), `after-hub-forced-pro-light-iphone17promax-fr.png`, `after-hub-pushed-vocabulary-iphone17promax-fr.png`. The copies in `docs/agents/screens/` (`app.paywall.png`, `app.paywall.trial-ended.png`, `app.pro.hub.png`) still show the first #913 layout (small wordmark in the bar) and are to be re-captured.
- **Accent colour (#1186, #1235, #1248):** on every build since 2026-12-18, the App Store one included: a simulator Release build (read as the App Store, no receipt) has no Experiments section but lists Appearance and draws a subscriber's colour and icon. The retired switch's key `dictus.accent.proPaletteEnabled` is cleared at the app's launch. The App Group key is `dictus.accent.palette` (`blue`, `rose`, `peach`, `honey`, `mint`, `lagoon`, `lavender`, `slate`). `dictus.accent.adjustedBlueEnabled` and `dictus.accent.customColor` are no longer read (#1248). Older values are mapped on read and left as stored: `violet` → Lavande, `orchid` → Rose, `teal` → Lagon, `gold` → Miel, `graphite` and `charcoal` → Ardoise, `custom` and anything unknown → Bleu (`AccentPaletteTests`). The keyboard rereads the colour at each `viewWillAppear` and on the Darwin ping; each reread that changes it, and every ping, logs `AccentRefresh … reason=<appearance|darwin> changed=<bool> palette=<id>`. To change it from outside with the keyboard on screen: `xcrun simctl spawn <udid> defaults write <group plist> dictus.accent.palette -string lagoon`, then `xcrun simctl spawn <udid> notifyutil -p com.pivi.dictus.accentChanged`. « Coller » needs copied text to show. Captures: `proofs/1249` (`docs/agents/evidence/1248-pastels/v2/`: Accueil, Apparence and the keyboard in Bleu, Lavande and Ardoise, light and dark, the return key with the switch off, `board.png`); earlier rounds `proofs/1238`, `proofs/1195`, `docs/agents/evidence/1186-pr3/` (keyboard).
- **Logo and Live Activity in the accent (#1236, #1248):** the widget reads the App Group at each render (`AccentSettings().effective.liveActivitySwatch`), so a running activity takes a new colour at its next update, not when the colour is picked. Since #1248 the banner's fill is the colour's very dark family instead of navy (lavender `#120C1C`, slate `#111214`, `testTheLiveActivityDrawsAProColourInItsDarkValues`). The icon tile drawn in the app (`DictusIconTile`, hub and paywall heroes) keeps the brand blue on purpose. This skill does not reproduce the Live Activity (see `live-activity.md`); the captures in `proofs/1236` (`docs/agents/evidence/1236-accent-logo-live-activity/`) came from a harness that is not in the app.
- **App icon (#1237):** `dictus.appIcon` in the App Group holds the choice (`dictusBlue` default). The icon is an alternate one while Pro is active and an icon other than Bleu Dictus is chosen, on every build (`AppIconColor.alternateIconName`); otherwise the primary one. `AppIconSwitcher` calls iOS only when that answer differs from the icon shown, since iOS alerts on every call, and logs `AppIconSwitcher … setAlternateIconName details=icon=<AppIcon-Rose|primary> ok` (or `error=…`). The simulator shows the alert and the Home Screen icon; it does not show the Sombre and Teinté Home Screen variants (Modifier → Personnaliser), a device check. Pro lapsing while an alternate icon is shown brings the primary icon back at the next entitlement refresh (#1239). The alert is SpringBoard's: it is not in `axe describe-ui`, so « OK » is tapped by coordinate, and `axe button home` does not leave Dictus; `simctl terminate` does. Captures: `proofs/1237` (`docs/agents/evidence/1237-app-icon-setting/`, the pastels before #1248's dark tiles), `proofs/1249` (`docs/agents/evidence/1248-pastels/`, dark tiles), `proofs/1255` (`docs/agents/evidence/1248-ardoise-icon/`, Ardoise).
