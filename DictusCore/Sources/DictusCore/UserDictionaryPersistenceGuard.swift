// DictusCore/Sources/DictusCore/UserDictionaryPersistenceGuard.swift
// Whether the learned-words store may take its file lock now, without risking 0xdead10cc (#1293).
import Foundation

/// Decides whether a learned-words commit may take the App Group file lock right now, and
/// holds the assertion that keeps the process from being suspended while it does.
///
/// WHY (#1293): iOS kills a process suspended while it holds a file lock (0xdead10cc):
/// "The operating system terminated the app because it held on to a file lock or SQLite
/// database lock during suspension" (Apple, SIGKILL termination reasons). A commit holds
/// the lock about a millisecond, but a suspension can land in that millisecond, so each
/// process covers its commits:
/// - **DictusApp** hands in `UIApplication.beginBackgroundTask` (`useBackgroundAssertion`).
///   It is unavailable in an extension, so it cannot live in DictusCore.
/// - **The keyboard** opens a session at each appearance and closes it when it leaves the
///   screen. On iOS the session is a `ProcessInfo.performExpiringActivity`, which an
///   extension may use. When iOS is about to suspend the process it calls the activity
///   back with `expired`: the session closes there, after the commit in flight (if any)
///   has released the lock. Outside a session nothing takes the lock: changes stay in
///   memory and are committed at the next appearance.
///
/// A process that sets neither (a Mac tool, a test) commits as it always could.
final class UserDictionaryPersistenceGuard: @unchecked Sendable {

    /// Begins an assertion named after its purpose and returns what ends it, or nil when
    /// none can be had (no background time left).
    typealias Assertion = @Sendable (String) -> (@Sendable () -> Void)?

    private enum Session {
        /// No session was ever opened in this process: commits are allowed.
        case none
        case open(token: Int)
        /// Closed, or expired: no commit takes the lock until the next one opens.
        case closed
    }

    private let lock = NSLock()
    private var assertion: Assertion?
    private var session = Session.none
    private var nextToken = 0
    #if os(iOS)
    private var activity: ExpiringActivity?
    #endif

    func useAssertion(_ assertion: @escaping Assertion) {
        lock.lock()
        self.assertion = assertion
        lock.unlock()
    }

    /// Before a commit takes the file lock: what ends the cover, or nil when the commit must
    /// not take the lock now.
    func begin() -> (@Sendable () -> Void)? {
        lock.lock()
        let assertion = assertion
        let session = session
        lock.unlock()
        if let assertion { return assertion("dictus.userDictionary.commit") }
        switch session {
        case .none, .open: return {}
        case .closed: return nil
        }
    }

    /// Opens a session. `onExpire` runs when iOS is about to suspend the process, after the
    /// session is marked closed: it must wait for the commit in flight, if any.
    func openSession(onExpire: @escaping @Sendable () -> Void) {
        lock.lock()
        nextToken += 1
        let token = nextToken
        session = .open(token: token)
        #if os(iOS)
        let previous = activity
        activity = ExpiringActivity(reason: "dictus.userDictionary.session") { [weak self] in
            self?.expire(token: token, onExpire: onExpire)
        }
        #endif
        lock.unlock()
        #if os(iOS)
        previous?.finish()
        #endif
    }

    func closeSession() {
        lock.lock()
        session = .closed
        #if os(iOS)
        let activity = activity
        self.activity = nil
        #endif
        lock.unlock()
        #if os(iOS)
        activity?.finish()
        #endif
    }

    /// Closes the session `token` (and not a newer one), then lets `onExpire` wait for the
    /// commit in flight. Every commit asks `begin()` after taking the transaction lock, so
    /// none starts after this.
    private func expire(token: Int, onExpire: @Sendable () -> Void) {
        lock.lock()
        if case .open(let current) = session, current == token {
            session = .closed
        }
        lock.unlock()
        onExpire()
    }
}

#if os(iOS)
/// One `performExpiringActivity`, held from `init` until `finish()` or until iOS calls it
/// back expired.
///
/// The API runs its block on a concurrent queue, once with `expired == false` (the
/// assertion is held while that call runs), and again with `true` if the process must be
/// suspended meanwhile, or straight away if no assertion could be taken. The first call
/// waits on a semaphore so the assertion lasts the session. The expired call runs
/// `onExpire` and releases it.
private final class ExpiringActivity: @unchecked Sendable {
    private let released = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var finished = false

    init(reason: String, onExpire: @escaping @Sendable () -> Void) {
        ProcessInfo.processInfo.performExpiringActivity(withReason: reason) { [self] expired in
            if expired {
                onExpire()
                finish()
            } else {
                released.wait()
            }
        }
    }

    /// Ends the assertion. Safe to call more than once, from any thread.
    func finish() {
        lock.lock()
        let first = !finished
        finished = true
        lock.unlock()
        if first { released.signal() }
    }
}
#endif
