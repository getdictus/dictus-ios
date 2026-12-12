// hingekbd: throwaway keyboard extension for #1181. Not product code.
// Embedded in KbProbe (study.kbprobe.hingekbd). It draws a status label and a globe, and logs
// (subsystem "hingekbd") everything a keyboard extension could use to see the iPhone Duo's hinge:
//   - UIHingeInteraction (UIKit, iOS 27.1) on the input view, and SwiftUI's onHingeChange;
//   - reserved regions of kind .division and .occlusion (iOS 27.1), active and inactive;
//   - the window scene's effective geometry, its screen, UIScreen.main and UIScreen.screens;
//   - the trait collection (size classes, idiom, scale) and every trait change;
//   - every NotificationCenter notification posted in the extension's process;
//   - UIDevice orientation notifications;
//   - CoreMotion availability and whether device motion updates arrive.
import UIKit
import SwiftUI
import CoreMotion
import os

let log = Logger(subsystem: "hingekbd", category: "probe")

private func sz(_ s: CGSize) -> String { "\(Int(s.width.rounded()))x\(Int(s.height.rounded()))" }
private func rc(_ r: CGRect) -> String {
    "\(Int(r.minX.rounded())),\(Int(r.minY.rounded())),\(Int(r.width.rounded()))x\(Int(r.height.rounded()))"
}

@available(iOS 27.1, *)
private struct HingeWatcher: View {
    var body: some View {
        Color.clear
            .onHingeChange { old, new in
                let s = new.hinge.map { "status=\(String(describing: $0.status)) angleDeg=\(String(format: "%.1f", $0.angle.degrees))" } ?? "nil"
                log.notice("HINGEKBD swiftuiHinge \(s, privacy: .public)")
            }
    }
}

final class KeyboardViewController: UIInputViewController {
    private let label = UILabel()
    private let globe = UIButton(type: .system)
    private let motion = CMMotionManager()
    private var motionSamples = 0
    private var observer: NSObjectProtocol?
    private var lastState = ""
    // #1232 experiment: the declared height, nudged by NUDGE points after each appearance.
    private lazy var heightC = view.heightAnchor.constraint(equalToConstant: 216)

    override func viewDidLoad() {
        super.viewDidLoad()
        label.numberOfLines = 0
        label.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        label.translatesAutoresizingMaskIntoConstraints = false
        globe.setTitle("🌐", for: .normal)
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        globe.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        view.addSubview(globe)
        NSLayoutConstraint.activate([
            heightC,
            label.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            globe.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            globe.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8),
        ])

        if #available(iOS 27.1, *) {
            let interaction = UIHingeInteraction { [weak self] _, update in
                if let h = update.hinge {
                    log.notice("HINGEKBD uikitHinge status=\(h.status.rawValue) angleDeg=\(String(format: "%.1f", h.angle * 180 / .pi), privacy: .public)")
                } else {
                    log.notice("HINGEKBD uikitHinge nil")
                }
                self?.snapshot("uikitHinge")
            }
            view.addInteraction(interaction)
            let host = UIHostingController(rootView: HingeWatcher())
            addChild(host)
            host.view.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
            view.addSubview(host.view)
            host.didMove(toParent: self)
        } else {
            log.notice("HINGEKBD noHingeAPI")
        }

        registerForTraitChanges([UITraitHorizontalSizeClass.self, UITraitVerticalSizeClass.self,
                                 UITraitUserInterfaceIdiom.self, UITraitDisplayScale.self]) { (vc: KeyboardViewController, old: UITraitCollection) in
            vc.snapshot("traitChange")
        }

        // Every notification this process sees, minus the per-frame noise.
        observer = NotificationCenter.default.addObserver(forName: nil, object: nil, queue: .main) { n in
            let name = n.name.rawValue
            if name.hasPrefix("_UIWindow") || name.contains("Accessibility") || name.hasPrefix("NSThread") { return }
            log.notice("HINGEKBD notif \(name, privacy: .public)")
        }
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()

        var cm = "deviceMotion=\(motion.isDeviceMotionAvailable) accel=\(motion.isAccelerometerAvailable) gyro=\(motion.isGyroAvailable)"
        if #available(iOS 27.2, *) { cm += " auth=\(CMMotionManager.authorizationStatus.rawValue)" }
        log.notice("HINGEKBD coreMotion \(cm, privacy: .public) fullAccess=\(self.hasFullAccess)")
        if motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 0.5
            motion.startDeviceMotionUpdates(to: .main) { [weak self] m, e in
                guard let self else { return }
                self.motionSamples += 1
                if self.motionSamples <= 3 || self.motionSamples % 20 == 0 {
                    log.notice("HINGEKBD deviceMotion n=\(self.motionSamples) gravity=\(m.map { "\($0.gravity.x),\($0.gravity.y),\($0.gravity.z)" } ?? "nil", privacy: .public) error=\(e?.localizedDescription ?? "none", privacy: .public)")
                }
            }
        }
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.snapshot("tick") }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        log.notice("HINGEKBD viewWillTransition to=\(sz(size), privacy: .public)")
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in self?.snapshot("transitionDone") }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        snapshot("layout")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        snapshot("viewDidAppear")
        let nudge = CGFloat(Double(ProcessInfo.processInfo.environment["NUDGE"] ?? "") ?? 1)
        if nudge != 0 {
            heightC.constant = 216 + nudge
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.heightC.constant = 216; log.notice("HINGEKBD nudged back") }
        }
    }

    /// Logs the state when it differs from the last line logged (ticks included), so a change
    /// that no callback reports still shows up within a second.
    private func snapshot(_ why: String) {
        let scene = view.window?.windowScene
        let geo = scene.map { "orient=\($0.effectiveGeometry.interfaceOrientation.rawValue) coord=\(sz($0.effectiveGeometry.coordinateSpace.bounds.size)) screen=\(sz($0.screen.bounds.size))" } ?? "noScene"
        var regions = "n/a"
        if #available(iOS 27.1, *) {
            let d = view.reservedRegions(kind: .division, options: .includeInactive).map { "div:\(rc($0.frame)):\($0.isActive)" }
            let o = view.reservedRegions(kind: .occlusion, options: .includeInactive).map { "occ:\(rc($0.frame)):\($0.isActive)" }
            regions = (d + o).isEmpty ? "none" : (d + o).joined(separator: ",")
            // The same query on the extension's window and on the input view's superview.
            for (tag, v) in [("win", view.window as UIView?), ("sup", view.superview)] {
                guard let v else { regions += " \(tag)=nil"; continue }
                let r = v.reservedRegions(kind: .division, options: .includeInactive) + v.reservedRegions(kind: .occlusion, options: .includeInactive)
                regions += " \(tag)=" + (r.isEmpty ? "none" : r.map { "\(rc($0.frame)):\($0.isActive)" }.joined(separator: ","))
            }
        }
        let tc = traitCollection
        let win = view.window.map { "\(rc($0.frame))" } ?? "none"
        let state = "\(geo) regions=\(regions) view=\(sz(view.bounds.size)) window=\(win) main=\(sz(UIScreen.main.bounds.size)) screens=\(UIScreen.screens.map { sz($0.bounds.size) }.joined(separator: "|")) h=\(tc.horizontalSizeClass.rawValue) v=\(tc.verticalSizeClass.rawValue) idiom=\(tc.userInterfaceIdiom.rawValue) devOrient=\(UIDevice.current.orientation.rawValue) motionSamples=\(motionSamples)"
        label.text = state.replacingOccurrences(of: " ", with: "\n")
        if state != lastState || why != "tick" && why != "layout" {
            if state != lastState || why == "uikitHinge" || why == "traitChange" || why == "transitionDone" || why == "viewDidAppear" {
                log.notice("HINGEKBD state why=\(why, privacy: .public) \(state, privacy: .public)")
            }
            lastState = state
        }
    }
}
