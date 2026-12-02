// #1144 proof (throwaway, never in the PR): grants the Dictus keyboard Full Access in
// Settings, then types "tbh idk ngl brb he texted me " on it in a blank field, key by key,
// and writes what the field holds and a screenshot to OUTDIR.
import XCTest

final class TypeTests: XCTestCase {
    func testGrantFullAccess() throws {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.terminate()
        settings.launch()
        let back = settings.navigationBars.buttons["BackButton"]
        while back.waitForExistence(timeout: 2) { back.tap(); Thread.sleep(forTimeInterval: 1) }
        for label in ["General", "Keyboard", "Keyboards", "Dictus"] {
            Thread.sleep(forTimeInterval: 2)
            let cell = settings.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
                .allElementsBoundByIndex.first { $0.isHittable && $0.elementType != .navigationBar && $0.identifier != "BackButton" }
            guard let cell else { XCTFail("no \(label): \(settings.debugDescription)"); return }
            cell.tap()
        }
        Thread.sleep(forTimeInterval: 2)
        let toggle = settings.switches.firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), settings.debugDescription)
        print("PROOF1144 switches: \(settings.switches.allElementsBoundByIndex.map { "\($0.label)=\(String(describing: $0.value))" })")
        let full = settings.switches.allElementsBoundByIndex.first { $0.label.contains("Full Access") } ?? toggle
        if (full.value as? String) != "1" {
            full.switches.firstMatch.exists ? full.switches.firstMatch.tap() : full.tap()
            let allow = settings.alerts.buttons["Allow"]
            if allow.waitForExistence(timeout: 5) { allow.tap() }
        }
        Thread.sleep(forTimeInterval: 1)
        print("PROOF1144 full access: \(String(describing: full.value))")
    }

    func testTypeOnDictus() throws {
        let outDir = try XCTUnwrap(ProcessInfo.processInfo.environment["OUTDIR"])
        let app = XCUIApplication()
        app.terminate()
        app.launch()
        let field = app.textViews["field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 3)
        // Letter keys by label, wherever the keyboard's elements sit in the tree.
        func keys() -> [String: XCUIElement] {
            var found: [String: XCUIElement] = [:]
            for e in app.descendants(matching: .any).allElementsBoundByIndex where e.exists {
                let l = e.label
                if l.count == 1, let c = l.first, c.isLetter, found[l.lowercased()] == nil, e.frame.minY > 400 { found[l.lowercased()] = e }
                let low = l.lowercased()
                if found["space"] == nil, ["space", "espace", "espacio", "leerzeichen"].contains(low) { found["space"] = e }
            }
            return found
        }
        var k = keys()
        print("PROOF1144 keys: \(k.keys.sorted())")
        if k["space"] == nil || k["t"] == nil {
            print("PROOF1144 tree: \(app.debugDescription)")
            XCTFail("keys not found")
            return
        }
        let text = "tbh idk ngl brb he texted me "
        for ch in text {
            let name = ch == " " ? "space" : String(ch)
            let key = try XCTUnwrap(k[name], "no key \(name)")
            key.tap()
            Thread.sleep(forTimeInterval: 0.25)
            if ch == " " { k = keys() }
        }
        Thread.sleep(forTimeInterval: 1)
        let final = (field.value as? String) ?? ""
        print("PROOF1144 typed=\"\(text)\" field=\"\(final)\"")
        try "\(final)\n".write(toFile: "\(outDir)/field.txt", atomically: true, encoding: .utf8)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(outDir)/screenshot.png"))
    }
}
