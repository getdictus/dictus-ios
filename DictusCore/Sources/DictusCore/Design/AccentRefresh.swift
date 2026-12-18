// DictusCore/Sources/DictusCore/Design/AccentRefresh.swift
// When the keyboard rereads the accent colour (#1186, PR 3 of the study).
import Foundation

/// Keeps a long-lived process, the keyboard, drawing the accent the app last chose.
///
/// WHY a reread at all: iOS keeps a keyboard process alive across many appearances
/// (`docs/research/1186-accent-colour/README.md`, "Refresh mode"). `AccentTheme` reads the
/// App Group once, at the first token drawn, so without a reread a colour picked in the
/// app reaches the keyboard only when iOS ends its process.
///
/// WHY two triggers, both needed:
/// - **Each appearance** (`keyboardWillAppear`): covers a keyboard process iOS suspended,
///   which misses any Darwin post.
/// - **The app's Darwin ping** (`DarwinNotificationName.accentChanged`): repaints a
///   keyboard that is on screen while the colour changes, within the second.
/// `voiceNoteResultReady` already uses this "ping plus reread on appearance" pattern.
///
/// WHY one observer per process, started from the first appearance and not from
/// `viewDidLoad`: one keyboard process builds several controllers, and every
/// `DarwinNotificationCenter.addObserver` call adds a `CFNotificationCenter`
/// registration. The study's prototype registered in `viewDidLoad` and received each post
/// 2 to 3 times. The reread is idempotent, so that was harmless, but it was work done
/// twice for nothing, and a log that could not tell one post from two.
public final class AccentRefresh {

    /// What caused a reread, as the log says it.
    public enum Reason: String {
        case appearance
        case darwin
    }

    private let lock = NSLock()
    private var isObserving = false

    private let reload: () -> Bool
    private let observe: (@escaping () -> Void) -> Void
    private let log: (Reason, Bool) -> Void
    private let readState: () -> AppGroupReadState
    private let logSkip: (Reason, AppGroupReadState) -> Void

    /// - Parameters:
    ///   - reload: rereads the colour and says whether it changed (`AccentTheme.reload()`).
    ///   - observe: registers the handler for the app's ping, on the main thread.
    ///   - log: one line per reread worth keeping (`shouldLog`).
    ///   - readState: whether this process's App Group view can be trusted now
    ///     (`AppGroupReadCheck`, #868).
    ///   - logSkip: one line per reread skipped because the view is not trusted.
    init(reload: @escaping () -> Bool,
         observe: @escaping (@escaping () -> Void) -> Void,
         log: @escaping (Reason, Bool) -> Void,
         readState: @escaping () -> AppGroupReadState = { .trusted },
         logSkip: @escaping (Reason, AppGroupReadState) -> Void = { _, _ in }) {
        self.reload = reload
        self.observe = observe
        self.log = log
        self.readState = readState
        self.logSkip = logSkip
    }

    /// Called at each keyboard `viewWillAppear`: listens for the app's ping (the first
    /// call of the process only), then rereads the colour.
    public func keyboardWillAppear() {
        startObservingOnce()
        refresh(.appearance)
    }

    /// Registers the Darwin observer if this process has not yet.
    ///
    /// - Returns: whether this call registered it.
    @discardableResult
    func startObservingOnce() -> Bool {
        lock.lock()
        let first = !isObserving
        isObserving = true
        lock.unlock()
        guard first else { return false }
        observe { [weak self] in self?.refresh(.darwin) }
        return true
    }

    /// Rereads the colour. A change repaints every view that draws a token.
    ///
    /// WHY the read state first (#1303): `AccentSettings.effective` reads blue whenever a
    /// key comes back empty, and a process whose App Group view is stale (#868) or locked
    /// reads every key empty. Rereading there would replace the Pro colour already drawn
    /// with blue, so the colour is kept until the view can be trusted again. The first
    /// read of the process (`AccentTheme`'s init) has nothing to keep and is not gated.
    ///
    /// - Returns: whether the colour changed.
    @discardableResult
    func refresh(_ reason: Reason) -> Bool {
        let state = readState()
        guard state == .trusted else {
            logSkip(reason, state)
            return false
        }
        let changed = reload()
        if Self.shouldLog(reason, changed: changed) { log(reason, changed) }
        return changed
    }

    /// Every ping is logged, changed or not: a ping received twice shows as two lines.
    /// An appearance is logged only when it changed the colour, so the many appearances
    /// that change nothing add no line.
    static func shouldLog(_ reason: Reason, changed: Bool) -> Bool {
        switch reason {
        case .darwin: return true
        case .appearance: return changed
        }
    }

    /// The read state as the skip line says it.
    static func describe(_ state: AppGroupReadState) -> String {
        switch state {
        case .protected: return "protected"
        case .stale(let missingKeys): return "stale(missing=\(missingKeys.joined(separator: ",")))"
        case .trusted: return "trusted"
        }
    }
}

#if os(iOS)
public extension AccentRefresh {

    /// The process's refresh, wired to `AccentTheme.shared`, the Darwin centre and the
    /// persistent log.
    ///
    /// The ping arrives on the Darwin centre's thread; the reread moves to the main thread,
    /// where SwiftUI expects an `@Observable` value to change.
    static let shared = AccentRefresh(
        reload: { AccentTheme.shared.reload() },
        observe: { handler in
            DarwinNotificationCenter.addObserver(for: DarwinNotificationName.accentChanged) {
                DispatchQueue.main.async(execute: handler)
            }
        },
        log: { reason, changed in
            let choice = AccentTheme.shared.choice
            PersistentLog.log(.diagnosticProbe(
                component: "AccentRefresh",
                instanceID: "process",
                action: "reload",
                details: "reason=\(reason.rawValue) changed=\(changed) palette=\(choice.palette.rawValue)"
            ))
        },
        readState: { AccentRefresh.appGroupReadState() },
        logSkip: { reason, state in
            let choice = AccentTheme.shared.choice
            PersistentLog.log(.diagnosticProbe(
                component: "AccentRefresh",
                instanceID: "process",
                action: "reload",
                details: "reason=\(reason.rawValue) skipped=staleAppGroup state=\(AccentRefresh.describe(state)) "
                    + "palette=\(choice.palette.rawValue)"
            ))
        }
    )

    /// This process's App Group read state (`AppGroupReadCheck`, #868).
    ///
    /// WHY the file probe and not `UIApplication.isProtectedDataAvailable`: the keyboard
    /// has no `UIApplication.shared`. The preferences file can be opened only after the
    /// first unlock (`ProtectedDataProbe`), which answers the same question.
    private static func appGroupReadState() -> AppGroupReadState {
        let url = ProtectedDataProbe.appGroupPreferencesURL
        let probed = ProbedProtectedData(isProtectedDataAvailable: ProtectedDataProbe.canOpen(url))
        let file = probed.isProtectedDataAvailable ? AppGroupReadCheck.fileValues(at: url) : nil
        return AppGroupReadCheck.state(of: AppGroup.defaults, protectedData: probed, fileValues: file)
    }
}

private struct ProbedProtectedData: ProtectedDataAvailability {
    let isProtectedDataAvailable: Bool
}
#endif
