import XCTest

@MainActor
final class Inputs: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.pivi.dictus")

    func testDetailFind() {
        // Start on a detail with the three proof records: in the History tab, whose list and
        // search field stay beside it, or in the compact window's sheet, where it hides them.
        if app.searchFields.firstMatch.exists {
            XCTAssertEqual(app.cells.count, 3)
        }
        app.typeKey("f", modifierFlags: .command)
        app.typeText("Lyon")
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        XCTAssertEqual(search.value as? String, "Lyon")
        XCTAssertTrue(app.cells.containing(NSPredicate(format: "label CONTAINS 'Lyon'")).firstMatch.exists)
        XCTAssertEqual(app.cells.count, 1)
    }
}
