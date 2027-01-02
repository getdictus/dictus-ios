// DictusAppTests/SuggestionBarActivationTests.swift
import DictusCore
import SwiftUI
import XCTest

/// VoiceOver activates a suggestion without any finger landing on it (#1478): the word it
/// announced goes in, in both looks of the bar. A simulator has no VoiceOver; these call what
/// VoiceOver calls, `accessibilityActivate`, on the element it reads.
@MainActor
final class SuggestionBarActivationTests: XCTestCase {
    private final class Shown: ObservableObject {
        @Published var bar = SuggestionTap.Bar(words: ["Toujo", "Tout", "Tokyo"], mode: .completions, currentWord: "Toujo")
        let touches = SuggestionTouches()

        init() {
            touches.readField = { [unowned self] in SuggestionTap.Field(before: bar.currentWord) }
        }
    }

    private struct Host: View {
        @ObservedObject var shown: Shown
        let onTap: (SuggestionTap.Touch) -> Void

        var body: some View {
            SuggestionBarView(
                suggestions: shown.bar.words, mode: shown.bar.mode,
                onTap: { slot in onTap(shown.touches.touch(on: slot)) }
            )
            .onChange(of: shown.bar, initial: true) { _, bar in shown.touches.show(bar) }
            .frame(width: 300, height: 48)
            .environment(\.accessibilityEnabled, true)
        }
    }

    private var storedLook: Any?

    override func setUp() async throws {
        storedLook = AppGroup.defaults.object(forKey: SharedKeys.keyboardSuggestionCapsules)
    }

    override func tearDown() async throws {
        AppGroup.defaults.set(storedLook, forKey: SharedKeys.keyboardSuggestionCapsules)
        SuggestionBarLook.shared.refresh(KeyboardFeatureSettings())
    }

    func testActivatingASlotWritesTheWordItAnnounces() async throws {
        for capsules in [true, false] {
            AppGroup.defaults.set(capsules, forKey: SharedKeys.keyboardSuggestionCapsules)
            SuggestionBarLook.shared.refresh(KeyboardFeatureSettings())
            XCTAssertEqual(SuggestionBarLook.shared.drawsCapsules, capsules)
            try await assertActivation("capsules \(capsules)")
        }
    }

    private func assertActivation(_ look: String) async throws {
        let shown = Shown()
        var taps: [SuggestionTap.Touch] = []
        let host = UIHostingController(rootView: Host(shown: shown) { taps.append($0) })
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        let wait = ScreenWait()

        try await wait.until("\(look): the bar is drawn") { element("Tout", in: host) != nil }
        try await Task.sleep(for: .seconds(SuggestionTap.fade * 2))
        XCTAssertEqual(element("Tout", in: host)?.accessibilityActivate(), true, look)
        XCTAssertEqual(taps.last.map(written), .replaceWord(with: "Tout", deleteCount: 5), look)

        // The same slot, another word: the one it announces now, not the one activated before.
        shown.bar = SuggestionTap.Bar(words: ["Toujou", "Toutou", "Toujours"], mode: .completions, currentWord: "Toujou")
        try await wait.until("\(look): the next words are drawn") { element("Toutou", in: host) != nil }
        try await Task.sleep(for: .seconds(SuggestionTap.fade * 2))
        XCTAssertEqual(element("Toutou", in: host)?.accessibilityActivate(), true, look)
        XCTAssertEqual(taps.last.map(written), .replaceWord(with: "Toutou", deleteCount: 6), look)
        XCTAssertEqual(taps.count, 2, look)
    }

    /// What the keyboard writes for `touch` when nothing has changed since.
    private func written(_ touch: SuggestionTap.Touch) -> SuggestionTap.Action {
        SuggestionTap.lift(touch, bar: touch.bar, field: touch.field).action
    }

    private func element(_ label: String, in host: UIViewController) -> NSObject? {
        host.view.layoutIfNeeded()
        return (host.view.accessibilityElements as? [NSObject])?.first { $0.accessibilityLabel == label }
    }
}
