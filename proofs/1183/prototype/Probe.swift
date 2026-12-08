import SwiftUI
import UIKit

// Measurement probe: window size, safe area, size classes, idiom, hinge, tab bar frame.
struct GeometrySnapshot: Codable {
    var label: String
    var windowWidth: CGFloat, windowHeight: CGFloat
    var safeTop: CGFloat, safeLeading: CGFloat, safeBottom: CGFloat, safeTrailing: CGFloat
    var windowSafeTop: CGFloat, windowSafeLeft: CGFloat, windowSafeBottom: CGFloat, windowSafeRight: CGFloat
    var horizontalSizeClass: String, verticalSizeClass: String, idiom: String
    var hingeStatus: String, hingeAngle: CGFloat
    var tabBarFrame: String
    var orientation: String
    var reserved: String
}

@MainActor final class HingeObserver: ObservableObject {
    @Published var status = "n/a"
    @Published var angle: CGFloat = -1
    var interaction: AnyObject?
    func attach(to view: UIView) {
        if #available(iOS 27.1, *) {
            let i = UIHingeInteraction { [weak self] _, update in
                guard let hinge = update.hinge else { self?.status = "nil"; return }
                switch hinge.status {
                case .closed: self?.status = "closed"
                case .partiallyOpen: self?.status = "partiallyOpen"
                case .fullyOpen: self?.status = "fullyOpen"
                default: self?.status = "unknown"
                }
                self?.angle = hinge.angle
            }
            view.addInteraction(i)
            interaction = i
        }
    }
}

struct HingeHost: UIViewRepresentable {
    let observer: HingeObserver
    func makeUIView(context: Context) -> UIView { let v = UIView(); observer.attach(to: v); return v }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

func findTabBarFrame() -> String {
    guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = scene.windows.first else { return "no window" }
    var out: [String] = []
    func walk(_ v: UIView, depth: Int) {
        let name = String(describing: type(of: v))
        if v is UITabBar || name.contains("TabBar") || name.contains("Sidebar") || name.contains("FloatingBar") {
            let f = v.convert(v.bounds, to: window)
            if f.width > 1 && f.height > 1 && !v.isHidden && v.alpha > 0.01 {
                out.append("\(name) x=\(Int(f.minX)) y=\(Int(f.minY)) w=\(Int(f.width)) h=\(Int(f.height))")
            }
        }
        if depth < 40 { for s in v.subviews { walk(s, depth: depth + 1) } }
    }
    walk(window, depth: 0)
    return out.prefix(8).joined(separator: " | ")
}

struct ProbeContent: View {
    let label: String
    @Environment(\.horizontalSizeClass) var h
    @Environment(\.verticalSizeClass) var v
    @StateObject var hinge = HingeObserver()
    @State var text = ""
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.blue.opacity(0.12)
                Rectangle().stroke(Color.red, lineWidth: 2)
                Text(text).font(.system(size: 12, design: .monospaced)).padding()
                HingeHost(observer: hinge).frame(width: 1, height: 1)
            }
            .onAppear { refresh(geo) }
            .onChange(of: geo.size) { _, _ in refresh(geo) }
            .onChange(of: geo.safeAreaInsets) { _, _ in refresh(geo) }
            .onChange(of: hinge.status) { _, _ in refresh(geo) }
            .task { while true { try? await Task.sleep(for: .seconds(1)); refresh(geo) } }
        }
    }
    func refresh(_ geo: GeometryProxy) {
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        let window = scene?.windows.first
        let ws = window?.safeAreaInsets ?? .zero
        let o: String
        switch scene?.effectiveGeometry.interfaceOrientation {
        case .portrait: o = "portrait"; case .landscapeLeft: o = "landscapeLeft"
        case .landscapeRight: o = "landscapeRight"; case .portraitUpsideDown: o = "upsideDown"
        default: o = "unknown" }
        let s = GeometrySnapshot(label: label,
            windowWidth: window?.bounds.width ?? 0, windowHeight: window?.bounds.height ?? 0,
            safeTop: geo.safeAreaInsets.top, safeLeading: geo.safeAreaInsets.leading,
            safeBottom: geo.safeAreaInsets.bottom, safeTrailing: geo.safeAreaInsets.trailing,
            windowSafeTop: ws.top, windowSafeLeft: ws.left, windowSafeBottom: ws.bottom, windowSafeRight: ws.right,
            horizontalSizeClass: h == .regular ? "regular" : "compact",
            verticalSizeClass: v == .regular ? "regular" : "compact",
            idiom: UIDevice.current.userInterfaceIdiom == .pad ? "pad" : "phone",
            hingeStatus: hinge.status, hingeAngle: hinge.angle,
            tabBarFrame: findTabBarFrame(), orientation: o, reserved: reservedRegions(window))
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(s) {
            text = String(data: d, encoding: .utf8) ?? ""
            let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("probe-\(label).json")
            try? d.write(to: url)
        }
    }
}

struct ProbeTabs: View {
    let adaptable: Bool
    var body: some View {
        if adaptable {
            TabView {
                Tab("Accueil", systemImage: "house.fill") { ProbeContent(label: "sidebarAdaptable") }
                Tab("Modèles", systemImage: "cpu") { Text("M") }
                Tab("Réglages", systemImage: "gearshape.fill") { Text("R") }
            }.tabViewStyle(.sidebarAdaptable)
        } else {
            TabView {
                Tab("Accueil", systemImage: "house.fill") { ProbeContent(label: "tabview") }
                Tab("Modèles", systemImage: "cpu") { Text("M") }
                Tab("Réglages", systemImage: "gearshape.fill") { Text("R") }
            }
        }
    }
}

@MainActor func reservedRegions(_ window: UIWindow?) -> String {
    guard let window else { return "" }
    var out: [String] = []
    if #available(iOS 27.1, *) {
        for (name, kind) in [("division", UIView.ReservedRegion.Kind.division), ("occlusion", UIView.ReservedRegion.Kind.occlusion)] {
            for r in window.reservedRegions(kind: kind, options: .includeInactive) {
                let f = r.frame; let m = r.margins
                out.append("\(name) active=\(r.isActive) x=\(Int(f.minX)) y=\(Int(f.minY)) w=\(Int(f.width)) h=\(Int(f.height)) margins=\(Int(m.top)),\(Int(m.left)),\(Int(m.bottom)),\(Int(m.right))")
            }
        }
    }
    return out.joined(separator: " | ")
}
