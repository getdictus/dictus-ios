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
/// - **The keyboard** has a session while one of its controllers is on screen. On iOS the
///   session holds a `ProcessInfo.performExpiringActivity`, which an extension may use. When
///   iOS is about to suspend the process it calls the activity back with `expired`: commits
///   stop there, after the one in flight (if any) has released the lock. Outside a session
///   nothing takes the lock: changes stay in memory and are committed at the next appearance.
///
/// WHY sessions have owners: iOS keeps several `UIInputViewController`s alive (#128), and a
/// new one can appear before the old one's `viewDidDisappear` runs. The session lasts until
/// its last owner leaves. Owners are held weakly, since iOS does not always send that
/// callback to a controller it drops.
///
/// WHY an expired session is not a closed one: iOS can end the activity while the keyboard
/// stays on screen (it limits how long one lasts, and the device can lock over a keyboard).
/// The next commit then asks for a new activity and waits in memory until iOS grants it.
///
/// A process that sets neither (a Mac tool, a test) commits as it always could.
final class UserDictionaryPersistenceGuard: @unchecked Sendable {

    /// Begins an assertion named after its purpose and returns what ends it, or nil when
    /// none can be had (no background time left).
    typealias Assertion = @Sendable (String) -> (@Sendable () -> Void)?

    /// Starts an activity that keeps the process running and returns what ends it. Calls
    /// `granted` when it is held, `expired` when iOS takes it back or refuses it. `expired`
    /// must not be called from inside the start itself.
    typealias StartActivity = @Sendable (
        _ granted: @escaping @Sendable () -> Void,
        _ expired: @escaping @Sendable () -> Void
    ) -> @Sendable () -> Void

    private enum Session {
        /// No session was ever opened in this process: commits are allowed.
        case none
        /// Commits are allowed.
        case open
        /// iOS ended the activity with an owner still on screen. The next commit asks again.
        case expired
        /// Asked again, not granted yet.
        case requested
        /// No owner on screen: no commit takes the lock until the next one opens.
        case closed
    }

    private struct Owner {
        weak var object: AnyObject?
        let visit: Int
    }

    private let startActivity: StartActivity
    private let lock = NSLock()
    private var assertion: Assertion?
    private var session = Session.none
    private var owners: [Owner] = []
    private var lastVisit = 0
    /// Tells the current activity's callbacks from those of an earlier one.
    private var token = 0
    private var endActivity: (@Sendable () -> Void)?
    private var onExpire: (@Sendable () -> Void)?

    init(startActivity: @escaping StartActivity = UserDictionaryPersistenceGuard.systemActivity) {
        self.startActivity = startActivity
    }

    func useAssertion(_ assertion: @escaping Assertion) {
        lock.withLock { self.assertion = assertion }
    }

    /// Before a commit takes the file lock: what ends the cover, or nil when the commit must
    /// not take the lock now.
    func begin() -> (@Sendable () -> Void)? {
        lock.lock()
        let assertion = assertion
        var allowed = false
        var mustAsk = false
        switch session {
        case .none, .open:
            allowed = true
        case .expired:
            // Asks again only for a controller still on screen.
            mustAsk = owners.contains { $0.object != nil }
            if mustAsk { session = .requested }
        case .requested, .closed:
            break
        }
        lock.unlock()
        if let assertion { return assertion("dictus.userDictionary.commit") }
        if mustAsk { start() }
        guard allowed else { return nil }
        return {}
    }

    /// Opens a session for `owner`, or joins the one already open. `onExpire` runs when iOS
    /// is about to suspend the process, once commits are refused: it must wait for the commit
    /// in flight, if any.
    ///
    /// Commits are allowed at once, without waiting for the activity to be granted: the owner
    /// is appearing, so the process is running in the foreground.
    func openSession(owner: AnyObject, onExpire: @escaping @Sendable () -> Void) {
        lock.withLock {
            owners.removeAll { $0.object == nil || $0.object === owner }
            lastVisit += 1
            owners.append(Owner(object: owner, visit: lastVisit))
            self.onExpire = onExpire
            session = .open
        }
        // Always a new activity: the one held may be close to its limit.
        start()
    }

    /// The current stay on screen of `owner`, nil if it has none.
    ///
    /// WHY a number and not the owner itself: leaving can be finished a little later, by the
    /// thread that held the transaction lock (`UserDictionary.endPersistenceSession`). If the
    /// same controller is back on screen by then, it has a new visit, and ending the old one
    /// does not touch it.
    func visit(of owner: AnyObject) -> Int? {
        lock.withLock { owners.first { $0.object === owner }?.visit }
    }

    /// Whether nobody else is on screen, so the end of `visit` closes the session.
    func isLastVisit(_ visit: Int) -> Bool {
        lock.withLock {
            owners.contains { $0.visit == visit } && !owners.contains { $0.object != nil && $0.visit != visit }
        }
    }

    /// Ends `visit`, and the session with it if nobody else is on screen. Does nothing for a
    /// visit already over. Called with the transaction lock held, so no commit is under way
    /// when the activity ends.
    func endVisit(_ visit: Int) {
        let end = lock.withLock { () -> (@Sendable () -> Void)? in
            guard owners.contains(where: { $0.visit == visit }) else { return nil }
            owners.removeAll { $0.object == nil || $0.visit == visit }
            guard owners.isEmpty else { return nil }
            session = .closed
            token += 1
            defer { endActivity = nil }
            return endActivity
        }
        end?()
    }

    /// Starts an activity in place of the current one. Outside `lock`: it is the system's code.
    private func start() {
        let mine = lock.withLock { () -> Int in
            token += 1
            return token
        }
        let end = startActivity(
            { [weak self] in self?.granted(token: mine) },
            { [weak self] in self?.expire(token: mine) }
        )
        let stale = lock.withLock { () -> (@Sendable () -> Void)? in
            // Closed or replaced meanwhile: this one is not needed.
            guard token == mine else { return end }
            defer { endActivity = end }
            return endActivity
        }
        stale?()
    }

    private func granted(token granted: Int) {
        lock.withLock {
            if granted == token, case .requested = session { session = .open }
        }
    }

    /// Stops commits if `token` is the current activity, then lets `onExpire` wait for the
    /// commit in flight. Every commit asks `begin()` after taking the transaction lock, so
    /// none starts after this.
    private func expire(token expired: Int) {
        let wait = lock.withLock { () -> (@Sendable () -> Void)? in
            guard expired == token else { return nil }
            switch session {
            case .open, .requested: session = .expired
            case .none, .expired, .closed: break
            }
            return onExpire
        }
        wait?()
    }

    /// `performExpiringActivity` on iOS. A Mac tool or test is never suspended: granted at once.
    static let systemActivity: StartActivity = { granted, expired in
        #if os(iOS)
        let activity = ExpiringActivity(
            reason: "dictus.userDictionary.session", onGranted: granted, onExpire: expired
        )
        return { activity.finish() }
        #else
        granted()
        return {}
        #endif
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

    init(
        reason: String,
        onGranted: @escaping @Sendable () -> Void,
        onExpire: @escaping @Sendable () -> Void
    ) {
        ProcessInfo.processInfo.performExpiringActivity(withReason: reason) { [self] expired in
            if expired {
                onExpire()
                finish()
            } else {
                onGranted()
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
