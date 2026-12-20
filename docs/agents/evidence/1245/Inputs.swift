import XCTest

@MainActor
final class Inputs: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.pivi.dictus")

    func testDetailFind() {
        // Start on a detail in the History sheet with the three proof records.
        XCTAssertFalse(app.searchFields.firstMatch.exists)
        app.typeKey("f", modifierFlags: .command)
        app.typeText("Lyon")
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        XCTAssertEqual(search.value as? String, "Lyon")
        XCTAssertTrue(app.cells.containing(NSPredicate(format: "label CONTAINS 'Lyon'")).firstMatch.exists)
        XCTAssertEqual(app.cells.count, 1)
        print(app.debugDescription.prefix(7000))
    }

    func testCommandMenu() {
        XCUIElement.perform(withKeyModifiers: .command) {
            sleep(3)
            print(app.debugDescription.prefix(12000))
            print(XCUIApplication(bundleIdentifier: "com.apple.springboard").debugDescription.prefix(12000))
            sleep(2)
        }
    }

    func testDropInReminders() {
        let reminders = XCUIApplication(bundleIdentifier: "com.apple.reminders")
        let sentence = "Envoyer le compte rendu de la réunion vendredi."
        let source = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", sentence)).firstMatch
        let target = reminders.textFields["Titre"]
        XCTAssertTrue(source.exists && target.exists)
        source.press(forDuration: 1.1, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 1.5)
        sleep(2)
        print(reminders.debugDescription.suffix(6000))
        XCTAssertTrue(reminders.descendants(matching: .any).matching(NSPredicate(format: "label == %@ OR value == %@", sentence, sentence)).firstMatch.exists)
        XCTAssertTrue(source.exists)
    }

    func testFindInEmptyHistory() {
        let empty = app.staticTexts["Aucune transcription pour l’instant"]
        XCTAssertTrue(empty.exists)
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(empty.exists)
        XCTAssertFalse(app.searchFields.firstMatch.exists)
        XCTAssertEqual(app.keyboards.count, 0)
    }

    func testHover() {
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Envoyer le compte'")).firstMatch
        XCTAssertTrue(card.exists)
        card.hover()
        sleep(3)
        app.searchFields.firstMatch.hover()
        sleep(2)
    }
}
