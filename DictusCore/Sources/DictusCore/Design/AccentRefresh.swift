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
    private let readCheck: () -> ReadCheck
    private let logSkip: (Reason, String) -> Void

    /// - Parameters:
    ///   - reload: rereads the colour and says whether it changed (`AccentTheme.reload()`).
    ///   - observe: registers the handler for the app's ping, on the main thread.
    ///   - log: one line per reread worth keeping (`shouldLog`).
    ///   - readCheck: whether this process's App Group view can be trusted now
    ///     (`readCheck(fileAt:store:)`, #868).
    ///   - logSkip: one line per reread skipped because the view is not trusted, with
    ///     the reason.
    init(reload: @escaping () -> Bool,
         observe: @escaping (@escaping () -> Void) -> Void,
         log: @escaping (Reason, Bool) -> Void,
         readCheck: @escaping () -> ReadCheck = { .trusted },
         logSkip: @escaping (Reason, String) -> Void = { _, _ in }) {
        self.reload = reload
        self.observe = observe
        self.log = log
        self.readCheck = readCheck
        self.logSkip = logSkip
    }

    /// Whether a reread can trust what the App Group returns.
    enum ReadCheck: Equatable {
        case trusted
        /// Not trusted, with the reason as the skip line says it.
        case untrusted(String)

        init(_ state: AppGroupReadState) {
            self = state == .trusted ? .trusted : .untrusted(AccentRefresh.describe(state))
        }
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
        if case .untrusted(let why) = readCheck() {
            logSkip(reason, why)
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

    /// The App Group read state of a process whose preferences file is at `url`, which
    /// reads through `store`.
    ///
    /// WHY a throwing read and not `fileExists` or `ProtectedDataProbe.canOpen`: those
    /// answer false for a file the process cannot reach (a directory it cannot traverse)
    /// exactly as for a file that is not there, and `AppGroupReadCheck.state` takes a nil
    /// file for a new install, which trusts the store. Only the read's error tells them
    /// apart (#1303, review of #1306). So only an explicit "no such file" is a new install.
    /// A read denied (by permissions, or by data protection before the first unlock), any
    /// other I/O error, or a file that does not decode keeps the colour already drawn
    /// (`unreadableFile`), and so does a process that gets no container URL at all
    /// (`noContainerURL`).
    ///
    /// - Parameter read: reads the file; a test injects its errors.
    static func readCheck(
        fileAt url: URL?,
        store: AppGroupStore,
        read: (URL) throws -> Data = { try Data(contentsOf: $0) }
    ) -> ReadCheck {
        let unlocked = ProbedProtectedData(isProtectedDataAvailable: true)
        // No container URL: the file cannot even be looked for, so nothing proves a new
        // install (review of #1306).
        guard let url else { return .untrusted("noContainerURL") }
        let data: Data
        do {
            data = try read(url)
        } catch where isNoSuchFile(error) {
            return ReadCheck(AppGroupReadCheck.state(of: store, protectedData: unlocked, fileValues: nil))
        } catch {
            return .untrusted("unreadableFile")
        }
        guard let file = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any] else {
            return .untrusted("unreadableFile")
        }
        return ReadCheck(AppGroupReadCheck.state(of: store, protectedData: unlocked, fileValues: file))
    }

    /// Whether `error` says the file does not exist, and nothing else.
    static func isNoSuchFile(_ error: Error) -> Bool {
        let error = error as NSError
        switch error.domain {
        case NSCocoaErrorDomain:
            return error.code == NSFileReadNoSuchFileError || error.code == NSFileNoSuchFileError
        case NSPOSIXErrorDomain:
            return error.code == Int(ENOENT)
        default:
            return false
        }
    }
}

private struct ProbedProtectedData: ProtectedDataAvailability {
    let isProtectedDataAvailable: Bool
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
        readCheck: {
            AccentRefresh.readCheck(fileAt: ProtectedDataProbe.appGroupPreferencesURL, store: AppGroup.defaults)
        },
        logSkip: { reason, why in
            let choice = AccentTheme.shared.choice
            PersistentLog.log(.diagnosticProbe(
                component: "AccentRefresh",
                instanceID: "process",
                action: "reload",
                details: "reason=\(reason.rawValue) skipped=staleAppGroup state=\(why) "
                    + "palette=\(choice.palette.rawValue)"
            ))
        }
    )
}
#endif
