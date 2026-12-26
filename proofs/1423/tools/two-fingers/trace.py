"""trace.py <worktree> : test build only, never committed. Every touch the keyboard receives, and the menu's state, go to a file of the App Group."""
import re, sys
p = sys.argv[1] + "/DictusKeyboard/Vendored/Views/KeyboardView.swift"; t = open(p).read()
def hook(name):
    global t
    m = re.search(r"    override func " + name + r"\((_ touches|_): Set<UITouch>, with [^)]*\) \{\n", t); assert m, name
    head = m[0].replace("(_: Set", "(_ touches: Set")
    t = t.replace(m[0], head + f'        trace1387("{name}", touches); defer {{ trace1387("after-{name}", []) }}\n', 1)
for n in ("touchesBegan", "touchesMoved", "touchesEnded", "touchesCancelled"): hook(n)
a = "    @objc func touchesFoundLongpress(_ longpressGestureRecognizer: UILongPressGestureRecognizer) {\n"; assert t.count(a) == 1
t = t.replace(a, a + '        trace1387("hold-state-\\(longpressGestureRecognizer.state.rawValue)-fingers-\\(longpressGestureRecognizer.numberOfTouches)", []); defer { trace1387("after-hold", []) }\n')
t = t.replace("    override func touchesBegan(", '''    private func trace1387(_ what: String, _ touches: Set<UITouch>) {
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.solutions.pivi.dictus")?.appendingPathComponent("trace1387.log") else { return }
        let fingers = touches.map { String(format: "%x@%.0f,%.0f", UInt(bitPattern: ObjectIdentifier($0).hashValue) & 0xfffff, $0.location(in: collectionView).x, $0.location(in: collectionView).y) }.joined(separator: " ")
        let menu = longpressController == nil ? "closed" : "OPEN"
        let line = String(format: "%.3f ", ProcessInfo.processInfo.systemUptime) + "\\(what) menu=\\(menu) \\(fingers)\\n"
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
    }

    override func touchesBegan(''', 1)
open(p, "w").write(t)
