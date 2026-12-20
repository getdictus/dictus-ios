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
    }
}
