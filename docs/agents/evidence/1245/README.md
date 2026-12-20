# iPad input checks · #1245

## Review follow-up · 8556283f

Debug build on a 13-inch iPad Pro (M5) simulator, iPadOS 26.5, French AZERTY, default tabs, Pro enabled. The three records were synthetic. [XCUITest source](Inputs.swift) and [input trace](input-trace.txt) document the gestures. Recordings were scaled to 1032 × 1376 at 15 fps.

### System commands

Swipe down from the top edge and open the second Dictus menu. [Home](commands.png) and [Models](models-menu.png) show Accueil, Modèles, Réglages and Rechercher dans les transcriptions with their shortcuts. The unshifted AZERTY keys for 1, 2 and 3 are &, é and ". Selecting Find from Models [focused History search](menu-search.png). In a separate [hold attempt](command-hold.mp4), XCUIElement.perform held Command for five seconds on the original build. The simulator showed no standalone shortcut HUD. The menu captures show the actual iPadOS commands on the corrected build.

### Drag into a different app

[Watch Dictus → Reminders](reminders.mp4) · [Crossing the divider](crossing.png) · [Copy indicator](reminders-drag.png) · [Result](reminders-result.png)

Use Window → Move & Resize to tile Dictus on the left and Reminders on the right. The empty list did not accept the drop. Tap + to expose the title field. Hold the second History row for 1.1 seconds and drag it to Titre. At 8–9 seconds the preview crosses the divider and the green plus appears. After release Reminders contains exactly “Envoyer le compte rendu de la réunion vendredi.” The UI test checked that value and that the original row remained. Time, language and duration stayed in Dictus.

### Pointer

[Watch the hover attempt](hover-attempt.mp4) · [Event trace](input-trace.txt)

The native driver lists hover as web-only, so the iOS UI test used XCUIElement.hover() on the second History button, waited three seconds, then hovered over the search field. XCTest dispatched both events in full screen and again with Reminders alongside Dictus. The tiled recording shows no visible pointer or reliable highlight change. This proves event dispatch only. Verify the highlight entering and leaving the card with a trackpad on iPad.

### History focus

[Detail](detail.png) → [one filtered result](filtered.png) · [Before and after test output](search-tests.txt)

From the second record, send ⌘F and immediately type Lyon. The original build failed with no keyboard focus. The corrected build returned to the list and matched only the first record. The test passed both full screen and tiled.

### Empty History

Press ⌘F with the [empty sheet](empty.png) already open. Background Dictus, restore three synthetic records in the App Group and foreground it without closing the sheet. [The list returned](reloaded.png) without activating search. Repeat from empty History, dismiss it, add one record while backgrounded and [reopen manually](reopened.png). The same Dictus process stayed alive throughout. The [accessibility snapshot](search-tests.txt) shows an editable, unfocused field and no keyboard.

### Checks

[Local results](review-checks.txt) include strict lint, Core, the hosted app tests and the iPhone smoke run.

## Original checks at 1ab15d98

## Keyboard

The screenshots come from one recorded XCUITest run. The temporary test used XCUIApplication.typeKey with .command on the foreground app and checked the selected button after each key, then the presence of the search field. See shortcut-trace.txt and shortcut-result.json. The French AZERTY keyboard maps the unshifted 2, 3 and 1 keys to é, " and &. Sending the literal digit 3 from XCTest also sent Shift and invoked the system screenshot shortcut.

1. key-models.png — ⌘2 selects Modèles.
2. key-settings.png — ⌘3 selects Réglages.
3. key-home.png — ⌘1 selects Accueil.
4. key-find.png — ⌘F opens Historique with the keyboard up.
5. filter.png — in a separate run, typing Lyon immediately after ⌘F from Models matched just the first record.

## Drag

drag.png shows the second card lifted over the search field, with the green copy indicator. drop.png shows the receiving field after release. Only the sentence arrived. Time, language and duration remained on the card. The simulator used the search field as a text receiver.

## iPhone smoke

The unmodified scripts/simulator-smoke-test.sh ran on a dedicated iPhone 17 simulator with iOS 26.5 at 1ab15d98. See iphone-smoke.txt (the temporary output directory is shortened to RUN), iphone-events.txt, iphone-keyboard.png and iphone-final.png. The expected no-model failure verifies the cold-start hand-off and the keyboard response.
