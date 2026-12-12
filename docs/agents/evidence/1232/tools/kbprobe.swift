// #1232: rc() prints two decimals. Copied from proofs/1167 for #1181. Changes: `-text <s>` sets the field's text (empty for an idle
// toolbar), and the host logs UIHingeInteraction updates and its reserved regions (iOS 27.1),
// as the control for the keyboard-side probe (hingekbd.swift).
// Earlier: copied from proofs/1160 for the iPad keyboard study; the snapshot logs the host idiom.
// KbProbe: throwaway test host for the #785 keyboard study. Not product code.
// A single text view that takes focus on launch, and a log line (subsystem "kbprobe")
// for every keyboard frame change, scene geometry change, trait change and screen change.
import UIKit
import os

let log = Logger(subsystem: "kbprobe", category: "probe")

func sz(_ s: CGSize) -> String { "\(Int(s.width.rounded()))x\(Int(s.height.rounded()))" }
func rc(_ r: CGRect) -> String { String(format: "%.2f,%.2f,%.2fx%.2f", r.minX, r.minY, r.width, r.height) }  // #1232: two decimals

final class ProbeViewController: UIViewController {
    let textView = UITextView()
    let status = UILabel()
    var lastKeyboard: CGRect = .zero
    var refocus = ProcessInfo.processInfo.arguments.contains("-autoRefocus")

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        textView.font = .systemFont(ofSize: 20)
        // Mid-word context for the keyboard's suggestion bar: the caret sits after "mon".
        textView.text = UserDefaults.standard.string(forKey: "text") ?? "Bonjour tout le mon"
        textView.autocorrectionType = .default
        textView.layer.borderColor = UIColor.systemBlue.cgColor
        textView.layer.borderWidth = 1
        textView.accessibilityIdentifier = "probe.text"
        status.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        status.numberOfLines = 0
        status.textColor = .secondaryLabel
        [textView, status].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; view.addSubview($0) }
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 8),
            textView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -8),
            textView.heightAnchor.constraint(equalToConstant: 90),
            status.topAnchor.constraint(equalTo: textView.bottomAnchor, constant: 6),
            status.leadingAnchor.constraint(equalTo: textView.leadingAnchor),
            status.trailingAnchor.constraint(equalTo: textView.trailingAnchor),
        ])
        let nc = NotificationCenter.default
        for name in [UIResponder.keyboardWillShowNotification, UIResponder.keyboardDidShowNotification,
                     UIResponder.keyboardWillHideNotification, UIResponder.keyboardDidHideNotification,
                     UIResponder.keyboardDidChangeFrameNotification] {
            nc.addObserver(self, selector: #selector(keyboard(_:)), name: name, object: nil)
        }
        nc.addObserver(self, selector: #selector(inputMode(_:)), name: UITextInputMode.currentInputModeDidChangeNotification, object: nil)
        registerForTraitChanges([UITraitHorizontalSizeClass.self, UITraitVerticalSizeClass.self]) { (vc: ProbeViewController, _) in
            vc.snapshot("traitChange")
        }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.snapshot("tick") }
        if #available(iOS 27.1, *) {
            let hinge = UIHingeInteraction { [weak self] _, update in
                if let h = update.hinge {
                    log.notice("KBPROBE hinge status=\(h.status.rawValue) angleDeg=\(String(format: "%.1f", h.angle * 180 / .pi), privacy: .public)")
                } else {
                    log.notice("KBPROBE hinge nil")
                }
                self?.snapshot("hinge")
            }
            view.addInteraction(hinge)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        focus("viewDidAppear")
    }

    func focus(_ why: String) {
        textView.becomeFirstResponder()
        textView.selectedRange = NSRange(location: (textView.text as NSString).length, length: 0)
        snapshot("focus:\(why)")
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        log.notice("KBPROBE viewWillTransition to=\(sz(size), privacy: .public)")
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in self?.snapshot("transitionDone") }
    }

    @objc func inputMode(_ n: Notification) { snapshot("inputModeChange") }

    @objc func keyboard(_ n: Notification) {
        let end = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
        let screen = n.object as? UIScreen
        // keyboardFrameEnd is in the screen's coordinate space; convert to the window.
        var inWindow = end
        if let window = view.window, let space = screen?.coordinateSpace ?? view.window?.windowScene?.screen.coordinateSpace {
            inWindow = window.convert(end, from: space)
        }
        lastKeyboard = inWindow
        let name = n.name.rawValue.replacingOccurrences(of: "UIKeyboard", with: "").replacingOccurrences(of: "Notification", with: "")
        let screenSize = screen.map { sz($0.bounds.size) } ?? "nil"
        log.notice("KBPROBE kb \(name, privacy: .public) endScreen=\(rc(end), privacy: .public) inWindow=\(rc(inWindow), privacy: .public) notifScreen=\(screenSize, privacy: .public)")
        snapshot("kb:\(name)")
        if n.name == UIResponder.keyboardDidHideNotification, refocus {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.focus("refocusAfterHide") }
        }
    }

    func snapshot(_ why: String) {
        let scene = view.window?.windowScene
        let orient = scene?.effectiveGeometry.interfaceOrientation.rawValue ?? -1
        let sceneScreen = scene.map { sz($0.screen.bounds.size) } ?? "none"
        let main = sz(UIScreen.main.bounds.size)
        let screens = UIScreen.screens.map { sz($0.bounds.size) }.joined(separator: "|")
        let tc = traitCollection
        let mode = textView.textInputMode
        let modeID = (mode?.value(forKey: "identifier") as? String) ?? mode?.primaryLanguage ?? "nil"
        let win = view.window.map { sz($0.bounds.size) } ?? "none"
        var regions = "n/a"
        if #available(iOS 27.1, *) {
            let d = view.reservedRegions(kind: .division, options: .includeInactive).map { "div:\(rc($0.frame)):\($0.isActive)" }
            let o = view.reservedRegions(kind: .occlusion, options: .includeInactive).map { "occ:\(rc($0.frame)):\($0.isActive)" }
            regions = (d + o).isEmpty ? "none" : (d + o).joined(separator: ",")
        }
        let line = "why=\(why) regions=\(regions) sceneOrient=\(orient) sceneScreen=\(sceneScreen) mainScreen=\(main) screens=\(screens) window=\(win) idiom=\(tc.userInterfaceIdiom.rawValue) h=\(tc.horizontalSizeClass.rawValue) v=\(tc.verticalSizeClass.rawValue) first=\(textView.isFirstResponder) kb=\(rc(lastKeyboard)) mode=\(modeID)"
        status.text = line.replacingOccurrences(of: " ", with: "\n")
        if why != "tick" || UserDefaults.standard.bool(forKey: "logTicks") {
            log.notice("KBPROBE state \(line, privacy: .public)")
        }
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        w.rootViewController = ProbeViewController()
        w.makeKeyAndVisible()
        window = w
        log.notice("KBPROBE scene willConnect screen=\(sz(ws.screen.bounds.size), privacy: .public)")
        // Added for #982's iPhone bench: the general runtime ignores the orientation-picker
        // event, so `notifyutil -p kbprobe.landscape|kbprobe.portrait` turns the scene instead.
        for (name, mask) in [("kbprobe.landscape", UIInterfaceOrientationMask.landscapeRight), ("kbprobe.portrait", .portrait)] {
            let box = Unmanaged.passRetained(OrientBox(scene: ws, mask: mask)).toOpaque()
            CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), box, { _, observer, _, _, _ in
                guard let observer else { return }
                let b = Unmanaged<OrientBox>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async {
                    log.notice("KBPROBE requestGeometry mask=\(b.mask.rawValue)")
                    b.scene?.requestGeometryUpdate(.iOS(interfaceOrientations: b.mask)) { error in
                        log.notice("KBPROBE geometryUpdate error=\(error.localizedDescription, privacy: .public)")
                    }
                }
            }, name as CFString, nil, .deliverImmediately)
        }
        if let arg = UserDefaults.standard.string(forKey: "orient") {
            let mask: UIInterfaceOrientationMask = arg == "landscape" ? .landscapeRight : (arg == "portrait" ? .portrait : .all)
            ws.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
                log.notice("KBPROBE geometryUpdate error=\(error.localizedDescription, privacy: .public)")
            }
        }
    }
    func windowScene(_ windowScene: UIWindowScene, didUpdateEffectiveGeometry previousEffectiveGeometry: UIWindowScene.Geometry) {
        let g = windowScene.effectiveGeometry
        log.notice("KBPROBE sceneGeometry orient=\(g.interfaceOrientation.rawValue) prev=\(previousEffectiveGeometry.interfaceOrientation.rawValue) screen=\(sz(windowScene.screen.bounds.size), privacy: .public) coord=\(sz(g.coordinateSpace.bounds.size), privacy: .public)")
        (window?.rootViewController as? ProbeViewController)?.snapshot("sceneGeometry")
    }
    func sceneDidBecomeActive(_ scene: UIScene) {
        (window?.rootViewController as? ProbeViewController)?.snapshot("didBecomeActive")
    }
}

final class OrientBox {
    weak var scene: UIWindowScene?
    let mask: UIInterfaceOrientationMask
    init(scene: UIWindowScene, mask: UIInterfaceOrientationMask) { self.scene = scene; self.mask = mask }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
