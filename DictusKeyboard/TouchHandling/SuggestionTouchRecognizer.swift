// DictusKeyboard/TouchHandling/SuggestionTouchRecognizer.swift
import DictusCore
import UIKit

/// Tells `SuggestionTouches` when a finger lands above the keys, and when the last one is gone
/// (#1478). It only listens: it never recognizes anything, and holds back or cancels no touch.
final class SuggestionTouchRecognizer: UIGestureRecognizer {
    private let suggestionTouches: SuggestionTouches
    private var landings = 0

    init(_ suggestionTouches: SuggestionTouches) {
        self.suggestionTouches = suggestionTouches
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        landings += 1
        let isAlone = touches.count == 1 && fingersDown(event).subtracting(touches).isEmpty
        suggestionTouches.land(at: touches.map(\.timestamp).min() ?? 0, isAlone: isAlone)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { finish(event) }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { finish(event) }

    private func finish(_ event: UIEvent) {
        guard fingersDown(event).isEmpty else { return }
        state = .failed
        // The button under the finger acts in this same event, after the recognizers.
        let landing = landings
        DispatchQueue.main.async { [weak self] in
            guard let self, self.landings == landing else { return }
            self.suggestionTouches.forget()
        }
    }

    /// Asked of the event, not counted: a lift that never arrives cannot leave a finger behind.
    private func fingersDown(_ event: UIEvent) -> Set<UITouch> {
        (event.touches(for: self) ?? []).filter { $0.phase != .ended && $0.phase != .cancelled }
    }
}
