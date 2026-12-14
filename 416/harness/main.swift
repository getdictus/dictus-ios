// Out-of-process harness for #416: hosts the real KeyboardWaveformView.swift in a
// window, starts the animation, takes the view out of the window WITHOUT telling the
// driver to stop, and reports whether the CADisplayLink kept ticking.
import UIKit
import SwiftUI
import QuartzCore
import DictusCore

/// Every line goes to the app's Documents/h416.txt, read back from the host with
/// `simctl get_app_container … data`.
func report(_ line: String) {
    print(line)
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("h416.txt")
    let data = Data((line + "\n").utf8)
    if let handle = try? FileHandle(forWritingTo: url) {
        handle.seekToEndOfFile(); handle.write(data); try? handle.close()
    } else {
        try? data.write(to: url)
    }
}

@MainActor
func linkState(_ driver: KeyboardWaveformDriver) -> String {
    let child = Mirror(reflecting: driver).children.first { $0.label == "displayLink" }
    guard let value = child?.value else { return "unknown" }
    return String(describing: value) == "nil" ? "nil" : "live"
}

@MainActor
func pause(_ seconds: Double) async {
    try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
}

@MainActor
func runScenario(root: UIViewController) async {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    try? FileManager.default.removeItem(at: docs.appendingPathComponent("h416.txt"))
    let driver = KeyboardWaveformDriver.shared
    func attach() -> UIHostingController<KeyboardWaveformView> {
        let host = UIHostingController(rootView: KeyboardWaveformView(maxHeight: 120, driver: driver))
        root.addChild(host)
        host.view.frame = root.view.bounds
        root.view.addSubview(host.view)
        host.didMove(toParent: root)
        return host
    }
    func detach(_ host: UIHostingController<KeyboardWaveformView>) {
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
    }

    // Overlay opens on a recording: the driver is told to run, the view is in a window.
    var host: UIHostingController<KeyboardWaveformView>? = attach()
    driver.sync(presenterID: "harness", status: .recording,
                energyLevels: Array(repeating: 0.6, count: 10), isVisible: true)
    await pause(0.5)
    let tickAttached = driver.renderTick
    report("H416 attached: renderTick=\(tickAttached) link=\(linkState(driver))")

    // The view leaves its window mid-animation. Nobody calls sync(isVisible: false).
    weak let weakHost = host
    weak let weakView = host?.view
    if let current = host { detach(current) }
    host = nil
    await pause(1.0)
    let tickDetached = driver.renderTick
    report("H416 detached 1.0s: renderTick=\(tickDetached) ticksWhileDetached=\(tickDetached - tickAttached) link=\(linkState(driver)) hostFreed=\(weakHost == nil) viewFreed=\(weakView == nil)")

    // The overlay comes back while the driver still says run: the waveform must move again.
    let again = attach()
    await pause(0.5)
    let tickBack = driver.renderTick
    report("H416 reattached 0.5s: ticksAfterReattach=\(tickBack - tickDetached) link=\(linkState(driver))")

    // Normal close: the root view tells the driver the overlay is gone.
    driver.sync(presenterID: "harness", status: .idle, energyLevels: [], isVisible: false)
    detach(again)
    await pause(0.3)
    report("H416 closed: link=\(linkState(driver))")
    report("H416 done")
    exit(0)
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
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
        let window = UIWindow(windowScene: windowScene)
        let root = UIViewController()
        window.rootViewController = root
        window.makeKeyAndVisible()
        self.window = window
        Task { @MainActor in await runScenario(root: root) }
    }
}

setvbuf(stdout, nil, _IONBF, 0)
reportProbe = report
UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
