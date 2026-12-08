import SwiftUI

@main
struct DesignApp: App {
    var body: some Scene {
        WindowGroup {
            Root()
        }
    }
}

struct Root: View {
    let screen = UserDefaults.standard.string(forKey: "screen") ?? "probe"
    var body: some View {
        switch screen {
        case "probe": ProbeTabs(adaptable: false)
        case "probeSidebar": ProbeTabs(adaptable: true)
        case "probeBare": ProbeContent(label: "bare")
        default: MockRoot(screen: screen)
        }
    }
}
