# iPad input checks · #1245

iPad Pro 13-inch (M5) simulator, iPadOS 26.5, French, default tabs. Debug build with Pro enabled, onboarding completed and three synthetic records in the App Group. The Swift changes are in d778c8c1. The two later code-branch commits only edit the verification map.

## Keyboard

The screenshots come from one recorded XCUITest run. The temporary test used XCUIApplication.typeKey with .command on the foreground app and checked the selected button after each key, then the presence of the search field. See shortcut-trace.txt and shortcut-result.json. The French AZERTY keyboard maps the unshifted 2, 3 and 1 keys to é, " and &. Sending the literal digit 3 from XCTest also sent Shift and invoked the system screenshot shortcut.

1. key-models.png — ⌘2 selects Modèles.
2. key-settings.png — ⌘3 selects Réglages.
3. key-home.png — ⌘1 selects Accueil.
4. key-find.png — ⌘F opens Historique with the keyboard up.
5. filter.png — in a separate run, typing Lyon immediately after ⌘F from Models matched just the first record.

## Drag

drag.png shows the second card lifted over the search field, with the green copy indicator. drop.png shows the receiving field after release. Only the sentence arrived. Time, language and duration remained on the card. The simulator used the search field as a text receiver. Confirm a cross-app drop into Notes on hardware.

## Manual checks

The Home, Models and History screens show the pointer targets. Static captures do not demonstrate hover. Check the pointer, localized ⌘ overlay, hardware keyboard layouts and a drop into Notes with the PR checklist.

## iPhone smoke

The unmodified scripts/simulator-smoke-test.sh ran on a dedicated iPhone 17 simulator with iOS 26.5 at 1ab15d98. See iphone-smoke.txt (the temporary output directory is shortened to RUN), iphone-events.txt, iphone-keyboard.png and iphone-final.png. The expected no-model failure verifies the cold-start hand-off and the keyboard response.
