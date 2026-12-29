// Scratch host for #1437. -mode view: a UITextView; search / send: a UITextField whose return key is that action.
// Every edit and every field action goes to Documents/events.log. A word written to Documents/cmd becomes the text.
import UIKit

let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
let mode = UserDefaults.standard.string(forKey: "mode") ?? "view"

final class HostController: UIViewController, UITextViewDelegate, UITextFieldDelegate {
    let textView = UITextView(), field = UITextField(), readout = UILabel()
    let log = docs.appendingPathComponent("events.log"), cmd = docs.appendingPathComponent("cmd")
    var actions = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        overrideUserInterfaceStyle = .light
        readout.frame = CGRect(x: 16, y: 60, width: 700, height: 24)
        readout.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        view.addSubview(readout)
        let frame = CGRect(x: 16, y: 90, width: view.bounds.width - 32, height: mode == "view" ? 180 : 44)
        if mode == "view" {
            textView.frame = frame; textView.font = .systemFont(ofSize: 20); textView.layer.borderWidth = 1
            textView.autocorrectionType = .no; textView.delegate = self; view.addSubview(textView)
        } else {
            field.frame = frame; field.font = .systemFont(ofSize: 20); field.borderStyle = .line
            field.autocorrectionType = .no; field.returnKeyType = mode == "send" ? .send : .search; field.delegate = self
            field.addTarget(self, action: #selector(edited), for: .editingChanged); view.addSubview(field)
        }
        try? Data().write(to: log)
        Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { [unowned self] _ in
            guard let s = try? String(contentsOf: cmd, encoding: .utf8), !s.isEmpty else { return }
            try? FileManager.default.removeItem(at: cmd)
            textView.text = s; field.text = s; write("RESET")
        }
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if mode == "view" { textView.becomeFirstResponder() } else { field.becomeFirstResponder() }
    }
    func textViewDidChange(_ textView: UITextView) { write("EDIT") }
    @objc func edited() { write("EDIT") }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { actions += 1; write("ACTION-\(mode)"); return false }
    func write(_ what: String) {
        let text = (mode == "view" ? textView.text : field.text) ?? ""
        let shown = text.replacingOccurrences(of: "\n", with: "\\n")
        readout.text = "\(what) \"\(shown)\" actions=\(actions)"
        let line = String(format: "%.3f %@ \"%@\"\n", Date().timeIntervalSince1970, what, shown)
        if let h = try? FileHandle(forWritingTo: log) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
    }
}
@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: "Default", sessionRole: s.role); c.delegateClass = Scene.self; return c
    }
}
final class Scene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo s: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: scene)
        window?.rootViewController = HostController(); window?.makeKeyAndVisible()
    }
}
