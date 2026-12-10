// KbProbe (suggestion-bar dead zones): throwaway host. Not product code.
// One text view. Its text, caret and the keyboard frame are written to Documents/state.txt on
// every change; Darwin notification `kbprobe.reset` puts the text back to the launch text.
import UIKit

let defaultsText = UserDefaults.standard.string(forKey: "text") ?? "Bonjour tout le mon"

final class ProbeViewController: UIViewController, UITextViewDelegate {
    let textView = UITextView()
    var keyboard: CGRect = .zero
    var counter = 0
    lazy var stateURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("state.txt")

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        textView.font = .systemFont(ofSize: 20)
        textView.text = defaultsText
        textView.delegate = self
        textView.layer.borderColor = UIColor.systemBlue.cgColor
        textView.layer.borderWidth = 1
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
            textView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
            textView.heightAnchor.constraint(equalToConstant: 120),
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(kb(_:)), name: UIResponder.keyboardDidChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(kb(_:)), name: UIResponder.keyboardDidShowNotification, object: nil)
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.write() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        textView.becomeFirstResponder()
        textView.selectedRange = NSRange(location: (textView.text as NSString).length, length: 0)
        write()
    }

    @objc func kb(_ n: Notification) {
        keyboard = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
        write()
    }

    func reset(_ text: String) {
        textView.text = text
        textView.selectedRange = NSRange(location: (text as NSString).length, length: 0)
        counter += 1
        write()
    }

    func textViewDidChange(_ textView: UITextView) { counter += 1; write() }

    func write() {
        let k = keyboard
        let s = "\(counter)\t\(Int(k.minX)),\(Int(k.minY)),\(Int(k.width)),\(Int(k.height))\t\(textView.isFirstResponder)\t\(textView.text ?? "")"
        try? s.write(to: stateURL, atomically: true, encoding: .utf8)
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        let vc = ProbeViewController()
        w.rootViewController = vc
        w.makeKeyAndVisible()
        window = w
        // `kbprobe.reset` -> launch text; `kbprobe.resetshort` -> launch text minus its last character
        // (the driver then types that character on the keyboard, so the keyboard sees a keystroke).
        // `kbprobe.reappear`: the keyboard goes down and comes back (its viewWillAppear re-reads
        // the App Group), the text unchanged.
        let rbox = Unmanaged.passRetained(Box(vc: vc, drop: 0)).toOpaque()
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), rbox, { _, observer, _, _, _ in
            guard let observer else { return }
            let b = Unmanaged<Box>.fromOpaque(observer).takeUnretainedValue()
            DispatchQueue.main.async {
                b.vc?.textView.resignFirstResponder()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { b.vc?.textView.becomeFirstResponder(); b.vc?.counter += 1; b.vc?.write() }
            }
        }, "kbprobe.reappear" as CFString, nil, .deliverImmediately)
        for (name, drop) in [("kbprobe.reset", 0), ("kbprobe.resetshort", 1)] {
            let box = Unmanaged.passRetained(Box(vc: vc, drop: drop)).toOpaque()
            CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), box, { _, observer, _, _, _ in
                guard let observer else { return }
                let b = Unmanaged<Box>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async { b.vc?.reset(String(defaultsText.dropLast(b.drop))) }
            }, name as CFString, nil, .deliverImmediately)
        }
    }
}

final class Box { weak var vc: ProbeViewController?; let drop: Int; init(vc: ProbeViewController, drop: Int) { self.vc = vc; self.drop = drop } }

final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: s.role); c.delegateClass = SceneDelegate.self; return c
    }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
