// Scratch host for #1404: a plain UITextView, 20 pt system font, five lines. Every change of
// selectedRange goes to Documents/carets.log; a number written to Documents/cmd moves the caret.
import UIKit

let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
// -field YES: a one-line UITextField with one long line, far wider than the screen.
let oneLine = UserDefaults.standard.bool(forKey: "field")
let text = oneLine ? "This is one long line of plain text " + (1...24).map { "with part \($0) of it" }.joined(separator: " ") : (1...5).map { "Line \($0) has some words in it" }.joined(separator: "\n")

func place(_ offset: Int) -> String {
    let head = (text as NSString).substring(to: offset).components(separatedBy: "\n")
    return "line=\(head.count) col=\((head.last! as NSString).length)"
}

final class HostController: UIViewController, UITextViewDelegate, UITextFieldDelegate {
    let textView = UITextView()
    let field = UITextField()
    let readout = UILabel()
    let log = docs.appendingPathComponent("carets.log")
    let cmd = docs.appendingPathComponent("cmd")

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        overrideUserInterfaceStyle = .light
        readout.frame = CGRect(x: 16, y: 60, width: 360, height: 24)
        readout.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.frame = CGRect(x: 16, y: 90, width: view.bounds.width - 32, height: 180)
        textView.font = .systemFont(ofSize: 20)
        textView.text = text
        textView.autocorrectionType = .no
        textView.layer.borderWidth = 1
        textView.delegate = self
        view.addSubview(readout)
        if oneLine {
            field.frame = CGRect(x: 16, y: 90, width: view.bounds.width - 32, height: 44)
            field.font = .systemFont(ofSize: 20); field.text = text; field.autocorrectionType = .no
            field.borderStyle = .line; field.delegate = self; field.autoresizingMask = .flexibleWidth
            field.addTarget(self, action: #selector(edited), for: .editingChanged)
            view.addSubview(field)
        } else { textView.autoresizingMask = .flexibleWidth; view.addSubview(textView) }
        try? Data().write(to: log)
        Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { [unowned self] _ in
            guard let s = try? String(contentsOf: cmd, encoding: .utf8), let n = Int(s.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
            try? FileManager.default.removeItem(at: cmd)
            if oneLine, let p = field.position(from: field.beginningOfDocument, offset: n) { field.selectedTextRange = field.textRange(from: p, to: p) }
            else { textView.selectedRange = NSRange(location: n, length: 0) }
            write("set")
        }
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if oneLine { field.becomeFirstResponder() } else { textView.becomeFirstResponder() }
    }
    func textViewDidChangeSelection(_ textView: UITextView) { write("sel") }
    func textViewDidChange(_ textView: UITextView) { write("TEXT-CHANGED") }
    func textFieldDidChangeSelection(_ textField: UITextField) { write("sel") }
    @objc func edited() { write("TEXT-CHANGED") }
    func write(_ what: String) {
        var r = textView.selectedRange
        if oneLine, let s = field.selectedTextRange {
            let a = field.offset(from: field.beginningOfDocument, to: s.start)
            r = NSRange(location: a, length: field.offset(from: s.start, to: s.end))
        }
        let line = String(format: "%.3f %@ %ld+%ld %@ len=%ld\n", Date().timeIntervalSince1970, what, r.location, r.length, place(min(r.location, (text as NSString).length)), ((oneLine ? field.text ?? "" : textView.text ?? "") as NSString).length)
        readout.text = "\(r.location) \(place(min(r.location, (text as NSString).length)))"
        if let h = try? FileHandle(forWritingTo: log) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
    }
}
@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { true }
    func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: "Default", sessionRole: s.role); c.delegateClass = Scene.self; return c
    }
}
final class Scene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo s: UISceneSession, options: UIScene.ConnectionOptions) {
        window = UIWindow(windowScene: scene as! UIWindowScene)
        window?.rootViewController = HostController(); window?.makeKeyAndVisible()
    }
}
