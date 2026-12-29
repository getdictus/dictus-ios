// DictusKeyboard/Vendored/Views/GiellaKeyboardView.swift
// Vendored from giellakbd-ios Keyboard/Views/GiellaKeyboardView.swift
// Stripped: No external dependencies to remove (no Sentry in this file)

import UIKit
import DictusCore

/// What one tick of the backspace auto-repeat achieved, which is what decides whether
/// the tick gives feedback and whether the repeat carries on.
enum KeyRepeatOutcome {
    /// A deletion was issued into a live document.
    case deleted
    /// Nothing is selected and nothing is before the caret -- the document is empty
    /// (#419), or the caret sits at its very start (#431) -- so the hold has nothing left
    /// to do. Apple's keyboard stops repeating in both cases rather than ticking on in
    /// silence, measured in docs/research/419-backspace-cadence/ and
    /// docs/research/431-backspace-offset-zero/.
    case nothingToDelete
    /// There is no document to delete into -- the controller went away mid-hold. Stay
    /// silent; the teardown paths that own this case are what stop the timer (#390).
    case unavailable
}

protocol GiellaKeyboardViewDelegate: AnyObject {
    func didSwipeKey(_ key: KeyDefinition)
    func didTriggerKey(_ key: KeyDefinition)
    func didTriggerDoubleTap(forKey key: KeyDefinition)
    func didTriggerHoldKey(_ key: KeyDefinition)
    /// Perform `key`'s auto-repeat action and report what it achieved. The repeat tick
    /// fires its haptic and its click on that answer (#390), and stops on it (#419).
    func didTriggerRepeat(_ key: KeyDefinition, wordMode: Bool) -> KeyRepeatOutcome
    func didMoveCursor(_ movement: Int)
    /// The text the host shares around its cursor, for the space-bar trackpad (#950).
    func trackpadTextContext() -> (before: String, after: String)
    /// Delete swipe (#609): backspace went down at `x`; `step` is one word's slide. With
    /// the setting off the delegate starts no slide, and its moves then never claim it.
    func deleteSwipeBegan(atX x: CGFloat, step: CGFloat)
    /// The backspace finger moved; true once the slide owns it, which stops the repeat.
    func deleteSwipeMoved(toX x: CGFloat) -> Bool
    /// The backspace finger's touch ended, however it ended.
    func deleteSwipeEnded()
}

@objc protocol GiellaKeyboardViewKeyboardKeyDelegate {
    @objc func didTriggerKeyboardButton(sender: UIView, forEvent event: UIEvent)
}

protocol GiellaKeyboardViewProvider {
    var page: KeyboardPage { get set }
    func update()
    func remove()
    var topAnchor: NSLayoutYAxisAnchor { get }
    var bottomAnchor: NSLayoutYAxisAnchor { get }
    var leftAnchor: NSLayoutXAxisAnchor { get }
    var rightAnchor: NSLayoutXAxisAnchor { get }
}

final internal class GiellaKeyboardView: UIView,
    GiellaKeyboardViewProvider,
    UICollectionViewDataSource,
    UICollectionViewDelegate,
    UICollectionViewDelegateFlowLayout,
    LongPressOverlayDelegate,
    LongPressCursorMovementDelegate,
    UIGestureRecognizerDelegate
{
    // The three cadences below are Apple's own, measured rather than guessed --
    // Apple documents none of this. See docs/research/419-backspace-cadence/ for the
    // timeline and the raw samples (#419).
    private static let pauseBeforeRepeatTimeInterval: TimeInterval = 0.5
    private static let keyRepeatTimeInterval: TimeInterval = 0.1
    /// Word mode is slower than character mode, not faster: Apple's word deletions
    /// arrive as spaced waves 345.7-358.6 ms apart (mean 350.0 over 20 intervals),
    /// where ours used to arrive at the character cadence -- ten words a second, with
    /// no gap between them, which is how a held backspace ate whole paragraphs (#419).
    private static let wordModeRepeatTimeInterval: TimeInterval = 0.35
    private var theme: Theme

    /// Var since #1148, for `replaceDefinitionInPlace` only: a field's « . » key comes and
    /// goes without a new view.
    private(set) var definition: KeyboardDefinition

    weak var delegate: (GiellaKeyboardViewDelegate & GiellaKeyboardViewKeyboardKeyDelegate)?

    private var ghostKeyView: GhostKeyView?

    /// The rows on screen: the joined page, or its split rows on the iPhone Duo open upright
    /// (#1190). Built with the grid (`calculateRows`), and what every cell and touch is read from.
    ///
    /// WHY stored: iPadOS takes the width to 0 and back while it floats or docks the keyboard,
    /// and UIKit can ignore a reload made meanwhile (#1367). Shift or the field may change in
    /// between; the rows, their page and their geometry then stay the ones on screen, or a key's
    /// index would point outside them. The change is drawn when the width comes back.
    private var currentPage: [[KeyDefinition]] = []
    /// `page` when those rows were built, and the page they were taken from (`drawnPage`).
    private var shownPage: KeyboardPage = .normal
    private var shownRowsPage: KeyboardPage = .normal
    /// The size of the view when the rows and the key plane were built; nil before the first time.
    private var builtGrid: CGSize?
    /// Something changed while the view had no width, and is not drawn yet.
    private var hasPendingChange = false

    /// Whether the shifted page is up because the user tapped shift, and not because a sentence
    /// starts. Set before `page`, whose change redraws the keys.
    var isManualShift = false {
        didSet {
            if isManualShift != oldValue, page == .shifted, drawsPadRows { update() }
        }
    }

    /// The page whose keys are drawn. On the docked iPad a capital the keyboard puts there itself
    /// is for the letters only, as on Apple's: « , » and « . » keep their lower symbol, where a
    /// tapped shift gives « ? » and « ' » (#1354), and so does « à » on the 13"'s number row,
    /// where it gives « 0 » (#1355).
    private var drawnPage: KeyboardPage {
        page == .shifted && !isManualShift && drawsPadRows ? .capslock : page
    }

    /// The page a key draws its state from. Where a caps lock key shows caps lock, shift stays off,
    /// as on Apple's 11" and 13" (#1355); without one, shift shows both.
    private func statePage(for key: KeyDefinition) -> KeyboardPage {
        guard key.type == .shift, shownPage == .capslock,
              currentPage.contains(where: { $0.contains { $0.type == .caps } }) else { return shownPage }
        return .normal
    }

    private func keyDefinitionsForPage(_ page: KeyboardPage) -> [[KeyDefinition]] {
        guard let layout = (drawsPadRows ? definition.padLayout : nil) ?? definition.currentDeviceLayout else {
            return []
        }
        switch page {
        case .symbols1:
            return layout.symbols1
        case .symbols2:
            return layout.symbols2
        case .capslock:
            return layout.capslock ?? layout.shifted
        case .shifted:
            return layout.shifted
        default:
            return layout.normal
        }
    }

    /// Whether the docked iPad's own rows are drawn (#1354, `PadKeyRows`). Settled with the rows
    /// (`calculateRows`): the floating keyboard and the docked one do not have as many keys, nor
    /// rows, so floating or docking the keyboard swaps them with the `bounds` change that
    /// redraws the grid.
    private var drawsPadRows = PadKeyRows.areUsed(device: deviceCapabilities, keyboardWidth: 0)

    /// The row a long-press popup sizes its keys against: the first of the current page's
    /// letter rows.
    ///
    /// WHY not `currentPage.first`, which is what this was (#337): with the number row on
    /// (#331) the first row of a letter page is the ten digits, and QWERTZ is the one layout
    /// whose letter rows do not carry ten keys — ü closes the top row, ö and ä the home row
    /// (#151). Sizing off the first row therefore moved the divisor 11 → 10 the moment the
    /// setting was turned on, and every QWERTZ popup key got ~10% wider. The digit row is not
    /// representative of the keyboard the popup belongs to; the letter rows are.
    ///
    /// WHY not the pressed key's own row, the other candidate in #337: it would size the popup
    /// by an accident of which row was tapped, and QWERTZ rows 1-2 and row 3 do not agree.
    ///
    /// WHY the row is recognised by its contents rather than by asking
    /// `KeyboardLayouts.drawsDigitRow`: that flag is read at long-press time and the page was
    /// built earlier, so the two can disagree while a rebuild is pending. The contents cannot.
    ///
    /// The symbols pages are excluded because their leading digits are their own — `symbols1`
    /// carries `1234567890` as its real first row and never gets the injected one.
    private var popupSizingRow: [KeyDefinition]? {
        let rows = currentPage
        switch shownPage {
        case .normal, .shifted, .capslock:
            guard let first = rows.first, first.isDigitRow else {
                return rows.first
            }
            return rows.dropFirst().first
        case .symbols1, .symbols2:
            return rows.first
        }
    }

    public var page: KeyboardPage = .normal {
        didSet {
            update()
        }
    }

    private let reuseIdentifier = "cell"
    private let collectionView: UICollectionView
    private let layout = UICollectionViewFlowLayout()

    private var longpressController: LongPressBehaviorProvider?
    private var currentlyLongpressedKey: KeyDefinition?
    /// The finger on the space bar whose hold may start the trackpad (#950).
    private weak var spaceHoldTouch: UITouch?

    private var keyboardButtonFrame: CGRect? {
        didSet {
            // CRITICAL — never mutate the view hierarchy here (#202). This setter runs
            // inside the collection view's layout pass (`willDisplay`), and `bounds.didSet`
            // resets it to nil on every Auto Layout pass. The original giellakbd code
            // tore down and re-added the overlay button on each change; addSubview /
            // removeFromSuperview invalidate the parent's layout, which re-runs the pass,
            // which fires this setter again → infinite layout loop. On device the loop
            // allocates until the ~90 MB jetsam limit kills the extension (~4 s); on the
            // simulator it spins forever and the keyboard renders as a blank grey area.
            // Instead: create the button once, then only move/hide it — neither
            // `frame` assignment nor `isHidden` invalidates the parent's layout.
            guard keyboardButtonFrame != oldValue else { return }
            if let keyboardButtonFrame = keyboardButtonFrame {
                let button = keyboardButtonExtraButton ?? makeKeyboardButton()
                button.frame = keyboardButtonFrame
                button.isHidden = false
            } else {
                keyboardButtonExtraButton?.isHidden = true
            }
        }
    }

    /// One-time creation of the invisible tap surface overlaying the globe cell.
    /// Collection view cells are reused, so a stable UIButton on top of the cell is the
    /// reliable way to catch taps for `advanceToNextInputMode()`. Called at most once
    /// per keyboard view; the single `addSubview` happens before the first frame is
    /// visible, so it cannot feed the layout loop described above.
    private func makeKeyboardButton() -> UIButton {
        let button = UIButton()
        button.backgroundColor = .clear
        button.isAccessibilityElement = true
        button.accessibilityLabel = NSLocalizedString("accessibility.nextKeyboard", comment: "")
        // .allTouchEvents is REQUIRED: the delegate forwards to UIInputViewController.
        // handleInputModeList(from:with:), which needs the complete touch stream to
        // distinguish tap (advance to next keyboard) from long-press (keyboard picker
        // menu) and to support drag-selection inside the menu.
        button.addTarget(delegate,
                         action: #selector(GiellaKeyboardViewKeyboardKeyDelegate.didTriggerKeyboardButton),
                         for: UIControl.Event.allTouchEvents)
        addSubview(button)
        keyboardButtonExtraButton = button
        return button
    }

    private var keyboardButtonExtraButton: UIButton?
    private let hapticFeedback = UIImpactFeedbackGenerator(style: .light)

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private(set) lazy var longpressGestureRecognizer: UILongPressGestureRecognizer = {
        let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(GiellaKeyboardView.touchesFoundLongpress))
        recognizer.cancelsTouchesInView = false
        // Ensure touchesBegan is delivered immediately to the view, without waiting
        // for the gesture recognizer to fail. This prevents iOS from delaying touch
        // delivery at screen edges where system gesture disambiguation can add ~100ms.
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        // Picks the hold's length per touch: shorter on the space bar (#950).
        recognizer.delegate = self
        return recognizer
    }()

    required init(definition: KeyboardDefinition, theme: Theme) {
        self.definition = definition
        self.theme = theme

        collectionView = UICollectionView(frame: CGRect.zero, collectionViewLayout: layout)

        super.init(frame: CGRect.zero)
        update()

        collectionView.delegate = self
        collectionView.dataSource = self
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.register(KeyCell.self, forCellWithReuseIdentifier: reuseIdentifier)
        collectionView.isUserInteractionEnabled = false
        collectionView.isScrollEnabled = false
        // The grid never scrolls, and iOS 27 blurs its top edge into a paler band under the toolbar (#1336, #991).
        collectionView.hideEdgeEffects()

        addSubview(collectionView)
        collectionView.topAnchor.constraint(equalTo: topAnchor).enable()
        collectionView.bottomAnchor.constraint(equalTo: bottomAnchor).enable()
        collectionView.leftAnchor.constraint(equalTo: leftAnchor).enable()
        collectionView.rightAnchor.constraint(equalTo: rightAnchor).enable()
        collectionView.backgroundColor = .clear

        addGestureRecognizer(longpressGestureRecognizer)
        // The acting return key keeps the fill it was built with: repaint it when the app's
        // ping or an appearance changes the accent (#1186).
        NotificationCenter.default.addObserver(self, selector: #selector(accentDidChange),
                                               name: AccentTheme.didChange, object: nil)

        // Pre-warm the local haptic generator so first touch has zero latency
        hapticFeedback.prepare()

        isMultipleTouchEnabled = true
    }

    /// Puts `newDefinition` on screen in this view, the way a page change does (`page.didSet`
    /// → `update()`), and returns whether it did (#1148, the field « . » key).
    ///
    /// WHY in place and not through the controller's `reloadKeyboardLayout`: that rebuild
    /// writes the keyboard's declared height constraint, the zone #166 keeps out of every change
    /// that does not need it. A bottom row that gains or loses a key keeps the grid's height,
    /// so it needs nothing the rebuild does beyond what `update()` already does.
    ///
    /// Refused when any page would change its row count: that would change the key height
    /// inside an unchanged grid, which is the rebuild's job (the number row, #331).
    ///
    /// The spatial decoder's keys are cached by grid size, row count and plane, and none of
    /// the three moves here, so the cache goes: the next tap reads the narrower space bar.
    @discardableResult
    func replaceDefinitionInPlace(_ newDefinition: KeyboardDefinition) -> Bool {
        let rowCounts = { (layout: KeyboardDefinition.Layout?) in
            [layout?.normal.count, layout?.shifted.count, layout?.symbols1.count, layout?.symbols2.count]
        }
        guard rowCounts(newDefinition.currentDeviceLayout) == rowCounts(definition.currentDeviceLayout) else {
            return false
        }
        definition = newDefinition
        spatialKeysCache = nil
        update()
        return true
    }

    func updateTheme(theme: Theme) {
        self.theme = theme
        update()
    }

    /// Current label for the adaptive accent key. Updated by the bridge after each keystroke.
    /// Defaults to apostrophe (the most useful non-letter character in French).
    var accentKeyLabel: String = "'"

    public func update() {
        backgroundColor = theme.backgroundColor
        keyboardButtonFrame = nil
        calculateRows()
    }

    /// Update the accent key label and refresh its cell.
    /// Called by DictusKeyboardBridge after every keystroke to keep the accent key's
    /// displayed character in sync with context (accent after vowel, apostrophe otherwise).
    func updateAccentKeyLabel(_ label: String) {
        guard label != accentKeyLabel else { return }
        accentKeyLabel = label
        // Update the accent key cell directly without reloadItems.
        // reloadItems triggers a collection view layout pass which causes iOS to
        // recalculate the keyboard height — shrinking keys on top-row taps because
        // the popup overlay extends above bounds.
        for section in 0..<currentPage.count {
            for row in 0..<currentPage[section].count {
                if case .input(_, let alt) = currentPage[section][row].type, alt == "accent" {
                    let indexPath = IndexPath(row: row, section: section)
                    if let cell = collectionView.cellForItem(at: indexPath) as? KeyCell {
                        let key = KeyDefinition(type: .input(key: accentKeyLabel, alternate: nil))
                        cell.configure(page: statePage(for: key), key: key, theme: theme, traits: self.traitCollection,
                                       capInsets: capInsets(at: indexPath))
                    }
                    return
                }
            }
        }
    }

    /// What the return key draws for the focused field (#1023). Set by the bridge each time
    /// it reads the host's traits; every page's return cell is built from it.
    private(set) var returnKeyAppearance: ReturnKeyAppearance = .standard

    /// Redraws the return key for the field's `returnKeyType` and its off state.
    ///
    /// The cell is reconfigured in place, for the reason `updateAccentKeyLabel` gives:
    /// `reloadItems` runs a layout pass that makes iOS re-measure the keyboard height. And
    /// only on a change, because the bridge calls this after every keystroke.
    func updateReturnKey(_ appearance: ReturnKeyAppearance) {
        guard appearance != returnKeyAppearance else { return }
        returnKeyAppearance = appearance
        reconfigureReturnKey(appearance)
    }

    @objc private func accentDidChange() { reconfigureReturnKey(returnKeyAppearance) }

    private func reconfigureReturnKey(_ appearance: ReturnKeyAppearance) {
        for section in 0..<currentPage.count {
            for row in 0..<currentPage[section].count {
                let key = currentPage[section][row]
                guard case .returnkey = key.type else { continue }
                let indexPath = IndexPath(row: row, section: section)
                guard let cell = collectionView.cellForItem(at: indexPath) as? KeyCell else { continue }
                let isPressed = isPressed(indexPath)
                cell.configure(page: statePage(for: key), key: key, theme: theme, traits: traitCollection,
                               returnKey: appearance, capInsets: capInsets(at: indexPath),
                               tallReturn: tallReturn(at: indexPath))
                cell.keyView?.active = isPressed
            }
        }
    }

    func remove() {
        delegate = nil
        removeFromSuperview()
    }

    // MARK: - Overlay handling

    private(set) var overlays: [KeyType: KeyOverlayView] = [:]

    override var bounds: CGRect {
        didSet {
            // CRITICAL (#202): only rebuild when the geometry actually changed.
            // Auto Layout re-assigns bounds (same value) on every layout pass. The
            // unconditional update() -> reloadData() was harmless while nothing in a
            // display pass dirtied the parent's layout, but the globe key's overlay
            // button (frame/visibility updates during `willDisplay`) re-marks this view
            // for layout on each pass: bounds re-set -> update() -> reloadData() ->
            // willDisplay -> layout dirty -> bounds re-set... An infinite loop that
            // allocates cells until jetsam kills the extension (measured: ~2200
            // reloadData cycles, 75k cells, 1.8 GB before the kill). Guarding on a real
            // change breaks the cycle at its root.
            guard bounds != oldValue else { return }
            // Over Apple's floating iPad keyboard the view goes 820 → 0 → 320 pt wide, then
            // 0 → 320 again (#1367). There is nothing to lay out in a grid with no width: the
            // keys keep their last sizes until it has one.
            guard bounds.width > 0 else { return }
            update()
        }
    }

    /// The grid size the flow layout last asked a key's size for.
    private var sizedGrid: CGSize?

    /// Whether the keys on screen are not the ones this width needs: a change waits, or the rows
    /// or their sizes are from another width. The two sizes are checked apart, because a size can
    /// be asked for at the new width while the rows are still the old one's.
    private var gridIsStale: Bool {
        bounds.width > 0 && (hasPendingChange || builtGrid != bounds.size || sizedGrid != bounds.size)
    }

    /// Sizes the keys again when they were sized for another grid than the one shown (#1367).
    ///
    /// WHY: when the width comes back from 0, UIKit can keep the sizes it asked for while there
    /// was none, and it ignores a reload or an invalidation made in the same pass. So the check
    /// waits for the pass to end. It compares sizes rather than watch `bounds`, because setting
    /// `frame` does not go through `bounds.didSet`. On an ordinary pass the collection view has
    /// asked for this grid's sizes by then and nothing is reloaded, so it cannot loop (#202).
    override func layoutSubviews() {
        super.layoutSubviews()
        guard gridIsStale else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.gridIsStale else { return }
            // The rows with the sizes: they follow the width too on an iPad (#1354).
            self.calculateRows()
        }
    }

    private func ensureValidKeyView(at indexPath: IndexPath) -> Bool {
        guard collectionView.cellForItem(at: indexPath)?.subviews.first?.subviews.first?.subviews.first != nil else {
            return false
        }
        return true
    }

    private func applyOverlayConstraints(to overlay: KeyOverlayView, ghostKeyView: GhostKeyView) {
        guard let superview = superview else {
            return
        }

        overlay.heightAnchor
            .constraint(greaterThanOrEqualTo: ghostKeyView.heightAnchor)
            .enable(priority: .defaultHigh)

        overlay.widthAnchor.constraint(
            greaterThanOrEqualTo: ghostKeyView.widthAnchor,
            constant: theme.popupCornerRadius * 2)
            .enable(priority: .required)

        // REMOVED (#69): topAnchor constraint caused Auto Layout to shrink keyboard
        // keys when top-row popups extended above bounds. The overlay renders above
        // bounds safely because clipsToBounds = false on all ancestor views.

        let offset: CGFloat = 0.5
        overlay.bottomAnchor.constraint(equalTo: ghostKeyView.contentView.bottomAnchor, constant: offset)
            .enable(priority: .defaultHigh)

        overlay.centerXAnchor.constraint(equalTo: ghostKeyView.centerXAnchor)
            .enable(priority: .defaultHigh)

        overlay.leftAnchor.constraint(greaterThanOrEqualTo: ghostKeyView.leftAnchor)
            .enable(priority: .defaultHigh)
        overlay.leftAnchor
            .constraint(greaterThanOrEqualTo: superview.leftAnchor)
            .enable(priority: .required)

        overlay.rightAnchor.constraint(lessThanOrEqualTo: ghostKeyView.rightAnchor)
            .enable(priority: .defaultHigh)
        overlay.rightAnchor
            .constraint(lessThanOrEqualTo: superview.rightAnchor)
            .enable(priority: .required)
    }

    private func showOverlay(forKeyAtIndexPath indexPath: IndexPath) {
        guard let keyCell = collectionView.cellForItem(at: indexPath) as? KeyCell,
              let keyView = keyCell.keyView,
              ensureValidKeyView(at: indexPath) else {
            return
        }
        let key = currentPage[indexPath.section][indexPath.row]
        removeAllOverlays()

        if let anchor = padPopupAnchor(at: indexPath) {
            ghostKeyView = GhostKeyView(capFrame: anchor.ghostFrame)
        } else {
            ghostKeyView = GhostKeyView(keyView: keyView, in: self)
        }
        guard let ghostKeyView = ghostKeyView else {
            return
        }

        ghostKeyView.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(ghostKeyView)

        ghostKeyView.leftAnchor.constraint(equalTo: self.leftAnchor, constant: ghostKeyView.frame.minX).enable(priority: .required)
        ghostKeyView.topAnchor.constraint(equalTo: self.topAnchor, constant: ghostKeyView.frame.minY).enable(priority: .required)
        ghostKeyView.widthAnchor.constraint(equalToConstant: ghostKeyView.frame.width).enable(priority: .required)
        ghostKeyView.heightAnchor.constraint(equalToConstant: ghostKeyView.frame.height).enable(priority: .required)

        let overlay = KeyOverlayView(ghostKeyView: ghostKeyView, key: key, theme: theme)
        overlay.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(overlay)

        applyOverlayConstraints(to: overlay, ghostKeyView: ghostKeyView)
        overlays[key.type] = overlay

        overlay.clipsToBounds = false

        let keyLabelContainerView = UIView()
        keyLabelContainerView.backgroundColor = .clear
        keyLabelContainerView.translatesAutoresizingMaskIntoConstraints = false

        // Emoji key popup: show SF Symbol (monochrome) instead of colored emoji glyph.
        let isEmojiKey: Bool
        if case let .input(title, _) = key.type, title == "\u{1F600}" {
            isEmojiKey = true
        } else {
            isEmojiKey = false
        }

        let keyLabelHeight = longpressKeySize().height
        overlay.overlayContentView.addSubview(keyLabelContainerView)

        if isEmojiKey {
            let config = UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)
            let imageView = UIImageView(image: UIImage(systemName: "face.smiling", withConfiguration: config))
            imageView.tintColor = theme.textColor
            imageView.contentMode = .center
            imageView.translatesAutoresizingMaskIntoConstraints = false
            keyLabelContainerView.addSubview(imageView)
            imageView.centerXAnchor.constraint(equalTo: keyLabelContainerView.centerXAnchor).isActive = true
            imageView.centerYAnchor.constraint(equalTo: keyLabelContainerView.centerYAnchor).isActive = true
        } else {
            let keyLabel = UILabel(frame: .zero)
            keyLabel.clipsToBounds = false
            if case let .input(title, _) = key.type {
                keyLabel.text = title
            }
            keyLabel.textColor = theme.textColor
            switch page {
            case .normal:
                keyLabel.font = theme.popupLowerKeyFont
            default:
                keyLabel.font = theme.popupCapitalKeyFont
            }
            keyLabel.textAlignment = .center
            keyLabel.translatesAutoresizingMaskIntoConstraints = false
            keyLabelContainerView.addSubview(keyLabel)
            keyLabel.centerIn(superview: keyLabelContainerView)
        }

        keyLabelContainerView.heightAnchor.constraint(equalToConstant: keyLabelHeight).enable(priority: .required)
        keyLabelContainerView.fill(superview: overlay.overlayContentView)

        // NOTE: Do NOT call superview?.setNeedsLayout() here.
        // The overlay has its own constraints and will layout correctly.
        // Forcing the parent (kbInputView) to relayout causes the keyboard
        // height to expand on top-row key taps because the overlay extends
        // above bounds and iOS resolves the height constraint upward.
    }

    func removeOverlay(forKey key: KeyDefinition) {
        ghostKeyView?.removeFromSuperview()
        ghostKeyView = nil
        overlays[key.type]?.removeFromSuperview()
        overlays[key.type] = nil
    }

    func removeAllOverlays() {
        ghostKeyView?.removeFromSuperview()
        ghostKeyView = nil
        for overlay in overlays.values {
            overlay.removeFromSuperview()
        }
        overlays = [:]
    }

    // MARK: - LongPressOverlayDelegate

    func longpress(didCreateOverlayContentView contentView: UIView) {
        hapticFeedback.impactOccurred()

        if overlays.first?.value.overlayContentView == nil {
            if let activeKey = activeKey {
                showOverlay(forKeyAtIndexPath: activeKey.indexPath)
            }
        }

        guard let overlayContentView = self.overlays.first?.value.overlayContentView else {
            return
        }

        overlayContentView.subviews.forEach { $0.removeFromSuperview() }
        overlayContentView.addSubview(contentView)
        contentView.setContentCompressionResistancePriority(.required, for: .vertical)
        contentView.fill(superview: overlayContentView)

        if activeKey != nil,
            let rows = (self.longpressController as? LongPressOverlayController)?.rows {
            let count = rows.map(\.count).max() ?? 0
            let widthConstant = longpressKeySize().width * CGFloat(count) + theme.keyHorizontalMargin
            let heightConstant = longpressKeySize().height * CGFloat(rows.count)

            contentView.widthAnchor.constraint(equalToConstant: widthConstant).enable(priority: .required)
            contentView.heightAnchor.constraint(equalToConstant: heightConstant).enable(priority: .required)
        } else {
            let constant = longpressKeySize().height
            contentView.heightAnchor.constraint(equalToConstant: constant).enable(priority: .required)
        }
        contentView.layoutIfNeeded()
    }

    func longpressDidCancel() {
        let isPadAccentMenu = (longpressController as? LongPressOverlayController)?.isPadAccentMenu == true
        longpressController = nil
        currentlyLongpressedKey = nil
        collectionView.alpha = 1.0
        // Dictus (#1354): an iPhone-only app on a docked iPad draws the iPad's rows too, so a symbol
        // hold falls back on its key there as well. An accent hold still types nothing there.
        if let activeKey = activeKey, shouldUseiPadLayout || isPadAccentMenu || isPadSymbolHold(activeKey.key) {
            switch activeKey.key.type {
            case .spacebar(name: _):
                break
            default:
                lastTriggerPoint = nil
                delegate?.didTriggerKey(activeKey.key)
            }
        }
    }

    func longpress(didSelectKey key: KeyDefinition) {
        // A key picked in a popup was not tapped where it is drawn (#1011).
        lastTriggerPoint = nil
        delegate?.didTriggerKey(key)
        longpressController = nil
        currentlyLongpressedKey = nil
    }

    func longpressFrameOfReference() -> CGRect {
        return bounds
    }

    /// Visible-cap popup anchor on the docked iPad key plane (#1313), or nil on iPhone /
    /// floating / even-grid layouts so their existing overlay path stays untouched.
    private func padPopupAnchor(at indexPath: IndexPath) -> KeyPlaneGeometry.PopupAnchor? {
        guard isPadKeyPlane,
              let geometry = planeGeometry,
              let slots = planeSlots,
              indexPath.section < slots.count,
              indexPath.row < slots[indexPath.section].count else { return nil }
        return geometry.popupAnchor(
            for: slots[indexPath.section][indexPath.row],
            popupCornerRadius: theme.popupCornerRadius
        )
    }

    func longpressHeldKeyFrame() -> CGRect? {
        guard let indexPath = activeKey?.indexPath else { return nil }
        if let anchor = padPopupAnchor(at: indexPath) {
            return anchor.ghostFrame
        }
        return collectionView.layoutAttributesForItem(at: indexPath)?.frame
    }

    func longpressKeySize() -> CGSize {
        switch currentlyLongpressedKey?.type {
        case .returnkey(name: _):
            return CGSize(width: 50, height: 35)
        case .keyboardMode:
            return CGSize(width: 75, height: 53)
        default:
            break
        }

        var width = bounds.size.width / CGFloat(popupSizingRow?.count ?? 10)
        // A list too long for one row of key-wide options narrows them so the row still fits
        // the keyboard (#1042): see `AccentPopupFit`. Only a single-row popup is narrowed; a
        // popup that wraps (iPad) keeps its key-wide options.
        if let count = (longpressController as? LongPressOverlayController)?.longpressValues.count,
           count <= theme.popupLongpressKeysPerRow {
            width = CGFloat(AccentPopupFit.optionWidth(
                keyWidth: Double(width),
                // The bubble insets its options by its corner radius on each side (KeyOverlayView)
                // and cannot be wider than the keyboard.
                availableWidth: Double(bounds.size.width - theme.popupCornerRadius * 2),
                margin: Double(theme.keyHorizontalMargin),
                count: count
            ))
        }
        // Reduce height to 60% so first-row popups stay within keyboard bounds (#69).
        // On the docked iPad plane (#1313), derive option height from the visible keycap height
        // rather than the grid's average row height so row-1 accent popups match the visible cap.
        let height: CGFloat
        if let indexPath = activeKey?.indexPath, let anchor = padPopupAnchor(at: indexPath) {
            height = anchor.optionHeight
        } else if isPadKeyPlane, let geometry = planeGeometry {
            height = max(24.0, (geometry.keyHeight - theme.popupCornerRadius * 2) * 0.6)
        } else {
            height = max(24.0, ((bounds.size.height / CGFloat(currentPage.count)) - theme.popupCornerRadius * 2) * 0.6)
        }
        // The floor covers both popups, the single row and the wrapped one: neither may give its
        // flow layout a zero or negative width while the keyboard has none (#1367).
        return CGSize(
            width: max(EvenKeyGrid.minimumSide, width),
            height: height
        )
    }

    // MARK: - LongPressCursorMovementDelegate

    func longpress(movedCursor: Int) {
        delegate?.didMoveCursor(movedCursor)
    }

    func longpressTextContext() -> (before: String, after: String) {
        delegate?.trackpadTextContext() ?? ("", "")
    }

    // MARK: - UIGestureRecognizerDelegate

    /// The space bar's hold starts the trackpad after `TrackpadCursor.holdDelay` (Apple's
    /// 0.35 s), where the other keys keep UIKit's 0.5 s for their popups. Set here, before
    /// the recognizer sees the touch, and only for the first finger down: changing it while a
    /// press is being timed would retime that press. A touch that slides `holdSlop` (UIKit's
    /// `allowableMovement`) before then fails the hold, so it stays a tap and types its space.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer === longpressGestureRecognizer, longpressGestureRecognizer.numberOfTouches == 0 else { return true }
        swapRowsIfDue()
        var onSpace = false
        if let indexPath = collectionView.indexPathForItem(at: clampedPoint(touch.location(in: collectionView))),
           case .spacebar = currentPage[indexPath.section][indexPath.row].type {
            onSpace = true
        }
        longpressGestureRecognizer.minimumPressDuration = onSpace ? TrackpadCursor.holdDelay : Self.keyHoldDelay
        longpressGestureRecognizer.allowableMovement = TrackpadCursor.holdSlop
        spaceHoldTouch = onSpace ? touch : nil
        holdTouch = touch
        ignoresHold = false
        return true
    }

    /// UIKit's default hold, which the key popups have always used.
    private static let keyHoldDelay: TimeInterval = 0.5

    /// The keys typed on landing for fingers still down (#1089): each finger landing in the
    /// same touch event as another types the key pressed before it in that event
    /// (`handleTouches`), and no hold on that key opens a popup until its finger lifts.
    /// Always, with no switch since « Doigts simultanés » left the Experiments menu (Pierre,
    /// 2026-12-18).
    private var typedOnLanding = TypedOnLanding<UITouch, KeyType>()

    /// Dictus (#1387): the finger whose hold is being timed, the first one down. It opens the
    /// docked iPad's accent menu, and is the only one that moves it or picks from it.
    private weak var holdTouch: UITouch?

    /// The fingers that landed since the rows last docked or floated (#1394). One that was down
    /// before is out until it ends, whatever UIKit reports of it. By identifier, not to hold a
    /// finger that has ended; if UIKit uses its object again, that finger lands and is in.
    private var fingersInPlay: Set<ObjectIdentifier> = []

    private func inPlay(_ touches: Set<UITouch>) -> Set<UITouch> {
        touches.filter { fingersInPlay.contains(ObjectIdentifier($0)) }
    }

    /// The rows changed under the finger being timed (#1394): UIKit still reports its hold, which
    /// would open the menu of the key now there. Until the next first finger lands.
    private var ignoresHold = false

    private var isPadAccentMenuOpen: Bool {
        (longpressController as? LongPressOverlayController)?.isPadAccentMenu == true
    }

    /// Whether the docked iPad's accent menu is up for a finger still down, asked when another
    /// lands. UIKit reports the landings of an event before its lifts: a finger lifting in the
    /// same event types its accent here, before the new key. A menu left without its finger
    /// closes, or it would ignore every later touch.
    private func padAccentMenuIsHeld() -> Bool {
        guard isPadAccentMenuOpen else { return false }
        guard let finger = holdTouch, finger.phase != .cancelled else {
            closePadAccentMenu()
            return false
        }
        guard finger.phase == .ended else { return true }
        pickFromPadAccentMenu(lifting: finger)
        return false
    }

    /// Types what the docked iPad's accent menu has under `finger`, which held it, and closes it.
    private func pickFromPadAccentMenu(lifting finger: UITouch) {
        swipeTyping?.forget([finger])
        longpressController?.touchesEnded(finger.location(in: collectionView))
        removeAllOverlays()
        activeKey = nil
        holdTouch = nil
    }

    /// Closes the docked iPad's accent menu, if it is up, and types nothing.
    private func closePadAccentMenu() {
        guard isPadAccentMenuOpen else { return }
        longpressController = nil
        currentlyLongpressedKey = nil
        removeAllOverlays()
        activeKey = nil
    }

    // MARK: - Input handling

    struct KeyTriggerTiming {
        let time: TimeInterval
        let key: KeyDefinition

        static let doubleTapTime: TimeInterval = 0.4
    }

    var keyTriggerTiming: KeyTriggerTiming?
    var keyRepeatTimer: Timer?
    var dismissOverlayTimer: Timer?

    /// How long the key popup stays up after the finger lifts.
    ///
    /// The vendored giellakbd code scheduled 0.1 s here and gave no reason for it. Measured
    /// against Apple's keyboard on the same device, same host, same injected press, that put
    /// our bubble on screen 33% longer than theirs -- and the whole gap was on the dismissal
    /// side: our popup vanished 60-69 ms *after* the character was already in the field,
    /// where Apple's vanished in the same frame as the character (#507).
    ///
    /// 0.04 rather than 0: the tail we measured was 127-139 ms against a *scheduled* 100 ms,
    /// so the timer fire plus the layout and render pass costs ~30-40 ms on its own.
    /// Scheduling 40 lands the visible tail at ~70-80 ms, which is Apple's measured 67-74 ms.
    /// The target is to match the platform, not to beat it.
    ///
    /// WHY a timer at all, at 40 ms: its anti-flicker role during fast typing comes from its
    /// existence, not its length. `activeKey.willSet` below invalidates it when the next key
    /// goes down, and `showOverlay` calls `removeAllOverlays()` before drawing the new bubble,
    /// so the hand-off from one key to the next stays a single redraw at any interval.
    /// Removing the mechanism instead of shortening it would change that hand-off.
    private static let overlayDismissDelay: TimeInterval = 0.04

    /// Tracks how many times the key repeat timer has fired during the current hold.
    /// Used to switch from character-level to word-level deletion after threshold.
    private var deleteRepeatCount: Int = 0

    /// After this many character repeats, switch to word-level deletion.
    ///
    /// Apple switches on the 21st repeat tick, so 20 here (#419). At the 0.1 s
    /// character cadence that puts the switch 2.5 s after touch-down instead of the
    /// 1.5 s it used to take -- the "arrives too early" half of the complaint. The
    /// measurement cannot say whether Apple counts ticks or elapsed time, because its
    /// character cadence is fixed: 20 ticks and 2.0 s are the same moment.
    private static let wordModeThreshold = 20

    struct ActiveKey: Hashable {
        static func == (lhs: GiellaKeyboardView.ActiveKey, rhs: GiellaKeyboardView.ActiveKey) -> Bool {
            return lhs.key.type == rhs.key.type
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(key.type)
        }

        let key: KeyDefinition
        let indexPath: IndexPath
        /// Where the finger is, in the collection view, clamped as the hit test clamps it (#1011).
        var point: CGPoint = .zero
        /// The finger pressing the key: the only one that moves it or types it (#1089).
        let touch: UITouch
        /// The finger slid onto this key from another: its point says nothing about where
        /// the user aims, so Adaptive touch does not learn from it (#1014).
        var slid = false
        /// How far a flick down went on a two-symbol key (`TwoSymbolFlick`), 0 when it is none.
        /// Kept with the finger, not in the cell, which a reload replaces: the cell only shows it.
        var flick: CGFloat = 0

        /// This key as `PendingKey` sees it, whose rule says which finger may move or type it.
        var pending: PendingKey<UITouch, ActiveKey> { PendingKey(key: self, finger: touch) }
    }

    // MARK: - Spatial autocorrect (#1011)

    /// Where the key the delegate is being told about was touched, in the collection
    /// view's coordinates, clamped as the hit test clamps it. Set right before every
    /// `didTriggerKey`; nil for a key picked in a long-press popup. Only the spatial
    /// decoder reads it, through `DictusKeyboardBridge`.
    private(set) var lastTriggerPoint: CGPoint?
    /// Whether the finger slid onto that key from another (#1014).
    private(set) var lastTriggerSlid = false

    /// Keyed by the key plane too: the Duo switch (#1157) can change the plane at the same
    /// size, and the cells' frames with it.
    private var spatialKeysCache: SpatialKeysCache?

    private struct SpatialKeysCache {
        let size: CGSize
        let rows: Int
        let page: KeyboardPage
        let plane: KeyPlaneGeometry?
        let keys: SpatialDecoder.Keys
    }

    /// The letter keys of the letter page, where the collection view draws them: what the
    /// spatial decoder scores each tap against. Nil off the letter pages. The normal and
    /// shifted pages put every letter in the same cell, so one geometry serves both.
    func spatialKeys() -> SpatialDecoder.Keys? {
        guard shownPage == .normal || shownPage == .shifted || shownPage == .capslock else { return nil }
        let size = collectionView.bounds.size
        // The rows are part of the key: the number row (#331) moves every letter down. So is the
        // page: in a URL field the iPad's shifted page has a shorter space bar (#1354).
        if let cache = spatialKeysCache, cache.size == size, cache.rows == currentPage.count, cache.page == shownRowsPage,
           cache.plane == planeGeometry { return cache.keys }
        let keys: SpatialDecoder.Keys?
        if let splitPlane {
            // Split (#1190): the decoder scores against the joined page, where the key drawn
            // on both halves is one key, and reads each touch through `spatialPoint`.
            keys = Self.spatialKeys(of: joinedPage) { section, item in
                guard section < splitPlane.joined.count, item < splitPlane.joined[section].count else { return nil }
                return splitPlane.joined[section][item].hit
            }
        } else if isPadKeyPlane, let geometry = planeGeometry, let slots = planeSlots {
            // Docked iPad plane (#1309): use visible keycap centres (`cap`) and `rowPitch` so
            // extra top headroom in row 1's `hit` cell never skews spatial autocorrect, swipe,
            // or Adaptive touch toward row 2 while `hit` keeps handling touch routing.
            keys = geometry.spatialKeys(
                slots: slots,
                rows: currentPage.map { row in row.map(Self.spatialKeyItem) }
            )
        } else {
            keys = Self.spatialKeys(of: currentPage) { [collectionView] section, item in
                collectionView.layoutAttributesForItem(at: IndexPath(item: item, section: section))?.frame
            }
        }
        guard let keys else { return nil }
        spatialKeysCache = SpatialKeysCache(size: size, rows: currentPage.count, page: shownRowsPage, plane: planeGeometry, keys: keys)
        return keys
    }

    private static func spatialKeyItem(_ key: KeyDefinition) -> KeyPlaneGeometry.SpatialKeyItem {
        let kind: KeyPlaneGeometry.SpatialKeyKind
        switch key.type {
        case .spacebar:
            kind = .space
        // A two-symbol key's letter (« é 2 ») is read on its base letter (`SpatialDecoder.Keys.tap`).
        case .input(let character, let alternate) where alternate == nil:
            if character.count == 1, let letter = character.lowercased().first, letter.isLetter {
                kind = .letter(letter)
            } else {
                kind = .other
            }
        default:
            kind = .other
        }
        return KeyPlaneGeometry.SpatialKeyItem(kind: kind, units: key.size.width)
    }

    /// The letter keys of `rows` at the cells `frame` gives (section, item), as the spatial
    /// decoder scores them.
    private static func spatialKeys(of rows: [[KeyDefinition]], frame: (Int, Int) -> CGRect?) -> SpatialDecoder.Keys? {
        var centres: [Character: CGPoint] = [:]
        var pitch = CGSize.zero
        var bottom: CGFloat = 0
        var space: CGRect?
        for (section, row) in rows.enumerated() {
            for (item, key) in row.enumerated() {
                guard let frame = frame(section, item) else { continue }
                switch key.type {
                case .spacebar:
                    space = frame
                case .input(let character, let alternate) where alternate == nil:
                    guard character.count == 1, let letter = character.lowercased().first, letter.isLetter else { continue }
                    centres[letter] = CGPoint(x: frame.midX, y: frame.midY)
                    bottom = max(bottom, frame.midY)
                    if pitch == .zero, key.size.width > 0 {
                        pitch = CGSize(width: frame.width / key.size.width, height: frame.height)
                    }
                default:
                    continue
                }
            }
        }
        guard !centres.isEmpty, pitch.width > 0, pitch.height > 0 else { return nil }
        return SpatialDecoder.Keys(centres: centres, pitch: pitch, bottomRowY: bottom, space: space)
    }

    /// Where the key the delegate is being told about was touched, as the spatial decoder and
    /// Adaptive touch read it: `lastTriggerPoint`, on the joined page when the keyboard is
    /// split (#1190, `spatialPoint`).
    var spatialTriggerPoint: CGPoint? { lastTriggerPoint.map(spatialPoint) }

    /// `point` of the collection view as the spatial decoder and swipe typing read it: itself
    /// on the joined keyboard, its place on the joined page when split, so the key drawn on
    /// both halves is one key (`SplitKeyPlane.unsplit`, Hex's `KeyboardLayout.unsplitX`).
    func spatialPoint(_ point: CGPoint) -> CGPoint {
        splitPlane?.unsplit(point) ?? point
    }

    // MARK: - Key targets (#949)

    /// Set by the bridge only while key-target resizing acts (its Experiments switch, in a
    /// Debug or TestFlight build, for a language with a dictionary). Nil otherwise, which is
    /// every App Store build and every test build with the switch off: `hitIndexPath` is then
    /// `keyIndexPath(at:)` and nothing else.
    ///
    /// Order on a touch: a tap within 0.25 key of a keycap's centre types that key (inside
    /// the model); a finger that drifts after touch-down keeps its key through
    /// `KeyBorderCushion` (#1136), whichever way that key was chosen; the model decides the
    /// touch-down at a border between two letters, and a move that leaves the cushion.
    var keyTargetPicker: KeyTargetPicker? {
        didSet { keyTargetsCache.clear() }
    }

    /// Kept while the size, the page, its rows and the keycaps it was measured on stay the
    /// same: a key plane redrawn at the same size (the iPhone Duo switch, #1157) rebuilds it.
    private var keyTargetsCache = KeyTargetCache<KeyboardPage, KeyTargetPicker.Targets>()

    /// The letter keys of the letter page, at their keycap centres, in the units the bench's
    /// runs and the typing journal use (`recordJournalTap`). Nil off the letter pages, where
    /// the hit test stays today's.
    private func keyTargets() -> KeyTargetPicker.Targets? {
        guard shownPage == .normal || shownPage == .shifted || shownPage == .capslock else { return nil }
        let signature = KeyTargetCache<KeyboardPage, KeyTargetPicker.Targets>.Signature(
            size: collectionView.bounds.size, page: shownRowsPage, rows: currentPage.count,
            keycaps: planeSlots.map { rows in rows.map { row in row.map(\.cap) } }
        )
        return keyTargetsCache.value(for: signature, build: buildKeyTargets)
    }

    private func buildKeyTargets() -> KeyTargetPicker.Targets? {
        var targets: [KeyTarget] = []
        var paths: [IndexPath] = []
        for (section, row) in currentPage.enumerated() {
            for (item, key) in row.enumerated() {
                guard case .input(let label, let alternate) = key.type, KeyTarget.isLetter(label, alternate: alternate),
                      let letter = label.first else { continue }
                let indexPath = IndexPath(item: item, section: section)
                let units = max(key.size.width, 0.01)
                if let geometry = planeGeometry, let slots = planeSlots, section < slots.count, item < slots[section].count {
                    let cap = slots[section][item].cap
                    targets.append(KeyTarget(letter: letter, centre: CGPoint(x: cap.midX, y: cap.midY),
                                             unitWidth: (cap.width + geometry.keyGap) / units, rowHeight: geometry.rowPitch))
                } else if let frame = collectionView.layoutAttributesForItem(at: indexPath)?.frame,
                          frame.width > 0, frame.height > 0 {
                    targets.append(KeyTarget(letter: letter, centre: CGPoint(x: frame.midX, y: frame.midY),
                                             unitWidth: frame.width / units, rowHeight: frame.height))
                } else {
                    continue
                }
                paths.append(indexPath)
            }
        }
        guard !targets.isEmpty else { return nil }
        return KeyTargetPicker.Targets(targets: targets, paths: paths)
    }

    /// The key a touch at `point` (its own location in the collection view, not clamped)
    /// types: `keyIndexPath` at the clamped point, as always, and with key targets on, the
    /// model's choice from it for a letter or a gap. `newTouch` is false for a finger that
    /// moved, which reuses the word read when it went down.
    private func hitIndexPath(raw point: CGPoint, newTouch: Bool) -> IndexPath? {
        let plain = keyIndexPath(at: clampedPoint(point))
        guard let picker = keyTargetPicker, let targets = keyTargets() else { return plain }
        return picker.resolve(point, plain: plain, in: targets, newTouch: newTouch)
    }

    // MARK: - Swipe typing (#948)

    /// Swipe typing's touch side, set by the bridge only while it acts
    /// (`SwipeTypingText.availability` is `.on`). Nil otherwise, which is every install
    /// that never switched it on: each hook below is then `swipeTyping?.…`, which does
    /// nothing, and a drag stays a slide to another key.
    var swipeTyping: SwipeTypingController? {
        didSet {
            guard swipeTyping !== oldValue else { return }
            oldValue?.cancelAll()
            oldValue?.trail?.removeFromSuperview()
            guard let swipe = swipeTyping else { return }
            // Read against the keys as they are drawn now: the page, the number row and the
            // bounds all move them. Nil off the letter pages, where no swipe starts.
            swipe.keys = { [weak self] in self?.spatialKeys() }
            // Split (#1190): the decoder reads the stroke on the joined page.
            swipe.unsplit = { [weak self] point in self?.spatialPoint(point) ?? point }
            swipe.keyAt = { [weak self] point in self?.key(at: point) }
            if let trail = swipe.trail {
                // The collection view fills this view, so its coordinates are the trail's.
                trail.frame = bounds
                trail.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                addSubview(trail)
            }
        }
    }

    /// The key under `point` of the collection view, clamped as the hit test clamps it.
    private func key(at point: CGPoint) -> KeyDefinition? {
        collectionView.indexPathForItem(at: clampedPoint(point)).map { currentPage[$0.section][$0.row] }
    }

    /// A letter touch became a swipe: its key types nothing on lift and its popup goes.
    private func swipeDidBegin() {
        activeKey = nil
        removeAllOverlays()
    }

    var activeKey: ActiveKey? {
        willSet {
            dismissOverlayTimer?.invalidate()
            dismissOverlayTimer = nil

            if let activeKey = activeKey,
                let cell = collectionView.cellForItem(at: activeKey.indexPath) as? KeyCell,
                newValue?.indexPath != activeKey.indexPath {
                cell.keyView?.active = false
                pressTallReturn(from: activeKey.indexPath, false)
            }
            if newValue == nil, let activeKey = activeKey {
                endDeleteSwipe()
                dismissOverlayTimer = Timer.scheduledTimer(withTimeInterval: Self.overlayDismissDelay, repeats: false, block: { [weak self] _ in
                    self?.removeOverlay(forKey: activeKey.key)
                })
                stopKeyRepeat(reason: "touch")
            }

            if let key = newValue, key.key.type.supportsRepeatTrigger, keyRepeatTimer == nil {
                keyRepeatTimer = makeKeyRepeatTimer(timeInterval: GiellaKeyboardView.pauseBeforeRepeatTimeInterval)
            }
        }
        didSet {
            if let activeKey = activeKey,
                let cell = collectionView.cellForItem(at: activeKey.indexPath) as? KeyCell,
                activeKey.indexPath != oldValue?.indexPath {
                cell.keyView?.active = true
                pressTallReturn(from: activeKey.indexPath, true)
                if case .input = activeKey.key.type, !shouldUseiPadLayout {
                    showOverlay(forKeyAtIndexPath: activeKey.indexPath)
                }
            }
        }
    }

    /// Schedule the auto-repeat tick.
    ///
    /// WHY the block form rather than `target:selector:` (#390): a scheduled `Timer` is
    /// retained by its run loop AND retains its target, so the selector form kept this
    /// whole view alive after the controller had dropped it. A hold interrupted by a
    /// layout rebuild or by the keyboard being dismissed left a detached view ticking
    /// haptics forever. The sibling `dismissOverlayTimer` above already takes
    /// `[weak self]`; this now matches it.
    private func makeKeyRepeatTimer(timeInterval: TimeInterval) -> Timer {
        return Timer.scheduledTimer(withTimeInterval: timeInterval, repeats: true) { [weak self] timer in
            guard let self = self else {
                // Nothing left to stop this from the inside. The tick count went with
                // the view, so the line reports it as unknown rather than as zero.
                timer.invalidate()
                PersistentLog.log(.keyRepeatStopped(ticks: -1, reason: "viewDeallocated"))
                return
            }
            self.keyRepeatTimerDidTrigger()
        }
    }

    /// Invalidate the auto-repeat timer and close its log entry.
    ///
    /// Logs only a repeat that had actually engaged: every backspace *tap* schedules the
    /// same timer for its 0.5 s pause, and a line per keystroke would bury the signal in
    /// a 1 MB log whose reader is an agent (#255).
    private func stopKeyRepeat(reason: String) {
        keyRepeatTimer?.invalidate()
        keyRepeatTimer = nil
        if deleteRepeatCount > 0 {
            PersistentLog.log(.keyRepeatStopped(ticks: deleteRepeatCount, reason: reason))
        }
        deleteRepeatCount = 0
    }

    /// Stop any auto-repeat in flight, from outside the touch sequence.
    ///
    /// WHY this exists (#390): `activeKey` is cleared by `touchesEnded` and
    /// `touchesCancelled` and by nothing else, so a view torn down mid-hold kept a
    /// populated `activeKey` and a live timer. The controller calls this when it goes
    /// off screen and before it drops this view, and `willMove(toWindow:)` below calls
    /// it for every other path that detaches us.
    func cancelKeyRepeat(reason: String) {
        stopKeyRepeat(reason: reason)
        // A swipe torn down with the view types nothing (#948).
        swipeTyping?.cancelAll()
        typedOnLanding.removeAll()
        closePadAccentMenu()
        holdTouch = nil
        // Clearing the active key is what `touchesCancelled` does, and it is what stops
        // the tick's own `activeKey != nil` guard from letting a stale hold resume if
        // anything reschedules. `stopKeyRepeat` already ran, so the `willSet` below
        // finds no timer and logs nothing a second time.
        activeKey = nil
    }

    // MARK: - Delete swipe (#609)

    /// The finger that went down on backspace. It stays on backspace for its whole touch:
    /// slid left it deletes word by word, and it never moves on to the key under it, so a
    /// slide that wanders over a letter does not type it on lift.
    private var deleteSwipeTouch: UITouch?

    private func beginDeleteSwipe(_ touch: UITouch, atX x: CGFloat) {
        // Held whatever the setting: with "Effacer en glissant" off the delegate starts no
        // slide, so the moves delete nothing and never stop the repeat, but the finger still
        // stays on backspace. Released to the key handling below, as before #1047, a slide
        // onto a letter retargets the active key and types that letter on lift, which
        // Apple's keyboard never does (#1066, seen in the simulator).
        deleteSwipeTouch = touch
        // One word per letter key's width, as in Hex: every iPhone layout has ten letters on its
        // top row, edge to edge. The iPad's top row holds delete too, so its width comes from
        // the key plane (#1354).
        var step = collectionView.bounds.width / 10
        if isPadKeyPlane, let geometry = planeGeometry, let letter = planeSlots?.first?.dropFirst().first?.cap {
            // The second key is a letter or a digit on every page: the first is tab on the 11" (#1355).
            step = letter.width + geometry.keyGap
        }
        delegate?.deleteSwipeBegan(atX: x, step: step)
    }

    /// Feeds the backspace finger's move to the slide. True when the touch is the slide's.
    private func moveDeleteSwipe(_ touches: Set<UITouch>) -> Bool {
        guard let swipeTouch = deleteSwipeTouch else { return false }
        if let touch = touches.first(where: { $0 === swipeTouch }),
           delegate?.deleteSwipeMoved(toX: touch.location(in: collectionView).x) == true {
            // The slide owns delete now: no repeat tick may race it.
            stopKeyRepeat(reason: "deleteSwipe")
        }
        return true
    }

    /// Called whenever the active key is cleared, which every end of a touch does (#390).
    private func endDeleteSwipe() {
        guard deleteSwipeTouch != nil else { return }
        deleteSwipeTouch = nil
        delegate?.deleteSwipeEnded()
    }

    /// Leaving the window is the one teardown signal this view gets on every path that
    /// drops it: a layout rebuild, the controller deallocating, the keyboard being
    /// dismissed mid-hold. None of them delivers a touch event (#390).
    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            cancelKeyRepeat(reason: "windowDetached")
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent?) {
        swapRowsIfDue()
        fingersInPlay.formUnion(touches.map(ObjectIdentifier.init))
        // « Trackpad : un seul doigt » (#950): a finger landing while the trackpad is on is
        // ignored altogether, its haptic included.
        if longpressController is LongPressCursorMovementController { return }
        // Dictus (#1387): so is a finger landing while another holds the iPad's accent menu.
        if padAccentMenuIsHeld() { return }

        // Fire haptic on touchDown for ALL keys (not just triggersOnTouchDown).
        // The delegate's didTriggerKey() may fire on touchUp for input keys,
        // but the user should FEEL the tap immediately on finger contact.
        // The matching click is played in handleTouches below, as soon as the touch
        // resolves to a key — it needs the key to pick a category, the haptic does not (#286).
        hapticFeedback.prepare()
        HapticFeedback.keyTapped()

        if let longpressController = self.longpressController, let touch = touches.first {
            longpressController.touchesBegan(touch.location(in: collectionView))
            return
        }

        // A swipe under way types its word before this key's letter (#948), or its key when
        // it was a tap that slid.
        if let tap = swipeTyping?.touchWillBegin() {
            lastTriggerPoint = tap.point
            delegate?.didTriggerKey(tap.key)
        }

        if let active = activeKey {
            typePending(active)
            activeKey = nil
        }

        handleTouches(touches)
    }

    /// Types `active`, the pending key, if it is typed on lift: its finger lifted, or another
    /// finger landed. Both ways read the flick, so a two-symbol key flicked down types its upper
    /// symbol when the next finger lands first too (#1354).
    private func typePending(_ active: ActiveKey) {
        guard active.key.type.triggersOnTouchUp else { return }
        if active.flick > 0.5 {
            // A swiped key is not read from where it was touched (#1011).
            lastTriggerPoint = nil
            delegate?.didSwipeKey(active.key)
        } else {
            lastTriggerPoint = active.point
            lastTriggerSlid = active.slid
            delegate?.didTriggerKey(active.key)
        }
    }

    /// Play `key`'s click, if it has one. Silent keys (spacer, caps) play nothing.
    private func playSound(for key: KeyDefinition) {
        guard KeySound.category(for: key) != nil else { return }
        KeySound.play()
    }

    private func handleTouches(_ touches: Set<UITouch>) {
        for touch in touches {
            // #1089: a finger landing in the same event as an earlier one of this loop replaced
            // that finger's key untyped. Now the earlier key is typed first, as
            // when the fingers land a frame apart (`touchesBegan`), and before this finger's key
            // is read: typing a letter can turn the shifted page back to lower case.
            if let earlier = activeKey,
               earlier.pending.isTyped(byLandingOf: touch) {
                typePending(earlier)
                if earlier.key.type.triggersOnTouchUp {
                    typedOnLanding.record(earlier.key.type, typedFor: earlier.touch)
                }
                // Its letter is in: the finger may no longer become a swipe, as the fingers
                // already down when a finger lands a frame later (`touchWillBegin`).
                swipeTyping?.forget([earlier.touch])
                activeKey = nil
            }
            let touchPoint = clampedPoint(touch.location(in: collectionView))
            if let indexPath = hitIndexPath(raw: touch.location(in: collectionView), newTouch: true) {
                let key = currentPage[indexPath.section][indexPath.row]
                #if DEBUG
                recordJournalTap(touch, key: key, at: indexPath)
                #endif

                // Click on finger contact, in step with the haptic fired above (#286).
                // This is the only point where a touch resolves to a key, so it is also
                // the only place the click is emitted — the bridge handlers no longer
                // play one, which is what keeps touchDown keys from clicking twice.
                // Placed before the double-tap branch below: that branch returns early,
                // and a double-tapped shift must still click exactly once.
                playSound(for: key)

                if key.type.supportsDoubleTap {
                    let timeInterval = Date.timeIntervalSinceReferenceDate
                    if let keyTriggerTiming = keyTriggerTiming {
                        if max(0.0, timeInterval - keyTriggerTiming.time) < KeyTriggerTiming.doubleTapTime {
                            if let delegate = delegate {
                                delegate.didTriggerDoubleTap(forKey: key)
                                self.keyTriggerTiming = nil
                                return
                            }
                        }
                    }
                    keyTriggerTiming = KeyTriggerTiming(time: timeInterval, key: key)
                } else {
                    // A key between two taps on shift makes them two single taps (#1355).
                    keyTriggerTiming = nil
                }

                if !key.type.isInputKey {
                    removeAllOverlays()
                }

                if key.type.triggersOnTouchDown {
                    if let delegate = delegate {
                        lastTriggerPoint = touchPoint
                        lastTriggerSlid = false
                        delegate.didTriggerKey(key)
                    }
                }

                let isSymbolsKey = key.type == .symbols || key.type == .shiftSymbols
                let shouldSetActiveKey = (key.type.triggersOnTouchUp ||
                                         key.type.supportsRepeatTrigger ||
                                         key.type.triggersOnTouchDown) && !isSymbolsKey

                if shouldSetActiveKey {
                    activeKey = ActiveKey(key: key, indexPath: indexPath, point: touchPoint, touch: touch)
                }
                // A letter's touch may become a swipe (#948); any other key's never does.
                swipeTyping?.began(touch, at: touchPoint, key: key)
                if case .backspace = key.type {
                    beginDeleteSwipe(touch, atX: touchPoint.x)
                }
            }
        }
    }

    #if DEBUG
    /// The language and layout this grid was built for. The view is rebuilt when
    /// either changes, so it is read once, at the first recorded tap.
    private lazy var journalKeyboard = "\(SupportedLanguage.active.rawValue)-\(LayoutType.active.rawValue)"

    /// Records the tap in the typing journal (#1001): the key, and where the finger
    /// landed from its centre in key units, the unit of tools/keyboard-bench runs.
    /// The point is the touch's own, before `clampedPoint`, so a replay that clamps
    /// it again resolves the same key.
    private func recordJournalTap(_ touch: UITouch, key: KeyDefinition, at indexPath: IndexPath) {
        guard TypingJournal.isRecording,
              let frame = collectionView.layoutAttributesForItem(at: indexPath)?.frame,
              frame.width > 0, frame.height > 0 else { return }
        let point = touch.location(in: collectionView)
        var centre = CGPoint(x: frame.midX, y: frame.midY)
        var unitWidth = frame.width / max(key.size.width, 0.01)
        var rowHeight = frame.height
        // On Apple's key plane an outer key's target runs to the screen edge and row 1's up
        // to the toolbar, so the offsets are taken from the keycap and the row pitch, as the
        // bench's runs are.
        if let geometry = planeGeometry, let slots = planeSlots, indexPath.section < slots.count,
           indexPath.row < slots[indexPath.section].count {
            let cap = slots[indexPath.section][indexPath.row].cap
            centre = CGPoint(x: cap.midX, y: cap.midY)
            unitWidth = (cap.width + geometry.keyGap) / max(key.size.width, 0.01)
            rowHeight = geometry.rowPitch
        }
        TypingJournal.tap(
            Self.journalName(of: key.type),
            dx: Double((point.x - centre.x) / unitWidth),
            dy: Double((point.y - centre.y) / rowHeight),
            time: touch.timestamp,
            keyboard: journalKeyboard
        )
    }

    /// A key as the journal and the bench's run files name it.
    private static func journalName(of type: KeyType) -> String {
        switch type {
        case .input(let key, let alternate): return alternate == "accent" ? "accent" : key.lowercased()
        case .spacebar: return "space"
        case .backspace: return "backspace"
        case .shift, .caps: return "shift"
        case .returnkey: return "return"
        case .symbols: return "123"
        case .shiftSymbols: return "#+="
        case .keyboard: return "globe"
        case .comma: return ","
        case .fullStop: return "."
        default: return "other"
        }
    }
    #endif

    /// The key a touch at `point` (already clamped) types: the cell under it, except at the
    /// border between the AZERTY apostrophe key and Return, where a tap low on the apostrophe
    /// after « c », « l », « qu »... is the apostrophe's (`ApostropheReturnBorder`, #1080).
    /// The touch's first point and its moves both go through here, so a finger that wobbles
    /// keeps the key it went down on.
    ///
    /// Only while the adaptive key shows an apostrophe: the bridge types what the key shows
    /// (`handleAdaptiveAccentKey` reads the same last-typed characters as its label), and those
    /// are not reset by a cursor move. After « e », a cursor moved behind « c » still has the
    /// key showing « é », and a border tap there would replace the « c »; it stays Return.
    private func keyIndexPath(at point: CGPoint) -> IndexPath? {
        guard let indexPath = collectionView.indexPathForItem(at: point) else { return nil }
        guard case .returnkey = currentPage[indexPath.section][indexPath.row].type, indexPath.section > 0,
              accentKeyLabel == "'",
              let row = currentPage[indexPath.section - 1].firstIndex(where: { key in
                  if case .input(_, let alternate) = key.type { return alternate == "accent" }
                  return false
              }) else { return indexPath }
        let apostrophePath = IndexPath(row: row, section: indexPath.section - 1)
        guard let apostrophe = collectionView.layoutAttributesForItem(at: apostrophePath)?.frame,
              let returnKey = collectionView.layoutAttributesForItem(at: indexPath)?.frame else { return indexPath }
        let rowPitch = planeSlots != nil ? (planeGeometry?.rowPitch ?? returnKey.height) : returnKey.height
        let takesApostrophe = ApostropheReturnBorder.takesApostrophe(
            point, apostrophe: apostrophe, returnKey: returnKey, rowPitch: rowPitch,
            textBeforeCursor: { delegate?.trackpadTextContext().before ?? "" }
        )
        return takesApostrophe ? apostrophePath : indexPath
    }

    /// Clamp a touch point into the collection view's content area.
    ///
    /// WHY: `indexPathForItem(at:)` returns nil if the point is even 1pt outside any
    /// cell's frame. Edge keys (a, q, p, m) have their outer edge flush with the screen,
    /// but the user's finger center can land slightly outside. Clamping the point inward
    /// by a small margin ensures `indexPathForItem` finds the intended edge cell.
    ///
    /// This approach is simpler and more reliable than iterating visibleCells, because
    /// it uses the same layout engine that `indexPathForItem` uses internally.
    private func clampedPoint(_ point: CGPoint) -> CGPoint {
        let margin: CGFloat = 4.0
        return CGPoint(
            x: min(max(point.x, margin), collectionView.bounds.width - margin),
            y: min(max(point.y, margin), collectionView.bounds.height - margin)
        )
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        var touches = inPlay(touches)
        if touches.isEmpty { return }
        if let trackpad = longpressController as? LongPressCursorMovementController {
            trackpad.touchesMoved(touches, with: event, in: collectionView)
            return
        }
        if isPadAccentMenuOpen {
            // Only the finger holding the menu moves it (#1387).
            if let finger = holdTouch, touches.contains(finger) {
                longpressController?.touchesMoved(finger.location(in: collectionView))
            }
            return
        }
        if let longpressController = self.longpressController, let touch = touches.first {
            longpressController.touchesMoved(touch.location(in: collectionView))
            return
        }
        if moveDeleteSwipe(touches) { return }

        // A letter touch that went a key's pitch is a swipe (#948): it moves the trail, not
        // the keys. What it does not own goes on below as before.
        if let swipe = swipeTyping {
            touches = swipe.moved(touches, with: event, in: collectionView, onBegin: swipeDidBegin)
            if touches.isEmpty { return }
        }

        // Only the finger pressing the pending key moves it. Another finger's tremor, such
        // as the first thumb's while the second is down, used to move it under that finger,
        // whose lift then typed its letter a second time (#1089).
        let ownTouch = activeKey?.pending.ownFinger(among: touches)

        if let active = activeKey, KeyView.isSwipeKey(active.key.type), let touch = ownTouch {
            // Dictus (#1354): only a flick down keeps the key. giellakbd kept it on any move, so
            // a slide sideways never reached the next key; that one goes on below, as on any
            // other key. A finger that slid here from another key is correcting, not flicking.
            // Without a width every point is clamped to the left edge, so the finger's place says
            // nothing: the flick stays as it was.
            guard collectionView.bounds.width > 0 else { return }
            let flick = active.slid ? nil : TwoSymbolFlick.progress(
                from: active.point, to: clampedPoint(touch.location(in: collectionView)))
            if active.flick != flick ?? 0 { activeKey?.flick = flick ?? 0 }
            (collectionView.cellForItem(at: active.indexPath) as? KeyCell)?.keyView?.percentageAlternative = flick ?? 0
            if flick != nil { return }
        }

        if let active = activeKey, let touch = ownTouch {
            let movePoint = clampedPoint(touch.location(in: collectionView))
            // A finger that drifts a few points past its key's border, as a light tap does
            // while it lifts, still means that key, as on Apple's keyboard (#1089).
            if let frame = collectionView.layoutAttributesForItem(at: active.indexPath)?.frame,
               KeyBorderCushion.holds(frame, at: movePoint) {
                return
            }
            // Past the cushion, the key under the finger is read as at touch-down (#949: with
            // key targets on, the model's pick, from the word read when the finger went down).
            let keyUnder = hitIndexPath(raw: touch.location(in: collectionView), newTouch: false).map { indexPath in
                ActiveKey(key: currentPage[indexPath.section][indexPath.row], indexPath: indexPath, point: movePoint, touch: touch,
                          slid: active.slid || active.indexPath != indexPath)
            }
            activeKey = active.pending.moved(touch, onto: keyUnder)?.key
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with _: UIEvent?) {
        let touches = inPlay(touches)
        if touches.isEmpty { return }
        fingersInPlay.subtract(touches.map(ObjectIdentifier.init))
        // Dictus (#1387): the finger holding the iPad's accent menu is still down.
        if isPadAccentMenuOpen, let finger = holdTouch, !touches.contains(finger) {
            typedOnLanding.lifted(touches)
            return
        }
        cancelPress()
    }

    /// Forgets the fingers down and what they press: they type nothing more.
    private func cancelPress() {
        closePadAccentMenu()
        holdTouch = nil
        typedOnLanding.removeAll()
        swipeTyping?.cancelAll()
        (longpressController as? LongPressCursorMovementController)?.cancel()
        longpressController = nil
        currentlyLongpressedKey = nil
        activeKey = nil
    }

    override func touchesEnded(_ touches: Set<UITouch>, with _: UIEvent?) {
        var touches = inPlay(touches)
        if touches.isEmpty { return }
        fingersInPlay.subtract(touches.map(ObjectIdentifier.init))
        typedOnLanding.lifted(touches)
        // Another finger lifting leaves the trackpad on (#950).
        if let trackpad = longpressController as? LongPressCursorMovementController,
           !trackpad.ends(lifting: touches, in: collectionView) { return }
        if isPadAccentMenuOpen {
            // Another finger lifting leaves the menu as it is (#1387).
            swipeTyping?.forget(touches)
            if let finger = holdTouch, touches.contains(finger) { pickFromPadAccentMenu(lifting: finger) }
            return
        }
        if let finger = holdTouch, touches.contains(finger) { holdTouch = nil }
        if let longpressController = self.longpressController, let touch = touches.first {
            swipeTyping?.forget(touches)
            longpressController.touchesEnded(touch.location(in: collectionView))
            removeAllOverlays()
            activeKey = nil
            return
        }

        // The swipe's finger lifted: its word goes in (#948). A tap that slid types its key.
        if let swipe = swipeTyping {
            for touch in touches where swipe.owns(touch) {
                touches.remove(touch)
                if let tap = swipe.ended(touch, in: collectionView) {
                    lastTriggerPoint = tap.point
                    delegate?.didTriggerKey(tap.key)
                }
            }
            if touches.isEmpty { return }
            swipe.forget(touches)
        }

        // Only the finger pressing the pending key types it. Another finger lifting, such as
        // the first thumb after the second landed and typed its key, leaves it pending (#1089).
        guard let active = activeKey, active.pending.isTyped(byLifting: touches) else { return }

        typePending(active)
        activeKey = nil
    }

    private func showKeyboardModeOverlay(_ longpressGestureRecognizer: UILongPressGestureRecognizer, key: KeyDefinition) {
        let longpressValues = keyboardModeDefinitions()
        let longpressController = LongPressOverlayController(key: key, page: shownPage, theme: theme, longpressValues: longpressValues)
        longpressController.delegate = self

        self.longpressController = longpressController
        longpressController.touchesBegan(
            longpressGestureRecognizer.location(in: collectionView))
    }

    private func keyboardModeDefinitions() -> [KeyDefinition] {
        if shouldUseiPadLayout {
            return [
                KeyDefinition(type: .sideKeyboardLeft),
                KeyDefinition(type: .normalKeyboard),
                KeyDefinition(type: .sideKeyboardRight),
                KeyDefinition(type: .splitKeyboard)
            ]
        } else {
            return [
                KeyDefinition(type: .sideKeyboardLeft),
                KeyDefinition(type: .normalKeyboard),
                KeyDefinition(type: .sideKeyboardRight)
            ]
        }
    }

    @objc func touchesFoundLongpress(_ longpressGestureRecognizer: UILongPressGestureRecognizer) {
        if ignoresHold { return }
        // A swipe that slows on a key is still a swipe: no accent popup under it (#948).
        if swipeTyping?.isSwiping == true { return }
        let longpressPoint = clampedPoint(longpressGestureRecognizer.location(in: collectionView))
        if let indexPath = padAccentHoldIndexPath(at: longpressPoint) ?? collectionView.indexPathForItem(at: longpressPoint),
            longpressController == nil {
            let key = currentPage[indexPath.section][indexPath.row]
            // A key typed when another finger landed, its finger still down, holds nothing:
            // its popup's lift would type it again (#1089).
            guard typedOnLanding.allowsHold(on: key.type) else { return }
            currentlyLongpressedKey = key
            switch key.type {
            case let .input(string, _) where padAccentMenu(for: string, row: indexPath.section) != nil:
                // Another finger landing typed this one's letter and took `activeKey`: a menu now
                // would type it a second time.
                guard longpressGestureRecognizer.state == .began,
                      let finger = holdTouch, activeKey?.pending.finger == finger,
                      let menu = padAccentMenu(for: string, row: indexPath.section), !menu.rows.isEmpty else { break }
                if activeKey?.indexPath != indexPath {
                    activeKey = ActiveKey(key: key, indexPath: indexPath, point: longpressPoint, touch: finger)
                }
                let longpressController = LongPressOverlayController(
                    key: key, page: shownPage, theme: theme, padMenu: menu, dropToLetter: padDropToLetter)
                longpressController.delegate = self
                self.longpressController = longpressController
                longpressController.touchesBegan(finger.location(in: collectionView))
            case let .input(string, alternate):
                // The 13" iPad's « - _ » key is flicked: only the plain « - » holds « · » (#1355).
                guard alternate == nil || padSymbolHolds(for: string) == nil,
                    let longpressValues = longpressKeys(for: string),
                    longpressGestureRecognizer.state == .began else {
                        break
                }
                let longpressController = LongPressOverlayController(
                    key: key,
                    page: shownPage,
                    theme: theme,
                    longpressValues: longpressValues,
                    // Dictus (#1354): the iPad's popup opens above the finger's reach, so without
                    // this a hold and lift on « - » typed « - » again.
                    restingOption: padSymbolHolds(for: string)?.first.map { KeyDefinition(type: .input(key: $0, alternate: nil)) })
                longpressController.delegate = self

                self.longpressController = longpressController
                let location = longpressGestureRecognizer.location(in: collectionView)
                longpressController.touchesBegan(location)
            case .keyboardMode:
                // Dictus (#934): this is the hide-keyboard key. giellakbd held it to offer
                // split / floating / side modes, none of which a third-party keyboard can
                // apply, so the hold opens nothing and the key acts on release like a tap.
                break

            case .spacebar:
                if longpressGestureRecognizer.state == .began {
                    let trackpad = LongPressCursorMovementController(touch: spaceHoldTouch, keyboardWidth: bounds.width)
                    trackpad.delegate = self
                    self.longpressController = trackpad
                    // The space bar is a trackpad now, not a pressed key: it types nothing on
                    // lift, and it goes blank with the others.
                    activeKey = nil
                    // The keys go blank, as Apple's do; `longpressDidCancel` brings them back.
                    trackpad.showBlankKeys(over: collectionView)
                    collectionView.alpha = 0
                    // The trackpad starts where the finger is now.
                    trackpad.touchesBegan(longpressGestureRecognizer.location(in: collectionView))
                }
            case .backspace:
                break
            case .returnkey(name: _):
                if longpressGestureRecognizer.state == .began {
                    showKeyboardModeOverlay(longpressGestureRecognizer, key: key)
                }
            default:
                delegate?.didTriggerHoldKey(key)
            }
        }
    }

    func keyRepeatTimerDidTrigger() {
        guard let activeKey = activeKey, activeKey.key.type.supportsRepeatTrigger else { return }

        deleteRepeatCount += 1
        if deleteRepeatCount == 1 {
            // The hold outlasted the 0.5 s pause, so this is where the repeat begins.
            PersistentLog.log(.keyRepeatStarted)
        }

        // Word-level deletion after threshold, character-level before it.
        let wordMode = deleteRepeatCount > Self.wordModeThreshold
        let outcome = delegate?.didTriggerRepeat(activeKey.key, wordMode: wordMode) ?? .unavailable

        switch outcome {
        case .deleted:
            #if DEBUG
            if case .backspace = activeKey.key.type { TypingJournal.repeatDelete() }
            #endif
            // The feedback follows the deletion, not the tick (#390). Both used to fire
            // unconditionally, which is what produced "haptics in a chain while nothing
            // is deleted". Still exactly one haptic and one click per deletion, as #286
            // left it -- each repeat tick used to click from inside the bridge's delete
            // handlers, and emitting it here is what keeps that count right now they are
            // silent.
            HapticFeedback.keyTapped()
            playSound(for: activeKey.key)

        case .nothingToDelete:
            // A hold that has eaten the whole field used to keep ticking for as long as
            // the finger stayed down -- measured at 73 further ticks over 7.4 s, each
            // one a haptic and a click for a deletion that deleted nothing (#419).
            // Apple stops instead, so this stops. A caret parked at the start of a field
            // that still holds text lands here too (#431). The finger is still down, so
            // `activeKey` stays as it is and the touch that ends the hold clears it.
            stopKeyRepeat(reason: "nothingToDelete")
            return

        case .unavailable:
            // No document to delete into. Silent, and left running: the teardown paths
            // added in #390 are what stop this one, and they carry their own log reason.
            break
        }

        increaseKeyRepeatRateIfNeeded()
    }

    private func increaseKeyRepeatRateIfNeeded() {
        guard let timer = keyRepeatTimer else { return }

        // Stage 1 -> Stage 2: After initial pause (0.5s), switch to character repeat (0.1s)
        if timer.timeInterval == GiellaKeyboardView.pauseBeforeRepeatTimeInterval {
            keyRepeatTimer?.invalidate()
            keyRepeatTimer = makeKeyRepeatTimer(timeInterval: GiellaKeyboardView.keyRepeatTimeInterval)
        }
        // Stage 2 -> Stage 3: word mode has just started, so slow down to its cadence.
        // This branch used to rebuild the timer at the interval it already had, making
        // it a no-op that left word deletion running at ten a second (#419). Apple's
        // first word deletion also lands on the normal character tick and only the
        // ones after it are spaced, which is why the change happens here, after the
        // tick, rather than on the threshold itself.
        else if deleteRepeatCount == Self.wordModeThreshold + 1 && timer.timeInterval == GiellaKeyboardView.keyRepeatTimeInterval {
            keyRepeatTimer?.invalidate()
            keyRepeatTimer = makeKeyRepeatTimer(timeInterval: GiellaKeyboardView.wordModeRepeatTimeInterval)
        }
    }

    /// The iPad's screen. A `var` for `KeyGridWidthTests` only, which tests every size on one simulator.
    static var padScreenSize: () -> CGSize? = { DeviceContext.current.padScreenSize }

    private var padSize: PadKeyboardSize {
        Self.padScreenSize().map(PadKeyboardSize.forScreen) ?? .mini
    }

    private var padDropToLetter: Double {
        guard let screen = Self.padScreenSize(),
              case .docked(_, let orientation)? = PadKeyboardPose.resolve(screen: screen, keyboardWidth: bounds.width)
        else { return PadAccentMenu.dropToLetter(padSize, .portrait) }
        return PadAccentMenu.dropToLetter(padSize, orientation)
    }

    /// Dictus (#1387): the docked iPad's accents open in Apple's places. An iPhone-only app keeps
    /// the iPhone's menu: Apple's was not measured there.
    private var usesPadAccentMenus: Bool {
        drawsPadRows && traitCollection.userInterfaceIdiom == .pad
    }

    /// The key whose accents a hold at `point` opens on a docked iPad (#1387). A touch near the edge
    /// of a key can be given to its neighbor, the likelier letter (`KeyTargetPicker`). A finger on a key
    /// as drawn still opens that key's menu, as on Apple's; between two keys, the key the touch was
    /// given to is held, or its popup would list the other one's accents. Nil elsewhere.
    private func padAccentHoldIndexPath(at point: CGPoint) -> IndexPath? {
        guard usesPadAccentMenus, let active = activeKey, active.pending.finger == holdTouch,
              let under = collectionView.indexPathForItem(at: point),
              let drawn = padPopupAnchor(at: under)?.ghostFrame, !drawn.contains(point) else { return nil }
        return active.indexPath
    }

    /// Nil off the docked iPad and for a key without a measured menu, which keeps its own (`longpressKeys`).
    private func padAccentMenu(for key: String, row: Int) -> PadAccentMenu? {
        guard usesPadAccentMenus, let language = SupportedLanguage(rawValue: definition.locale) else { return nil }
        let keysDrawn = currentPage.joined().compactMap { drawn -> String? in
            guard case let .input(character, _) = drawn.type else { return nil }
            return character
        }
        // Over the first row of keys there is only the toolbar's height.
        return PadAccentMenu.menu(
            for: key, language: language, size: padSize, keysDrawn: Set(keysDrawn), rowsThatFit: row == 0 ? 2 : 3)
    }

    /// Dictus (#1354): the docked iPad's rows hold a symbol the iPhone's have a key for.
    private func padSymbolHolds(for key: String) -> [String]? {
        guard drawsPadRows else { return nil }
        return PadKeyRows.symbolHolds(key, size: padSize, onSymbolPage: shownPage == .symbols1 || shownPage == .symbols2)
    }

    private func isPadSymbolHold(_ key: KeyDefinition) -> Bool {
        guard case let .input(symbol, _) = key.type else { return false }
        return padSymbolHolds(for: symbol) != nil
    }

    private func longpressKeys(for key: String) -> [KeyDefinition]? {
        // Case-insensitive lookup: AccentedCharacters.mappings(for:layout:) uses lowercase keys,
        // but on shifted/capslock pages the key string is uppercase ("E" not "e").
        let longpressKeys = (self.definition.longPress[key.lowercased()] ?? padSymbolHolds(for: key))?
        .compactMap({
            KeyDefinition(type: .input(key: $0, alternate: nil))
        })

        guard var keys = longpressKeys else {
            return nil
        }

        // Apply case transformation for shifted/capslock pages
        // so that long-pressing "E" shows uppercase accents (E, E, E, E)
        // AccentedCharacters.shifted rather than uppercased(): Unicode's full case mapping
        // turns ß into the two characters "SS", which this popup drew as one key and
        // inserted as two letters (#322), and the dotless ı into the key's own I (#1042).
        // The candidate is inserted verbatim by the bridge, so the transformation has to
        // be one character in, one character out.
        if shownPage == .shifted || shownPage == .capslock {
            keys = keys.map { keyDef in
                if case let .input(char, alt) = keyDef.type {
                    return KeyDefinition(type: .input(key: AccentedCharacters.shifted(char), alternate: alt))
                }
                return keyDef
            }
        }

        if shouldUseiPadLayout == false {
            let originalKey = KeyDefinition(type: .input(key: key, alternate: nil))
            if keys.contains(where: { (keyDefinition) -> Bool in
                keyDefinition.type == originalKey.type
            }) {
                // Already contains this key. Do nothing.
            } else {
                keys = [originalKey] + keys
            }
        }

        return keys
    }

    // MARK: - CollectionView

    private var rowNumberOfUnits: [CGFloat]!

    /// Cached once per process: the hardware model never changes at runtime. A `var` for
    /// `KeyGridWidthTests` only, which draws an iPad's rows on the iPhone CI runs it on.
    static var deviceCapabilities = DeviceCapabilities.current()

    /// Apple's key plane for the current page and bounds (`KeyPlaneGeometry`), or nil where
    /// the table does not apply and the even grid below stays: a floating iPad keyboard (K5),
    /// the digit row's five rows (#331), or a grid too short for Apple's rows.
    ///
    /// WHY here and not in the height: the grid's height is the declared keyboard height
    /// (`KeyboardHeightProvider`, #166), which this does not touch (K3 owns iPad heights). Only
    /// where the keys sit inside it changes, so the keyboard is exactly as tall as before.
    private var planeSlots: [[KeyPlaneSlot]]?
    /// The table entry `planeSlots` was laid out from.
    private var planeGeometry: KeyPlaneGeometry?
    /// True only while `planeSlots` comes from `KeyPlaneGeometry.forPadKeyboard` (#1309).
    private var isPadKeyPlane = false

    private func keyPlaneSlots() -> [[KeyPlaneSlot]]? {
        guard bounds.width > 0, bounds.height > 0 else {
            planeGeometry = nil
            isPadKeyPlane = false
            return nil
        }
        let device = DeviceContext.current
        let geometry: KeyPlaneGeometry
        let isPadPlane: Bool
        if device.isPhone, !shouldUseiPadLayout {
            geometry = keyPlaneGeometry(device)
            isPadPlane = false
        } else if let padGeometry = KeyPlaneGeometry.forPadKeyboard(
            device: Self.deviceCapabilities,
            screen: KeyboardSceneOrientation.screenSize(seen: window?.windowScene?.screen.bounds.size),
            keyboardWidth: bounds.width
        ) {
            geometry = padGeometry
            isPadPlane = true
        } else {
            planeGeometry = nil
            isPadKeyPlane = false
            return nil
        }
        let slots = geometry.layout(
            rows: currentPage.map { row in row.map { $0.size.width } },
            width: bounds.width,
            height: bounds.height,
            indentsShortRows: isPadPlane
        )
        planeGeometry = slots != nil ? geometry : nil
        isPadKeyPlane = slots != nil && isPadPlane
        return slots
    }

    /// Apple's key plane for this device and screen, before it is laid out.
    private func keyPlaneGeometry(_ device: DeviceContext) -> KeyPlaneGeometry {
        // The Duo switch (#1157, Debug builds only, off by default): off, the plane comes
        // from `UIScreen.main` as it always did; on, from the screen this view's window is on,
        // or, outside a window, the last screen a window gave (the height path's memory, so
        // both follow one posture after a rotation, #1162).
        let duoLayout = KeyboardFeatureSettings.isDuoKeyPlaneEffective()
        return KeyPlaneGeometry.forKeyboard(
            mainScreen: UIScreen.main.bounds.size,
            sceneScreen: duoLayout ? KeyboardSceneOrientation.screenSize(seen: window?.windowScene?.screen.bounds.size) : nil,
            orientation: device.isLandscape ? .landscape : .portrait,
            isFoldable: device.isFoldable,
            duoLayout: duoLayout
        )
    }

    // MARK: - iPhone Duo split keyboard (#1190)

    /// The split page's geometry while the keyboard is split, nil otherwise: every device but
    /// the iPhone Duo, and the Duo unless it is open upright with « Séparé » chosen in the ☰
    /// panel (`DuoSplitKeyboard.applies`).
    private var splitPlane: SplitKeyPlane?
    /// The page before it is split: `currentPage` itself when the keyboard is joined.
    private var joinedPage: [[KeyDefinition]] = []

    /// Decides the split for `joined`, the page about to be drawn, from the same inputs as the
    /// key plane. Any device but a foldable iPhone stops at `isFoldable` and reads nothing.
    ///
    /// Returns the split rows, item for item with `splitPlane.rows`: each half's keys, the key
    /// across the middle on both halves, the space bar cut in two, and a spacer between the
    /// halves that types nothing. Nil when the keyboard is joined.
    private func updateSplit(_ joined: [[KeyDefinition]]) -> [[KeyDefinition]]? {
        splitPlane = nil
        let device = DeviceContext.current
        guard device.isFoldable, device.isPhone, !shouldUseiPadLayout, bounds.width > 0, bounds.height > 0 else { return nil }
        guard DuoSplitKeyboard.applies(
            isFoldable: device.isFoldable,
            selected: KeyboardFeatureSettings.forKeyboard().duoSplitSelected,
            screen: KeyboardSceneOrientation.screenSize(seen: window?.windowScene?.screen.bounds.size)
        ) else { return nil }
        guard let plane = SplitKeyPlane(
            rows: joined.map { row in row.map(Self.splitKey) },
            width: bounds.width, height: bounds.height, base: keyPlaneGeometry(device)
        ) else { return nil }
        let rows = plane.rows.enumerated().map { section, items in
            items.map { item -> KeyDefinition in
                guard let source = item.source else {
                    return KeyDefinition(type: .spacer, size: CGSize(width: item.units, height: 1))
                }
                let key = joined[section][source]
                var type = key.type
                // A space bar cut at the middle: only the wider piece keeps its label, which the
                // narrower one (a single unit with the globe row) cannot hold.
                if case .spacebar = type, items.contains(where: { $0.source == source && $0.units > item.units }) {
                    type = .spacebar(name: "")
                }
                return KeyDefinition(type: type, size: CGSize(width: item.units, height: key.size.height))
            }
        }
        splitPlane = plane
        return rows
    }

    /// A key of the joined page as the split sees it.
    private static func splitKey(_ key: KeyDefinition) -> SplitKeyPlane.Key {
        let kind: SplitKeyPlane.Kind
        switch key.type {
        case .input: kind = .character
        case .spacebar: kind = .space
        case .spacer: kind = .spacer
        default: kind = .other
        }
        return SplitKeyPlane.Key(units: key.size.width, kind: kind)
    }

    /// Where the keycap sits inside its cell (the touch target), or nil for the theme's even
    /// margins.
    private func capInsets(at indexPath: IndexPath) -> UIEdgeInsets? {
        guard let slots = planeSlots, indexPath.section < slots.count,
              indexPath.row < slots[indexPath.section].count else { return nil }
        let slot = slots[indexPath.section][indexPath.row]
        // The tall return's keycap goes on over the row below its own (#1355).
        var capBottom = slot.cap.maxY
        if let paths = tallReturnPaths, indexPath == paths.upper {
            capBottom = slots[paths.lower.section][paths.lower.row].cap.maxY
        }
        return UIEdgeInsets(
            top: slot.cap.minY - slot.hit.minY,
            left: slot.cap.minX - slot.hit.minX,
            bottom: slot.hit.maxY - capBottom,
            right: slot.hit.maxX - slot.cap.maxX
        )
    }

    // MARK: - The 13" iPad's tall return key (#1355)

    /// The two return keys of a page that ends rows 2 and 3 with one (`PadKeyRows`), or nil.
    private var tallReturnPaths: (upper: IndexPath, lower: IndexPath)? {
        guard isPadKeyPlane else { return nil }
        let rows = currentPage
        let ends = rows.indices.filter { if case .returnkey = rows[$0].last?.type { return true } else { return false } }
        guard ends.count == 2, ends[1] == ends[0] + 1 else { return nil }
        return (IndexPath(row: rows[ends[0]].count - 1, section: ends[0]),
                IndexPath(row: rows[ends[1]].count - 1, section: ends[1]))
    }

    private func tallReturn(at indexPath: IndexPath) -> TallReturnPart? {
        guard case .returnkey = currentPage[indexPath.section][indexPath.row].type,
              let paths = tallReturnPaths, let slots = planeSlots else { return nil }
        if indexPath == paths.lower { return .lower }
        return .upper(TallReturnShape(upper: slots[paths.upper.section][paths.upper.row],
                                      lower: slots[paths.lower.section][paths.lower.row]))
    }

    /// Whether the key at `indexPath` is drawn pressed. The tall return is, whichever of its
    /// two rows the finger is on.
    private func isPressed(_ indexPath: IndexPath) -> Bool {
        guard let active = activeKey?.indexPath else { return false }
        if active == indexPath { return true }
        guard let paths = tallReturnPaths else { return false }
        return active == paths.lower && indexPath == paths.upper
    }

    /// The lower half draws nothing, so a press on it shows on the upper one.
    private func pressTallReturn(from indexPath: IndexPath, _ pressed: Bool) {
        guard let paths = tallReturnPaths, indexPath == paths.lower else { return }
        (collectionView.cellForItem(at: paths.upper) as? KeyCell)?.keyView?.active = pressed
    }

    /// VoiceOver's touch on the tall return's lower half finds the upper element, which stands for
    /// the whole key: a frame that goes past its own cell is not enough, as the search stops at
    /// the lower cell. Before iOS 18 only a swipe from key to key, or the upper half, reaches it.
    @available(iOS 18.0, *)
    override func accessibilityHitTest(_ point: CGPoint, event: UIEvent?) -> Any? {
        if let paths = tallReturnPaths,
           collectionView.indexPathForItem(at: convert(point, to: collectionView)) == paths.lower,
           let key = (collectionView.cellForItem(at: paths.upper) as? KeyCell)?.keyView {
            return key
        }
        return super.accessibilityHitTest(point, event: event)
    }

    /// A finger is landing and the rows of another width are still up, `layoutSubviews` having left
    /// them for the next turn: the swap would take this finger for one from before it (#1394).
    private func swapRowsIfDue() {
        guard bounds.width > 0,
              PadKeyRows.areUsed(device: Self.deviceCapabilities, keyboardWidth: bounds.width) != drawsPadRows else { return }
        calculateRows()
        // The key under the finger is read from the new grid.
        layoutIfNeeded()
    }

    private func calculateRows() {
        // Without a width the grid stays as it is on screen (`currentPage`).
        guard bounds.width > 0 || builtGrid == nil else {
            hasPendingChange = true
            return
        }
        if hasPendingChange {
            // The new rows may have the count, page and size the old keys were cached under.
            hasPendingChange = false
            spatialKeysCache = nil
            keyTargetsCache.clear()
        }
        builtGrid = bounds.size
        let willDrawPadRows = PadKeyRows.areUsed(device: Self.deviceCapabilities, keyboardWidth: bounds.width)
        if willDrawPadRows != drawsPadRows {
            // The keyboard docks or floats (#1394): a key held now, its place in the rows and its
            // point are the old rows', and mean another key in the new ones.
            cancelPress()
            // Its timer is gone if the key was lifted just before.
            removeAllOverlays()
            ignoresHold = true
            fingersInPlay = []
        }
        drawsPadRows = willDrawPadRows
        shownPage = page
        shownRowsPage = drawnPage
        joinedPage = keyDefinitionsForPage(shownRowsPage)
        currentPage = updateSplit(joinedPage) ?? joinedPage
        var mutableWidths = [CGFloat]()

        for row in currentPage {
            let numberOfUnits = row.reduce(0.0) { (sum, key) -> CGFloat in
                sum + key.size.width
            }
            mutableWidths.append(numberOfUnits)
        }

        rowNumberOfUnits = mutableWidths
        if let splitPlane {
            planeGeometry = splitPlane.geometry
            planeSlots = splitPlane.slots
            isPadKeyPlane = false
        } else {
            planeSlots = keyPlaneSlots()
        }

        collectionView.reloadData()
        cancelFlickOffItsKey()
    }

    /// A flick whose key is no longer in its place, after a change of page, types nothing: the
    /// symbol it was bringing down is not the one drawn there now.
    private func cancelFlickOffItsKey() {
        guard let active = activeKey, active.flick > 0 else { return }
        let (section, item) = (active.indexPath.section, active.indexPath.item)
        if section < currentPage.count, item < currentPage[section].count,
           currentPage[section][item].type == active.key.type { return }
        activeKey = nil
    }

    func numberOfSections(in _: UICollectionView) -> Int {
        return currentPage.count
    }

    func collectionView(_: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return currentPage[section].count
    }

    func collectionView(_ collectionView: UICollectionView,
                        willDisplay cell: UICollectionViewCell,
                        forItemAt indexPath: IndexPath) {
        let key = currentPage[indexPath.section][indexPath.row]

        if key.type == .keyboard {
            keyboardButtonFrame = cell.frame
        }

        if let keyCell = cell as? KeyCell {
            keyCell.keyView?.active = isPressed(indexPath)
            if let activeKey, activeKey.indexPath == indexPath {
                keyCell.keyView?.percentageAlternative = activeKey.flick
            }
        }
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: reuseIdentifier,
                                                            for: indexPath) as? KeyCell else {
            fatalError("Unable to cast to KeyCell")
        }
        var key = currentPage[indexPath.section][indexPath.row]

        // For the adaptive accent key, substitute the display label with the current
        // dynamic value (accent after vowel, apostrophe otherwise). Pass nil for
        // alternate so the sentinel "accent" is NOT rendered as a visible label.
        // The original key in currentPage still has alternate: "accent" for identification.
        if case .input(_, let alt) = key.type, alt == "accent" {
            key = KeyDefinition(type: .input(key: accentKeyLabel, alternate: nil))
        }

        cell.configure(page: statePage(for: key), key: key, theme: theme, traits: self.traitCollection,
                       returnKey: returnKeyAppearance, capInsets: capInsets(at: indexPath),
                       tallReturn: tallReturn(at: indexPath))

        if let swipeKeyView = cell.keyView, swipeKeyView.isSwipeKey {
            swipeKeyView.percentageAlternative = 0.0
        }

        return cell
    }

    func collectionView(_: UICollectionView, layout _: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        sizedGrid = bounds.size
        if let slots = planeSlots, indexPath.section < slots.count, indexPath.row < slots[indexPath.section].count {
            let row = slots[indexPath.section]
            let hit = row[indexPath.row].hit
            // The targets tile the full width; a hundredth of a point off the last one keeps
            // rounding from pushing it onto a line of its own in the flow layout.
            let width = indexPath.row == row.count - 1 ? hit.width - 0.01 : hit.width
            return CGSize(width: width, height: hit.height)
        }

        let key = currentPage[indexPath.section][indexPath.row]

        // Never negative, whatever width the grid has when it is asked (#1367).
        return EvenKeyGrid.cellSize(
            units: key.size.width, rowUnits: rowNumberOfUnits[indexPath.section],
            rowCount: currentPage.count, in: bounds.size
        )
    }

    func collectionView(_: UICollectionView, layout _: UICollectionViewLayout,
                        minimumInteritemSpacingForSectionAt _: Int) -> CGFloat {
        return 0
    }

    func collectionView(_: UICollectionView, layout _: UICollectionViewLayout, minimumLineSpacingForSectionAt _: Int) -> CGFloat {
        return 0
    }

    final class KeyCell: UICollectionViewCell {
        var keyView: KeyView?

        override init(frame: CGRect) {
            super.init(frame: frame)

            contentView.clipsToBounds = false
            contentView.translatesAutoresizingMaskIntoConstraints = false
            contentView.fill(superview: self)
        }

        func configure(page: KeyboardPage, key: KeyDefinition, theme: Theme, traits: UITraitCollection,
                       returnKey: ReturnKeyAppearance = .standard, capInsets: UIEdgeInsets? = nil,
                       tallReturn: TallReturnPart? = nil) {
            contentView.subviews.forEach { view in
                view.removeFromSuperview()
            }
            keyView = nil

            if case .spacer = key.type {
                let emptyview = UIView(frame: .zero)
                emptyview.translatesAutoresizingMaskIntoConstraints = false
                emptyview.backgroundColor = .clear
                contentView.addSubview(emptyview)
                emptyview.fill(superview: contentView)
            } else {
                let keyView = KeyView(
                    page: page, key: key, theme: theme, traits: traits,
                    returnKey: returnKey, capInsets: capInsets, tallReturn: tallReturn
                )
                if let accessibilityLabel = key.accessibilityLabel(for: page) {
                    keyView.isAccessibilityElement = true
                    keyView.accessibilityLabel = accessibilityLabel
                    // Caps lock is on: the page that fills the glyph (`KeyView`) says so (#1355).
                    if key.type == .caps, page == .capslock {
                        keyView.accessibilityTraits.insert(.selected)
                    }
                } else if case .returnkey = key.type, tallReturn != .lower {
                    // The key's name for its type, since the glyph has no words (#1023).
                    keyView.isAccessibilityElement = true
                    keyView.accessibilityLabel = returnKey.style.label(in: KeyView.labelLanguage)
                    keyView.accessibilityTraits = returnKey.isEnabled ? .keyboardKey : [.keyboardKey, .notEnabled]
                }
                keyView.translatesAutoresizingMaskIntoConstraints = false
                contentView.addSubview(keyView)
                keyView.fill(superview: contentView)
                self.keyView = keyView
            }
        }

        required init?(coder _: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }
}

private extension Array where Element == KeyDefinition {
    /// True for the digit row the number-row setting prepends to a letter page (#331).
    ///
    /// Ten plain input keys, every one of them a digit. No letter page has a row of its own
    /// that answers this, so the test cannot mistake one — see `popupSizingRow`, its only
    /// caller. `KeyType.isDigit` is the shared atom: `KeyView` asks the same question of a
    /// single key when it picks that key's font (#336).
    var isDigitRow: Bool {
        !isEmpty && allSatisfy { $0.type.isDigit }
    }
}

// GhostKeyView: used to remember the position of a key that was tapped on the keyboard
// Needed because the collectionView forgets the position of keys after they've been tapped,
// and the overlay view needs this to be accurately drawn
final class GhostKeyView: UIView {
    let contentView: UIView

    init(keyView: KeyView, in parentView: UIView) {
        let translatedFrame = keyView.convert(keyView.frame, to: parentView)
        contentView = UIView(frame: keyView.contentView.convert(keyView.contentView.frame, to: parentView))

        contentView.translatesAutoresizingMaskIntoConstraints = false

        super.init(frame: translatedFrame)

        self.addSubview(contentView)

        contentView.centerXAnchor.constraint(equalTo: self.centerXAnchor).enable(priority: .required)
        contentView.centerYAnchor.constraint(equalTo: self.centerYAnchor).enable(priority: .required)
        contentView.widthAnchor.constraint(equalToConstant: contentView.frame.width).enable(priority: .required)
        contentView.heightAnchor.constraint(equalToConstant: contentView.frame.height).enable(priority: .required)

        isUserInteractionEnabled = false
    }

    /// Initializes a ghost anchored directly to an explicit visible keycap frame in keyboard
    /// coordinates (docked iPad key plane, #1313), so a tall row-1 hit cell never vertically
    /// recenters the cap or inflates popup sizing.
    init(capFrame: CGRect) {
        contentView = UIView(frame: CGRect(origin: .zero, size: capFrame.size))
        contentView.translatesAutoresizingMaskIntoConstraints = false

        super.init(frame: capFrame)

        self.addSubview(contentView)

        contentView.centerXAnchor.constraint(equalTo: self.centerXAnchor).enable(priority: .required)
        contentView.centerYAnchor.constraint(equalTo: self.centerYAnchor).enable(priority: .required)
        contentView.widthAnchor.constraint(equalToConstant: capFrame.width).enable(priority: .required)
        contentView.heightAnchor.constraint(equalToConstant: capFrame.height).enable(priority: .required)

        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
