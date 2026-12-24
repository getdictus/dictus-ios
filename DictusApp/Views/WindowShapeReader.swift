// DictusApp/Views/WindowShapeReader.swift
// Reads what the window says about the screen it is on, for the swipe-back screen (#1185).
import SwiftUI
import UIKit
import DictusCore

/// Reports the window's `WindowShape`: size, safe-area insets, concentric radius per corner
/// and the camera hole. Placed behind a view with `.ignoresSafeArea()`, so its own bounds
/// are the window's.
///
/// WHY UIKit: the per-corner radius (`cornerConfiguration`, iOS 26) and the camera region
/// (`reservedRegions(kind: .occlusion)`, iOS 27.1) are UIView APIs with no SwiftUI
/// counterpart. Both are public; neither reads the idiom or the model.
struct WindowShapeReader: UIViewRepresentable {
    let onChange: (WindowShape) -> Void

    func makeUIView(context: Context) -> WindowShapeProbeView {
        let view = WindowShapeProbeView()
        view.onChange = onChange
        return view
    }

    func updateUIView(_ uiView: WindowShapeProbeView, context: Context) {
        uiView.onChange = onChange
    }
}

final class WindowShapeProbeView: UIView {
    var onChange: ((WindowShape) -> Void)?
    private var lastReported: WindowShape?

    /// A camera is a region this small; the occlusion regions also hold the whole status
    /// strip (402 × 54 on an iPhone 17 Pro) and the Duo's column (84 × 174).
    private static let cameraMaxSide: CGFloat = 60

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        if #available(iOS 26.0, *) {
            // Concentric with the window: on a view the window's size, that is the radius
            // of the glass itself, per corner (the closed Duo's hinge side is 8, not 59).
            cornerConfiguration = .corners(radius: .containerConcentric())
        }
        // A cold start from the keyboard lays this view out while the scene is still
        // inactive, and nothing lays it out again once it is in front (#1327). Measure again
        // then, so a reading taken during the switch does not stay on screen.
        NotificationCenter.default.addObserver(
            self, selector: #selector(sceneDidActivate), name: UIScene.didActivateNotification, object: nil)
    }

    @objc private func sceneDidActivate(_ note: Notification) {
        guard let scene = note.object as? UIScene, scene === window?.windowScene else { return }
        report()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        report()
    }

    private func report() {
        guard let window, window.bounds.width > 0, window.bounds.height > 0 else { return }
        let insets = window.safeAreaInsets
        let shape = WindowShape(
            size: window.bounds.size,
            safeArea: .init(top: insets.top, left: insets.left, bottom: insets.bottom, right: insets.right),
            cornerRadii: cornerRadii(),
            cameraHole: cameraHole()
        )
        guard shape != lastReported else { return }
        lastReported = shape
        logReading(shape)
        // Not during layout: the callback writes SwiftUI state.
        DispatchQueue.main.async { [onChange] in onChange?(shape) }
    }

    /// One line per new reading, with the scene's state: what the device log needs to tell
    /// a reading taken during the switch from the glass itself (#1327).
    private func logReading(_ shape: WindowShape) {
        let radii = shape.cornerRadii.map {
            "\(Int($0.topLeft)),\(Int($0.topRight)),\(Int($0.bottomLeft)),\(Int($0.bottomRight))"
        } ?? "nil"
        let insets = shape.safeArea
        PersistentLog.log(.diagnosticProbe(
            component: "WindowShapeReader", instanceID: "swipeBack", action: "windowShapeReported",
            details: "size=\(Int(shape.size.width))x\(Int(shape.size.height)) radii=\(radii) "
                + "insets=\(Int(insets.top)),\(Int(insets.left)),\(Int(insets.bottom)),\(Int(insets.right)) "
                + "scene=\(window?.windowScene?.activationState.rawValue ?? -1)"
        ))
    }

    /// The window's radius per corner, or nil when the system cannot say (before iOS 26,
    /// or before this view fills the window).
    private func cornerRadii() -> WindowShape.Corners? {
        guard #available(iOS 26.0, *), let window,
              convert(bounds, to: window).equalTo(window.bounds) else { return nil }
        return WindowShape.Corners(
            topLeft: effectiveRadius(corner: .topLeft),
            topRight: effectiveRadius(corner: .topRight),
            bottomLeft: effectiveRadius(corner: .bottomLeft),
            bottomRight: effectiveRadius(corner: .bottomRight)
        )
    }

    /// The smallest active occlusion region of camera size, without its margins.
    ///
    /// WHY `#if compiler(>=6.4.1)`: `reservedRegions` exists only in the iOS 27.1 SDK, and CI
    /// builds with Xcode 26.4.1 (Swift 6.3), as `AppleFoundationModelsPolishEngine` does for
    /// its iOS 27 type. Built with an older SDK, no hole is drawn; nothing else changes.
    private func cameraHole() -> CGRect? {
        #if compiler(>=6.4.1)
        guard #available(iOS 27.1, *) else { return nil }
        let holes: [CGRect] = reservedRegions(kind: .occlusion)
            .filter(\.isActive)
            .map { $0.frame.inset(by: $0.margins) }
        return holes
            .filter { $0.width <= Self.cameraMaxSide && $0.height <= Self.cameraMaxSide }
            .min { $0.width * $0.height < $1.width * $1.height }
        #else
        return nil
        #endif
    }
}
