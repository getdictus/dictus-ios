// #1101 round 2: types the run's taps on Apple's keyboard, at the key's centre plus the
// run's offset (in key widths / heights), with the run's rhythm, the way
// tools/keyboard-bench/sim_replay.py does with axe. Reads the field after every space
// (to see a word changed later) and at the end.
//
// Env (xcodebuild passes TEST_RUNNER_<NAME> as <NAME>):
//   RUNFILE   runs/en-us.tsv (sentence, tap, key, dx, dy, t_ms)
//   OUTFILE   where to write sentence \t final \t after-each-space (joined by " || ")
//   START, END  optional sentence range
import XCTest

final class TypeTests: XCTestCase {
    struct Tap { let key: String; let dx: Double; let dy: Double; let t: Int }

    func testTypeRun() throws {
        let env = ProcessInfo.processInfo.environment
        let runPath = try XCTUnwrap(env["RUNFILE"])
        let outPath = try XCTUnwrap(env["OUTFILE"])
        let start = Int(env["START"] ?? "") ?? 0
        let end = Int(env["END"] ?? "") ?? Int.max
        var runs: [Int: [Tap]] = [:]
        for line in try String(contentsOfFile: runPath, encoding: .utf8).split(separator: "\n") {
            if line.hasPrefix("#") || line.hasPrefix("sentence") { continue }
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            runs[Int(f[0])!, default: []].append(Tap(key: f[2], dx: Double(f[3])!, dy: Double(f[4])!, t: Int(f[5])!))
        }
        if start == 0 { FileManager.default.createFile(atPath: outPath, contents: Data()) }
        let out = try XCTUnwrap(FileHandle(forWritingAtPath: outPath))
        out.seekToEndOfFile()

        let app = XCUIApplication()
        for s in runs.keys.sorted() where s >= start && s < end {
            // A fresh launch per sentence: an empty field at a sentence start, as Reminders was.
            app.terminate()
            app.launch()
            let field = app.textViews["field"]
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            let keyboard = app.keyboards.firstMatch
            XCTAssertTrue(keyboard.waitForExistence(timeout: 10), "no software keyboard")
            // Key frames, by what they type. Shift changes the labels' case, not the frames.
            var frames: [String: CGRect] = [:]
            var other: [String] = []
            for k in keyboard.keys.allElementsBoundByIndex {
                let label = k.label
                if label.count == 1, label.first!.isLetter { frames[label.lowercased()] = k.frame }
                else if label == " " || label.lowercased() == "space" || k.identifier.lowercased() == "space" { frames["space"] = k.frame }
                else { other.append("\(label)|\(k.identifier)") }
            }
            guard let e = frames["e"], let q = frames["q"], frames["space"] != nil else {
                XCTFail("sentence \(s): keys not found: \(frames.keys.sorted()) other: \(other)"); return
            }
            XCTAssertLessThan(q.minX, e.minX, "top row must be QWERTY")
            let unit = e.width
            let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            let taps = runs[s]!
            var afterSpace: [String] = []
            var last = Date()
            for (i, tap) in taps.enumerated() {
                if i > 0 {
                    let wait = Double(tap.t - taps[i - 1].t) / 1000 - Date().timeIntervalSince(last)
                    if wait > 0 { Thread.sleep(forTimeInterval: wait) }
                }
                let f = try XCTUnwrap(frames[tap.key], "no key \(tap.key)")
                let x = f.midX + tap.dx * unit, y = f.midY + tap.dy * f.height
                last = Date()
                origin.withOffset(CGVector(dx: x, dy: y)).tap()
                if tap.key == "space" { afterSpace.append((field.value as? String) ?? "") }
            }
            Thread.sleep(forTimeInterval: 0.6)
            let final = ((field.value as? String) ?? "").trimmingCharacters(in: .whitespaces)
            let row = "\(s)\t\(final)\t\(afterSpace.joined(separator: " || "))\n"
            out.write(row.data(using: .utf8)!)
            print("RUN1101 \(s)\t\(final)")
        }
        out.closeFile()
    }
}
