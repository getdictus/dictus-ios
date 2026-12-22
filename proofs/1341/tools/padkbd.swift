// padkbd: throwaway keyboard extension for #1338. It declares 338 pt (Dictus's mini grid, 286, plus
// its 52 pt bar) and paints itself, so a screenshot and the host's keyboard frame show what
// iPadOS adds around a third-party keyboard on this iPad. Not product code.
import UIKit
final class KeyboardViewController: UIInputViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemTeal
        let h = view.heightAnchor.constraint(equalToConstant: 338); h.priority = .init(999); h.isActive = true
        let b = UIButton(type: .system); b.setTitle("globe needed: \(needsInputModeSwitchKey)", for: .normal)
        b.frame = CGRect(x: 8, y: 8, width: 300, height: 44); view.addSubview(b)
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        (view.subviews.first as? UIButton)?.setTitle("globe needed: \(needsInputModeSwitchKey)", for: .normal)
    }
}
