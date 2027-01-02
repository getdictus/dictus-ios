// Host app of the study (dictus-android#614): a message bar that grows with its text, and a send button that
// empties it, as a messaging app. Commands come as Darwin notifications from the XCTest runner.
import UIKit
let logURL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["S614_LOG"] ?? "/tmp/s614-host.tsv")
func log(_ e: String, _ d: String = "") {
    let l = String(format: "%.4f\tH\t%@\t%@\n", CACurrentMediaTime(), e, d.replacingOccurrences(of: "\n", with: "/"))
    DispatchQueue.global(qos: .utility).async { q.sync {
        if let h = try? FileHandle(forWritingTo: logURL) { h.seekToEndOfFile(); h.write(Data(l.utf8)); try? h.close() }
        else { try? Data(l.utf8).write(to: logURL) } } }
}
let q = DispatchQueue(label: "log")
final class VC: UIViewController, UITextViewDelegate {
    let tv = UITextView(), send = UIButton(type: .system), focus = UIButton(type: .system)
    static var me: VC!
    override func viewDidLoad() {
        VC.me = self
        view.backgroundColor = .systemBackground
        tv.font = .systemFont(ofSize: 18); tv.isScrollEnabled = false; tv.delegate = self
        tv.layer.borderWidth = 1; tv.layer.cornerRadius = 12; tv.layer.borderColor = UIColor.systemGray3.cgColor
        if ProcessInfo.processInfo.environment["S614_NOCORR"] == "1" { tv.autocorrectionType = .no; tv.spellCheckingType = .no }
        send.setTitle("Envoyer", for: .normal); focus.setTitle("Ouvrir", for: .normal)
        for v in [tv, send, focus] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(v) }
        let bar = view.keyboardLayoutGuide
        NSLayoutConstraint.activate([
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            tv.widthAnchor.constraint(equalToConstant: 280),
            tv.bottomAnchor.constraint(equalTo: bar.topAnchor, constant: -8),
            // Fixed places on screen: the runner taps them by coordinate.
            send.centerXAnchor.constraint(equalTo: view.leadingAnchor, constant: 345),
            send.centerYAnchor.constraint(equalTo: view.topAnchor, constant: 300),
            send.widthAnchor.constraint(equalToConstant: 100), send.heightAnchor.constraint(equalToConstant: 60),
            focus.centerXAnchor.constraint(equalTo: view.leadingAnchor, constant: 100),
            focus.centerYAnchor.constraint(equalTo: view.topAnchor, constant: 300),
            focus.widthAnchor.constraint(equalToConstant: 100), focus.heightAnchor.constraint(equalToConstant: 60)])
        send.addAction(UIAction { [self] _ in
            let late = Double(ProcessInfo.processInfo.environment["S614_LATE"] ?? "0") ?? 0
            let clear = { [self] in log("clear"); tv.text = ""; log("cleared") }
            if late > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + late / 1000, execute: clear) } else { clear() }
        }, for: .touchUpInside)
        focus.addAction(UIAction { [self] _ in log("focus"); tv.becomeFirstResponder(); log("focused") }, for: .touchUpInside)
        for (n, s) in [(UIResponder.keyboardWillShowNotification, "kbWillShow"), (UIResponder.keyboardDidShowNotification, "kbDidShow"), (UIResponder.keyboardDidHideNotification, "kbDidHide")] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: nil) { _ in log(s) }
        }
        let c = CFNotificationCenterGetDarwinNotifyCenter()
        for n in ["empty", "one", "two", "hide", "show", "read"] {
            CFNotificationCenterAddObserver(c, nil, { _, _, name, _, _ in
                let n = (name!.rawValue as String).replacingOccurrences(of: "s614.", with: "")
                DispatchQueue.main.async { VC.me.command(n) }
            }, "s614.\(n)" as CFString, nil, .deliverImmediately)
        }
        log("ready")
    }
    func command(_ n: String) {
        switch n {
        case "empty": tv.text = ""
        case "one": tv.text = "On se voit demain"
        case "two": tv.text = "On se voit demain matin devant la gare, comme la semaine derniere"
        case "hide": tv.resignFirstResponder(); tv.text = ""
        case "show": tv.becomeFirstResponder()
        default: log("read", tv.text); return
        }
        log("cmd", n + " lines=\(Int((tv.bounds.height - 16) / 21))")
    }
    func textViewDidChange(_ t: UITextView) { log("text", t.text) }
}
final class Scene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ s: UIScene, willConnectTo: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let s = s as? UIWindowScene else { return }
        let w = UIWindow(windowScene: s); w.rootViewController = VC(); w.makeKeyAndVisible(); window = w
    }
}
@main final class App: UIResponder, UIApplicationDelegate {
    func application(_ a: UIApplication, configurationForConnecting c: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let k = UISceneConfiguration(name: nil, sessionRole: c.role); k.delegateClass = Scene.self; return k }
}
