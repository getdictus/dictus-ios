// DictusKeyboard/Vendored/Controllers/LongPressController.swift
// Vendored from giellakbd-ios Keyboard/Controllers/LongPressController.swift
// Stripped: Bundle.top reference replaced with Bundle.main for image loading

import UIKit
import DictusCore
#if DEBUG
import os
#endif

protocol LongPressOverlayDelegate: AnyObject {
    func longpress(didCreateOverlayContentView contentView: UIView)
    func longpressDidCancel()
    func longpress(didSelectKey key: KeyDefinition)

    func longpressFrameOfReference() -> CGRect
    func longpressKeySize() -> CGSize
    /// The held key's frame, in the coordinates the popup's touches arrive in, or nil when
    /// no key is held.
    func longpressHeldKeyFrame() -> CGRect?
}

protocol LongPressCursorMovementDelegate: AnyObject {
    /// Move the host's cursor `movedCursor` UTF-16 units, as `adjustTextPosition` counts.
    func longpress(movedCursor: Int)
    func longpressDidCancel()
    /// The text the host shares around its cursor, read now (it lags the moves).
    func longpressTextContext() -> (before: String, after: String)
}

protocol LongPressBehaviorProvider {
    func touchesBegan(_ point: CGPoint)
    func touchesMoved(_ point: CGPoint)
    func touchesEnded(_ point: CGPoint)
}

/// The space-bar trackpad (#950): held, the space bar moves the cursor through the text in
/// two dimensions, at the text's own scale, faster the faster the finger, as Apple's does.
///
/// The approach is Hex's (https://github.com/anomalyco/hex, PRs #2219 and #2233, MIT
/// License, Copyright (c) 2026 Christopher Langton): the text the host shares is laid out the
/// way a field most likely shows it, and the finger drags a point through that layout. The
/// math lives in DictusCore (`TrackpadCursor`), where it is unit-tested; this class only feeds
/// it the finger and moves the host's cursor by what it answers.
///
/// What changed from the giellakbd controller this replaces: 12 pt per character whatever
/// the text, an acceleration that never engaged (its baseline reset after every move, so
/// the ×3 it promised stayed near ×1.2), horizontal only, a 60 Hz cap that dropped moves, an
/// 8 pt dead zone after the hold, and a selection tick per move.
final class LongPressCursorMovementController: NSObject, LongPressBehaviorProvider {
    public weak var delegate: LongPressCursorMovementDelegate?

    /// The finger that held the space bar. Other fingers on the keys are ignored while the
    /// trackpad is on: they type nothing (Apple's starts a selection there, which a keyboard
    /// cannot make), and lifting one does not end the trackpad.
    private weak var touch: UITouch?

    /// The « Trackpad : vitesse d'Apple » Experiments switch as it acts (#1279,
    /// `KeyboardFeatureSettings.isTrackpadApplePaceEffective`), read at each appearance like
    /// `RetroactiveChoice.isOn`. `.hex` moves exactly as before the switch existed. Main thread
    /// only.
    static var pace: TrackpadCursor.Pace = KeyboardFeatureSettings.Defaults.trackpadApplePace ? .apple : .hex

    /// The pace this trackpad goes at: the switch as it was when the trackpad started, so a
    /// flip never changes a gesture under way.
    let pace: TrackpadCursor.Pace

    /// The finger this trackpad follows, set when it starts (#950, `TrackpadFinger`): only
    /// that finger moves the cursor or ends the trackpad. Always, with no switch since
    /// « Trackpad : un seul doigt » left the Experiments menu (Pierre, 2026-12-18).
    private var finger: TrackpadFinger<ObjectIdentifier>?

    private let wrapWidth: CGFloat
    private var gesture: TrackpadCursor.Gesture?

    /// The keycaps without their labels, over the keys while the trackpad is on.
    private var blankKeys: UIView?

    /// The look a moment after each move, for what the host shows by then (see `refresh`).
    private var refreshes: [DispatchWorkItem] = []

    /// - Parameters:
    ///   - touch: the finger holding the space bar, when the view knows it.
    ///   - keyboardWidth: the keyboard's width, which the host's lines are guessed from.
    init(touch: UITouch?, keyboardWidth: CGFloat) {
        self.touch = touch
        pace = Self.pace
        wrapWidth = TrackpadCursor.wrapWidth(forWidth: keyboardWidth)
    }

    /// The trackpad starts where the finger is: travel before the hold doesn't count. Called
    /// again for every other finger that lands while it is on, which it ignores.
    public func touchesBegan(_ point: CGPoint) {
        guard gesture == nil, let delegate else { return }
        let context = delegate.longpressTextContext()
        let font = Self.font()
        let state = TrackpadCursor.State(
            before: context.before,
            after: context.after,
            wrapWidth: wrapWidth,
            lineHeight: font.lineHeight,
            width: Self.width
        )
        let start = touch?.timestamp ?? CACurrentMediaTime()
        gesture = TrackpadCursor.Gesture(state: state, at: point, time: start, pace: pace)
        #if DEBUG
        traceStart = start
        #endif
        finger = TrackpadFinger(owner: touch.map(ObjectIdentifier.init), at: point)
    }

    /// Fallback for a caller that has only a point: the time is now.
    public func touchesMoved(_ point: CGPoint) {
        move(to: point, at: CACurrentMediaTime())
        #if DEBUG
        emitTrace(times: [])
        #endif
    }

    /// The trackpad finger's moves among `touches`, each coalesced sample at its own time,
    /// so the speed reads the finger as the screen sampled it (120 Hz on ProMotion).
    func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?, in view: UIView) {
        guard let own = followedTouch(in: touches, in: view) else { return }
        let samples = event?.coalescedTouches(for: own) ?? [own]
        for sample in samples {
            move(to: sample.location(in: view), at: sample.timestamp)
        }
        #if DEBUG
        emitTrace(times: traceMoves.isEmpty ? [] : samples.map(\.timestamp))
        #endif
    }

    /// Whether the trackpad's own finger is among `touches`. A view that never told the
    /// trackpad which finger it is gets the first one, as before.
    func owns(_ touches: Set<UITouch>) -> Bool {
        ownTouch(in: touches) != nil
    }

    /// Whether `touches` lifting ends the trackpad: only the trackpad's own finger, even when
    /// UIKit names it with another touch (`TrackpadFinger.isLifted(by:at:)`); `owns(_:)`
    /// before the trackpad has started.
    func ends(lifting touches: Set<UITouch>, in view: UIView) -> Bool {
        guard var finger else { return owns(touches) }
        defer { self.finger = finger }
        return touches.contains { finger.isLifted(by: ObjectIdentifier($0), at: $0.location(in: view)) }
    }

    /// The finger lifts: the cursor goes where the point is, among the rows known.
    public func touchesEnded(_ point: CGPoint) {
        if var gesture {
            let offset = gesture.lift(at: CACurrentMediaTime())
            self.gesture = gesture
            if offset != 0 { delegate?.longpress(movedCursor: offset) }
            #if DEBUG
            if Self.tracing { Self.traceQueue.async { Self.trace.debug("trackpad lift offset=\(offset, privacy: .public)") } }
            #endif
        }
        finish()
    }

    /// The system took the touch away (a system gesture, a call): stop where the cursor is.
    func cancel() {
        finish()
    }

    /// Lays blank keycaps over `collectionView`'s keys: Apple's keys lose their labels while
    /// the trackpad is on, and each keycap sits 60% of the way to the backdrop (Hex, from
    /// Apple's 242,242,247 on 226,227,232 in light and 54 on 32 in dark). The view hides the
    /// keys themselves; these stand in for them until the trackpad ends.
    func showBlankKeys(over collectionView: UICollectionView) {
        guard blankKeys == nil, let container = collectionView.superview else { return }
        let overlay = UIView(frame: collectionView.frame)
        overlay.isUserInteractionEnabled = false
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        for cell in collectionView.visibleCells {
            guard let cap = Self.keycap(in: cell),
                  let color = cap.backgroundColor,
                  color.cgColor.alpha > 0 else { continue }
            let blank = UIView(frame: cap.convert(cap.bounds, to: collectionView))
            blank.backgroundColor = color.withAlphaComponent(color.cgColor.alpha * 0.4)
            blank.layer.cornerRadius = cap.layer.cornerRadius
            blank.layer.cornerCurve = cap.layer.cornerCurve
            overlay.addSubview(blank)
        }
        container.insertSubview(overlay, aboveSubview: collectionView)
        blankKeys = overlay
    }

    // MARK: - Private

    private func ownTouch(in touches: Set<UITouch>) -> UITouch? {
        guard let touch else { return touches.first }
        return touches.contains(touch) ? touch : nil
    }

    /// The trackpad's own finger among `touches`: never another finger,
    /// even when the view does not know which one is the trackpad's (`TrackpadFinger`).
    private func followedTouch(in touches: Set<UITouch>, in view: UIView) -> UITouch? {
        guard var finger else { return nil }
        defer { self.finger = finger }
        return touches.first { finger.follows(ObjectIdentifier($0), at: $0.location(in: view)) }
    }

    private func move(to point: CGPoint, at time: TimeInterval) {
        guard var gesture, let delegate else { return }
        #if DEBUG
        let from = gesture.path.last
        #endif
        let offset = gesture.move(to: point, at: time, context: delegate.longpressTextContext, width: Self.width)
        self.gesture = gesture
        if offset != 0 { delegate.longpress(movedCursor: offset) }
        #if DEBUG
        // After the cursor moved, and only when someone collects the trace: numbers only,
        // formatted after the batch, off the main thread (`emitTrace`).
        if Self.tracing, let from {
            traceMoves.append(TraceMove(
                pace: gesture.pace, time: time, dt: time - from.time,
                dx: point.x - from.point.x, dy: point.y - from.point.y, path: gesture.path.count,
                speed: gesture.lastSpeed, gainX: gesture.lastGain, gainY: gesture.lastVerticalGain, offset: offset
            ))
        }
        #endif
        scheduleRefresh()
    }

    #if DEBUG
    // MARK: Trace (#1279, Debug builds only)

    /// The trackpad's moves as the keyboard sees them, for comparing its speed with the
    /// finger's: `log stream --level debug --predicate 'category == "trackpad"'`. Times in
    /// milliseconds from the trackpad's start; no text, only numbers. Each event's line comes
    /// before its moves' lines, and the lift's last.
    private static let traceLog = OSLog(subsystem: "com.pivi.dictus", category: "trackpad")
    private static let trace = Logger(traceLog)

    /// Where the trace's lines are formatted and emitted, in order, so the cursor's moves
    /// never wait for them (PR #1282 review).
    private static let traceQueue = DispatchQueue(label: "com.pivi.dictus.trackpad.trace", qos: .utility)

    /// Whether anything collects the trace's debug lines (a `log stream --level debug`, say):
    /// when nothing does, no move is recorded and no line is formatted.
    private static var tracing: Bool { traceLog.isEnabled(type: .debug) }

    /// The trackpad's start, set when it starts whether or not the trace is collected, so a
    /// stream that attaches mid-gesture still reads times from the start.
    private var traceStart: TimeInterval?

    private typealias Sample = TrackpadCursor.Sample

    /// One move, as numbers: its time and travel from the sample before it, the path the
    /// speed was read on, the speed, the gains the move applied along a line (`gainX`) and up
    /// and down (`gainY`, the damping included), and the cursor's offset.
    private struct TraceMove {
        let pace: TrackpadCursor.Pace
        let time, dt: TimeInterval
        let dx, dy: CGFloat
        let path: Int
        let speed, gainX, gainY: CGFloat
        let offset: Int
    }

    /// The moves of the batch under way, recorded while the trace is collected.
    private var traceMoves: [TraceMove] = []

    /// The batch is done: its event (`times`, the coalesced samples' times; none for a move
    /// with no event) and its moves are formatted and emitted on `traceQueue`.
    private func emitTrace(times: [TimeInterval]) {
        guard !traceMoves.isEmpty, let start = traceStart else {
            traceMoves.removeAll()
            return
        }
        let moves = traceMoves
        traceMoves.removeAll(keepingCapacity: true)
        Self.traceQueue.async {
            if !times.isEmpty {
                let stamps = times.map { String(format: "%.1f", ($0 - start) * 1000) }.joined(separator: ",")
                Self.trace.debug("trackpad event samples=\(times.count, privacy: .public) t=[\(stamps, privacy: .public)]")
            }
            for move in moves {
                let line = String(
                    format: "trackpad move pace=\(move.pace) t=%.1f dt=%.1f dx=%.1f dy=%.1f path=%ld speed=%.0f gainx=%.2f gainy=%.2f offset=%ld",
                    (move.time - start) * 1000, move.dt * 1000, move.dx, move.dy,
                    move.path, move.speed, move.gainX, move.gainY, move.offset
                )
                Self.trace.debug("\(line, privacy: .public)")
            }
        }
    }
    #endif

    /// Hex settles the cursor again on the host's text and selection callbacks, which tell it
    /// the host has caught up with a move. Those callbacks reach Dictus in the view
    /// controller; looking again a moment after each move gets the same answers without
    /// another hook there. Two looks: one for a host that has caught up (about 10 ms in the
    /// simulator's UITextView), one just after `edgeTimeout`, which is when a step past the
    /// known text that went unanswered is taken as the text's start or end.
    private func scheduleRefresh() {
        refreshes.forEach { $0.cancel() }
        refreshes = [0.03, TrackpadCursor.edgeTimeout + 0.02].map { delay in
            let work = DispatchWorkItem { [weak self] in self?.refresh() }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            return work
        }
    }

    private func refresh() {
        guard var gesture, let delegate else { return }
        let offset = gesture.refresh(at: CACurrentMediaTime(), context: delegate.longpressTextContext, width: Self.width)
        self.gesture = gesture
        if offset != 0 { delegate.longpress(movedCursor: offset) }
    }

    private func finish() {
        refreshes.forEach { $0.cancel() }
        refreshes = []
        gesture = nil
        finger = nil
        blankKeys?.removeFromSuperview()
        blankKeys = nil
        delegate?.longpressDidCancel()
    }

    /// The keycap of a key cell: its `KeyView`'s background view.
    private static func keycap(in cell: UICollectionViewCell) -> UIView? {
        var stack: [UIView] = [cell]
        while let view = stack.popLast() {
            if let key = view as? KeyView { return key.contentView }
            stack.append(contentsOf: view.subviews)
        }
        return nil
    }

    // MARK: Character widths

    private static var widths: (font: UIFont, widths: [Character: CGFloat]) = (.systemFont(ofSize: 17), [:])

    /// Body text, as most fields show it (17 pt, larger with Dynamic Type): the font the
    /// trackpad measures characters in (Hex's choice).
    private static func font() -> UIFont {
        let font = UIFont.preferredFont(forTextStyle: .body)
        if font != widths.font { widths = (font, [:]) }
        return font
    }

    /// A character's width in `font()`, measured once.
    private static func width(_ character: Character) -> CGFloat {
        if let width = widths.widths[character] { return width }
        let width = character.isNewline ? 0 : (String(character) as NSString).size(withAttributes: [.font: widths.font]).width
        widths.widths[character] = width
        return width
    }
}

class LongPressOverlayController: NSObject,
    LongPressBehaviorProvider,
    UICollectionViewDelegate,
    UICollectionViewDataSource,
    UICollectionViewDelegateFlowLayout
{
    class LongpressCollectionView: UICollectionView {}

    private let deadZone: CGFloat = 20.0

    private let key: KeyDefinition
    private let theme: Theme
    let longpressValues: [KeyDefinition]
    /// Dictus (#1354): the option a finger that stays on the held key types, when it is not the
    /// key's own letter (« · » held on the iPad's « - »). Nil for every other popup.
    private let restingOption: KeyDefinition?
    /// The options as drawn, top row first.
    let rows: [[KeyDefinition]]
    /// Dictus (#1387): set for a docked iPad's accent menu, whose rows are Apple's. How far below
    /// the held key's middle the finger lets go of the menu.
    private let padDropToLetter: CGFloat?
    var isPadAccentMenu: Bool { padDropToLetter != nil }

    private var baselinePoint: CGPoint?
    private var collectionView: UICollectionView?

    private let reuseIdentifier = "longpressCell"

    private var selectedKey: KeyDefinition? {
        didSet {
            if selectedKey?.type != oldValue?.type {
                collectionView?.reloadData()
            }
        }
    }

    weak var delegate: LongPressOverlayDelegate?
    private let labelFont: UIFont

    init(key: KeyDefinition, page: KeyboardPage, theme: Theme, longpressValues: [KeyDefinition], restingOption: KeyDefinition? = nil) {
        self.key = key
        self.restingOption = restingOption
        self.theme = theme
        self.longpressValues = longpressValues
        padDropToLetter = nil
        // Split in two when too many for one row, the longer half on top.
        let half = longpressValues.count > theme.popupLongpressKeysPerRow ? (longpressValues.count + 1) / 2 : longpressValues.count
        rows = [Array(longpressValues[..<half]), Array(longpressValues[half...])].filter { !$0.isEmpty }
        labelFont = Self.labelFont(page: page, theme: theme)
    }

    /// The accent menu of a docked iPad (#1387).
    init(key: KeyDefinition, page: KeyboardPage, theme: Theme, padMenu: PadAccentMenu, dropToLetter: CGFloat) {
        func option(_ accent: String) -> KeyDefinition { KeyDefinition(type: .input(key: accent, alternate: nil)) }
        self.key = key
        self.theme = theme
        rows = padMenu.rows.map { $0.map(option) }
        longpressValues = rows.flatMap { $0 }
        restingOption = padMenu.preselected.map(option)
        padDropToLetter = dropToLetter
        labelFont = Self.labelFont(page: page, theme: theme)
    }

    private static func labelFont(page: KeyboardPage, theme: Theme) -> UIFont {
        switch page {
        case .normal:
            return theme.popupLongpressLowerKeyFont
        default:
            return theme.popupLongpressCapitalKeyFont
        }
    }

    private func setup() {
        collectionView = LongpressCollectionView(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout())
        collectionView?.register(LongpressKeyCell.self, forCellWithReuseIdentifier: reuseIdentifier)
        collectionView?.translatesAutoresizingMaskIntoConstraints = false
        collectionView?.delegate = self
        collectionView?.dataSource = self
        collectionView?.backgroundColor = .clear
        // The popup never scrolls, and iOS 27 blurs its letters with the scroll edge effect (#884).
        collectionView?.hideEdgeEffects()

        if let delegate = self.delegate {
            delegate.longpress(didCreateOverlayContentView: collectionView!)
        }
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func touchesBegan(_ point: CGPoint) {
        if baselinePoint == nil {
            baselinePoint = point
            setup()
        }
        pointUpdated(point)
    }

    public func touchesMoved(_ point: CGPoint) {
        if baselinePoint == nil {
            baselinePoint = point
            setup()
        }
        pointUpdated(point)
    }

    public func touchesEnded(_ point: CGPoint) {
        pointUpdated(point)

        if let selectedKey = self.selectedKey {
            delegate?.longpress(didSelectKey: selectedKey)
        } else {
            delegate?.longpressDidCancel()
        }
    }

    private func longPressTouchPoint(at point: CGPoint,
                                     cellSize: CGSize,
                                     view collectionView: UICollectionView,
                                     parentView: UIView) -> CGPoint {
        func pointInCollectionView(with point: CGPoint) -> CGPoint {
            let bounds = collectionView.bounds
            let halfWidth = cellSize.width / 2.0
            let halfHeight = cellSize.height / 2.0
            let heightOffset: CGFloat = collectionView.shouldUseiPadLayout ? 0 : -halfHeight

            var x = point.x
            let minX = bounds.minX
            let maxX = bounds.maxX

            if x <= minX {
                x = minX + halfWidth
            } else if x >= maxX {
                x = maxX - halfWidth
            }

            var y = point.y + heightOffset
            let minY = collectionView.bounds.minY
            let maxY = collectionView.bounds.maxY

            if y <= minY {
                y = minY + halfHeight
            } else if y >= maxY {
                y = maxY - halfHeight
            }

            return CGPoint(x: x, y: y)
        }

        let selectionBox: CGRect = collectionView.frame.insetBy(dx: -cellSize.width, dy: -cellSize.height)

        let convertedPoint = parentView.convert(point, to: collectionView)
        if selectionBox.contains(convertedPoint) {
            return pointInCollectionView(with: convertedPoint)
        }

        return point
    }

    /// The popup's own option for the held letter: the key's own, which the iPhone popup
    /// adds in front of its accents (`KeyboardView.longpressKeys`). Nil on iPad, whose popup
    /// lists only the accents, and for the keyboard-mode popup.
    private lazy var heldLetterOption: KeyDefinition? = {
        if let restingOption { return restingOption }
        guard case let .input(held, _) = key.type else { return nil }
        return longpressValues.first { option in
            if case let .input(letter, _) = option.type { return letter == held }
            return false
        }
    }()

    /// On none of the accents, the finger still chooses the held letter, highlighted and
    /// typed on release, everywhere but half a key below it, as on Apple's (#1089).
    private func keepsHeldLetter(at point: CGPoint) -> Bool {
        guard let frame = delegate?.longpressHeldKeyFrame() else { return false }
        return AccentPopupRelease.keepsHeldLetter(
            fingerY: Double(point.y), keyBottom: Double(frame.maxY), keyHeight: Double(frame.height))
    }

    private func pointUpdated(_ point: CGPoint) {
        let fingerPoint = point
        let cellSize = delegate?.longpressKeySize() ?? CGSize(width: 20, height: 30.0)
        let bigFrame = delegate!.longpressFrameOfReference()
        var superView: UIView? = collectionView

        repeat {
            superView = superView?.superview
        } while superView?.bounds != bigFrame && superView != nil

        guard let wholeView = superView else { return }
        guard let collectionView = self.collectionView else { return }

        if let padDropToLetter {
            selectedKey = padOption(at: fingerPoint, dropToLetter: padDropToLetter, cellSize: cellSize, view: collectionView, parentView: wholeView)
            return
        }

        let point = longPressTouchPoint(at: point, cellSize: cellSize, view: collectionView, parentView: wholeView)

        if let indexPath = collectionView.indexPathForItem(at: point) {
            selectedKey = rows[indexPath.section][indexPath.row]
        } else if let heldLetterOption, keepsHeldLetter(at: fingerPoint) {
            selectedKey = heldLetterOption
        } else {
            selectedKey = nil
        }
    }

    /// What a docked iPad's accent menu types where the finger is (#1387): the preselected accent
    /// while it stays on the held key, the accent it slid to, or nil for the plain letter once
    /// it is beside the key, or low enough under its middle.
    private func padOption(
        at finger: CGPoint, dropToLetter: CGFloat, cellSize: CGSize, view: UICollectionView, parentView: UIView
    ) -> KeyDefinition? {
        guard let held = delegate?.longpressHeldKeyFrame() else { return nil }
        // The menu's reach covers the top of the key. A finger that only trembles there has
        // not slid to the accent above it, which is another one when the menu is off center.
        // Measured on Apple's: a finger still at the very bottom of the key keeps the accent, even
        // past the drop below, and so does one trembling out of its side. One trembling out of its
        // bottom types the letter.
        if let start = baselinePoint, hypot(finger.x - start.x, finger.y - start.y) <= TrackpadCursor.holdSlop {
            return finger.y < max(held.maxY, held.midY + dropToLetter) ? restingOption : nil
        }
        // Level with the key or lower, only the key counts, although the menu's reach comes down
        // over the top of it and of its neighbors: a slide sideways then types the letter
        // wherever in the key it started.
        if finger.y >= held.minY {
            let isOnKey = (held.minX...held.maxX).contains(finger.x) && finger.y < held.midY + dropToLetter
            return isOnKey ? restingOption : nil
        }
        let reach = view.frame.insetBy(dx: -cellSize.width, dy: -cellSize.height)
        guard reach.contains(parentView.convert(finger, to: view.superview)) else { return nil }
        return option(nearest: parentView.convert(finger, to: view), in: view)
    }

    /// The option drawn at `point`, or the closest one for a finger around the menu or beside a
    /// short row. Read from the cells themselves, so what is typed is what is under the finger.
    private func option(nearest point: CGPoint, in view: UICollectionView) -> KeyDefinition? {
        func frame(_ section: Int, _ item: Int) -> CGRect {
            view.layoutAttributesForItem(at: IndexPath(item: item, section: section))?.frame ?? .zero
        }
        guard let section = rows.indices.first(where: { point.y < frame($0, 0).maxY }) ?? rows.indices.last else { return nil }
        let row = rows[section]
        return row.indices.first { point.x < frame(section, $0).maxX }.map { row[$0] } ?? row.last
    }

    func numberOfSections(in _: UICollectionView) -> Int {
        return rows.count
    }

    func collectionView(_: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return rows[section].count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: reuseIdentifier,
                                                            for: indexPath) as? LongpressKeyCell else {
            fatalError("Unable to cast to LongpressKeyCell")
        }
        cell.configure(theme: theme)
        let key = rows[indexPath.section][indexPath.row]

        // Font scaled to match the reduced longpressKeySize height (#69).
        cell.label.font = labelFont.withSize(labelFont.pointSize * 0.8)

        func setupKeyboardModeCell(imageName: String) {
            // Use Bundle.main instead of Bundle.top (Divvun-specific)
            cell.imageView.image = UIImage(named: imageName, in: Bundle.main, compatibleWith: collectionView.traitCollection)
        }

        if case let .input(string, _) = key.type {
            cell.label.text = string
            cell.imageView.image = nil
        } else if case .normalKeyboard = key.type {
            setupKeyboardModeCell(imageName: "keyboard-mode-normal")
        } else if case .splitKeyboard = key.type {
            setupKeyboardModeCell(imageName: "keyboard-mode-split")
        } else if case .sideKeyboardLeft = key.type {
            setupKeyboardModeCell(imageName: "keyboard-mode-left")
        } else if case .sideKeyboardRight = key.type {
            setupKeyboardModeCell(imageName: "keyboard-mode-right")
        }

        if key.type == selectedKey?.type {
            cell.select(theme: theme)
        } else {
            cell.deselect(theme: theme)
        }

        return cell
    }

    func collectionView(_: UICollectionView, layout _: UICollectionViewLayout, sizeForItemAt _: IndexPath) -> CGSize {
        return delegate?.longpressKeySize() ?? CGSize(width: 20, height: 30.0)
    }

    func collectionView(_: UICollectionView,
                        layout _: UICollectionViewLayout,
                        minimumInteritemSpacingForSectionAt _: Int) -> CGFloat {
        return 0
    }

    func collectionView(_: UICollectionView, layout _: UICollectionViewLayout, minimumLineSpacingForSectionAt _: Int) -> CGFloat {
        return 0
    }

    func collectionView(_ collectionView: UICollectionView,
                        layout _: UICollectionViewLayout,
                        insetForSectionAt section: Int) -> UIEdgeInsets {
        let cellSize = delegate?.longpressKeySize() ?? CGSize(width: 20.0, height: 30.0)
        let cellWidth = cellSize.width
        if isPadAccentMenu {
            // Each row is centered, as Apple's. Rounded down, or its last accent could wrap.
            let side = max(0, floor((collectionView.bounds.width - CGFloat(rows[section].count) * cellWidth) / 2))
            return UIEdgeInsets(top: 0, left: side, bottom: 0, right: side)
        }
        let numberOfCells = CGFloat(longpressValues.count)

        guard numberOfCells <= 1 else { return .zero }

        let edgeInsets = (collectionView.frame.size.width - (numberOfCells * cellWidth)) / (numberOfCells + 1)
        return UIEdgeInsets(top: 0, left: edgeInsets, bottom: 0, right: edgeInsets)
    }

    class LongpressKeyCell: UICollectionViewCell {
        let label: UILabel
        let imageView: UIImageView

        private(set) var isSelectedKey: Bool = false

        func select(theme: Theme) {
            label.textColor = theme.activeTextColor
            label.backgroundColor = theme.longPressActiveColor
            imageView.tintColor = theme.activeTextColor
            isSelectedKey = true
        }

        func deselect(theme: Theme) {
            label.textColor = theme.textColor
            label.backgroundColor = theme.popupColor
            imageView.tintColor = theme.textColor
            isSelectedKey = false
        }

        override init(frame: CGRect) {
            label = UILabel(frame: frame)
            label.translatesAutoresizingMaskIntoConstraints = false
            label.textAlignment = .center
            label.clipsToBounds = true

            imageView = UIImageView()
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.contentMode = .scaleAspectFit

            super.init(frame: frame)

            addSubview(label)
            addSubview(imageView)
            imageView.fill(superview: self)
            label.fill(superview: self)
        }

        func configure(theme: Theme) {
            label.layer.cornerRadius = theme.keyCornerRadius
            imageView.tintColor = theme.textColor
        }

        required init?(coder _: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }
}
