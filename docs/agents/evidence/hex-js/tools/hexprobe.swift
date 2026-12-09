// HexProbe: throwaway test host for the Hex "js" -> "Js" repro. Not product code.
// One text view (sentence capitalisation, autocorrection on, as Notes) that takes focus on
// launch, and a log line (subsystem "hexprobe") with the full text at every change, so the
// result is read from the log as well as from the screenshot.
// `notifyutil -p hexprobe.clear` empties the field.
import UIKit
import os
import notify

let log = Logger(subsystem: "hexprobe", category: "probe")

final class ProbeViewController: UIViewController, UITextViewDelegate {
    let textView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        textView.font = .systemFont(ofSize: 22)
        textView.autocapitalizationType = .sentences
        textView.autocorrectionType = .default
        textView.spellCheckingType = .default
        textView.delegate = self
        textView.layer.borderColor = UIColor.systemBlue.cgColor
        textView.layer.borderWidth = 1
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
            textView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
            textView.heightAnchor.constraint(equalToConstant: 160),
        ])
        var token: Int32 = 0
        notify_register_dispatch("hexprobe.clear", &token, .main) { [weak self] _ in
            self?.textView.text = ""
            log.notice("HEXPROBE text=\"\", reason=clear")
        }
        var dumpToken: Int32 = 0
        notify_register_dispatch("hexprobe.dump", &dumpToken, .main) { [weak self] _ in
            let mode = self?.textView.textInputMode
            let kb = (mode?.value(forKey: "identifier") as? String) ?? mode?.primaryLanguage ?? "nil"
            log.notice("HEXPROBE dump text=\"\(self?.textView.text ?? "", privacy: .public)\" keyboard=\(kb, privacy: .public)")
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        textView.becomeFirstResponder()
    }

    func textViewDidChange(_ textView: UITextView) {
        log.notice("HEXPROBE text=\"\(textView.text ?? "", privacy: .public)\"")
    }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: windowScene)
        window?.rootViewController = ProbeViewController()
        window?.makeKeyAndVisible()
    }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
