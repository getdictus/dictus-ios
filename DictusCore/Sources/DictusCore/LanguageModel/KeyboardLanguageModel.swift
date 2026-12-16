// DictusCore/Sources/DictusCore/LanguageModel/KeyboardLanguageModel.swift
// Runs the keyboard's language model off the caller's thread, within a time budget (#996).
import Foundation

/// The keyboard's language model behind a time budget (#996).
///
/// The model runs on its own serial queue, never on the caller's thread: the space bar
/// asks from the main thread, the suggestion bar from its background queue. A caller
/// waits at most `budget` for an answer and gets nil past it, or when no model is
/// loaded, and keeps the decision it would have made without the model.
///
/// The next words after a space do not wait at all: the bar asks for them with
/// `nextWords(after:limit:budget:isCurrent:completion:)`, which returns at once and
/// answers later, within `nextWordsBudget`, on a background queue. Typing never waits
/// for them.
///
/// WHY a cache: the bar asks about the word at every keystroke, so by the time the space
/// bar asks about the finished word, the bar's last request has usually answered it and
/// the space bar reads the answer without waiting. An answer that came too late for its
/// caller is still stored, for the next one.
///
/// WHY latest wins: a request waiting behind the running one is replaced by a newer one,
/// whose caller is the one still typing. The replaced caller gets nil at once.
public final class KeyboardLanguageModel: @unchecked Sendable {

    /// What a caller waits at most, in seconds (#996 brief: 15 ms).
    public static let defaultBudget: TimeInterval = 0.015

    /// What the bar's next words may take after a space, in seconds (#996, 14/12: 50 ms).
    /// The bar keeps what it shows meanwhile, and the n-gram's words past it.
    public static let nextWordsBudget: TimeInterval = 0.050

    /// One request's run on the model's queue, for the bench (#996).
    public struct Timing: Equatable, Sendable {
        /// A next-word request; otherwise a scoring one.
        public let isNextWords: Bool
        public let milliseconds: Double
    }

    private enum Request: Hashable {
        case score(readings: [String], context: String)
        case nextWords(context: String, limit: Int)
    }

    private enum Answer {
        case scores([Double]?)
        case words([String])
    }

    private enum Submission {
        case none
        case answered(Answer)
        case queued(Job)
    }

    private final class Job {
        let request: Request
        let done = DispatchGroup()
        /// Written once, before `done` is left; read only after it.
        var answer: Answer?

        init(request: Request) {
            self.request = request
            done.enter()
        }

        func finish(_ answer: Answer?) {
            self.answer = answer
            done.leave()
        }
    }

    /// Calls its closure once, with the answer or with nil at the deadline, whichever
    /// comes first.
    private final class Delivery: @unchecked Sendable {
        private let lock = NSLock()
        private var delivered = false
        private let body: (Answer?) -> Void

        init(_ body: @escaping (Answer?) -> Void) {
            self.body = body
        }

        func deliver(_ answer: Answer?) {
            lock.lock()
            let first = !delivered
            delivered = true
            lock.unlock()
            if first { body(answer) }
        }
    }

    /// Schedules `fire` once `delay` seconds have passed: the async next words' deadline.
    public typealias DeadlineScheduler = (_ delay: TimeInterval, _ fire: @escaping () -> Void) -> Void

    private let queue = DispatchQueue(label: "com.pivi.dictus.language-model", qos: .userInitiated)
    /// Where the async next words' answer and deadline call back.
    private let callbacks: DispatchQueue
    private let scheduleDeadline: DeadlineScheduler
    /// nil waits for every answer: the bench, which measures quality and time apart.
    private let budget: TimeInterval?
    private let cacheCapacity: Int
    private let recordsTimings: Bool

    /// Only touched on `queue`.
    private var model: LanguageModelScoring?

    private let lock = NSLock()
    // Guarded by `lock`.
    private var loaded = false
    private var draining = false
    private var running: Job?
    private var pending: Job?
    private var cache: [Request: Answer] = [:]
    private var cacheOrder: [Request] = []
    private var timings: [Timing] = []

    /// - Parameters:
    ///   - callbackQueue: where the async next words' completion runs.
    ///   - deadline: schedules the async next words' deadline; nil uses the wall clock on
    ///     `callbackQueue`.
    ///
    /// WHY both can be injected: a test passes a serial queue it can drain and a deadline it
    /// fires by hand, so "the answer comes later" and "nil at the deadline, once" are checked
    /// in a fixed order instead of racing real milliseconds on a loaded machine.
    public init(budget: TimeInterval? = KeyboardLanguageModel.defaultBudget, cacheCapacity: Int = 32,
                recordsTimings: Bool = false,
                callbackQueue: DispatchQueue = .global(qos: .userInitiated),
                deadline: DeadlineScheduler? = nil) {
        self.budget = budget
        self.cacheCapacity = cacheCapacity
        self.recordsTimings = recordsTimings
        self.callbacks = callbackQueue
        self.scheduleDeadline = deadline ?? { delay, fire in
            callbackQueue.asyncAfter(deadline: .now() + delay, execute: fire)
        }
    }

    /// Loads a model on the model's queue; callers get nil until it is in.
    /// - Parameter make: opens the model; nil when it cannot (missing file, no llama.cpp).
    public func load(_ make: @escaping () -> LanguageModelScoring?) {
        queue.async { [self] in
            let opened = make()
            model = opened
            lock.lock()
            loaded = opened != nil
            clearCache()
            lock.unlock()
        }
    }

    /// Closes the model. Callers get nil from now on.
    public func unload() {
        lock.lock()
        loaded = false
        clearCache()
        lock.unlock()
        queue.async { [self] in model = nil }
    }

    /// Whether a model answers. False while it loads.
    public var isLoaded: Bool {
        lock.lock()
        defer { lock.unlock() }
        return loaded
    }

    /// Blocks until the queue has run everything submitted so far, a load included.
    public func waitForQueue() {
        queue.sync {}
    }

    /// `LanguageModelScoring.logProbabilities`, or nil without a model or past the budget.
    public func logProbabilities(of readings: [String], after context: String) -> [Double]? {
        guard case let .scores(scores)? = ask(.score(readings: readings, context: context)) else { return nil }
        return scores
    }

    /// `LanguageModelScoring.nextWords`, or nil without a model or past the budget.
    /// - Parameter budget: overrides the model's own budget, for this call only.
    public func nextWords(after context: String, limit: Int, budget: TimeInterval? = nil) -> [String]? {
        guard case let .words(words)? = ask(.nextWords(context: context, limit: limit), budget: budget) else {
            return nil
        }
        return words
    }

    /// `LanguageModelScoring.nextWords` without waiting: returns at once, and calls
    /// `completion` once, on a background queue, with the words or with nil (no model,
    /// no answer within `budget`, or replaced by a newer request).
    ///
    /// WHY `isCurrent`: an answer for a keystroke the user has already typed past is
    /// stale. `completion` is not called for it at all, so the caller's bar keeps what it
    /// shows until the latest keystroke's own answer comes.
    public func nextWords(
        after context: String, limit: Int, budget: TimeInterval = KeyboardLanguageModel.nextWordsBudget,
        isCurrent: @escaping () -> Bool, completion: @escaping ([String]?) -> Void
    ) {
        let delivery = Delivery { answer in
            guard isCurrent() else { return }
            if case let .words(words)? = answer { completion(words) } else { completion(nil) }
        }
        switch submit(.nextWords(context: context, limit: limit)) {
        case .none:
            delivery.deliver(nil)
        case let .answered(answer):
            delivery.deliver(answer)
        case let .queued(job):
            job.done.notify(queue: callbacks) { delivery.deliver(job.answer) }
            scheduleDeadline(budget) { delivery.deliver(nil) }
        }
    }

    /// Every request run since the last call, oldest first. Empty unless `recordsTimings`.
    public func takeTimings() -> [Timing] {
        lock.lock()
        defer { lock.unlock() }
        let taken = timings
        timings = []
        return taken
    }

    private func ask(_ request: Request, budget callBudget: TimeInterval? = nil) -> Answer? {
        switch submit(request) {
        case .none:
            return nil
        case let .answered(answer):
            return answer
        case let .queued(job):
            let deadline: DispatchTime = (callBudget ?? budget).map { .now() + $0 } ?? .distantFuture
            guard job.done.wait(timeout: deadline) == .success else { return nil }
            return job.answer
        }
    }

    /// Queues `request` unless the cache has it: the job running or waiting for the same
    /// request is shared, and a different waiting one is replaced (latest wins).
    private func submit(_ request: Request) -> Submission {
        lock.lock()
        defer { lock.unlock() }
        guard loaded else { return .none }
        if let answer = cache[request] { return .answered(answer) }
        let job: Job
        if let same = [running, pending].compactMap({ $0 }).first(where: { $0.request == request }) {
            job = same
        } else {
            job = Job(request: request)
            pending?.finish(nil)
            pending = job
            if !draining {
                draining = true
                queue.async { [self] in drain() }
            }
        }
        return .queued(job)
    }

    private func drain() {
        while true {
            lock.lock()
            guard let job = pending else {
                draining = false
                lock.unlock()
                return
            }
            pending = nil
            running = job
            lock.unlock()

            let start = DispatchTime.now().uptimeNanoseconds
            let answer = run(job)
            let milliseconds = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000

            lock.lock()
            running = nil
            if let answer, loaded { store(answer, for: job.request) }
            if recordsTimings {
                var isNextWords = true
                if case .score = job.request { isNextWords = false }
                timings.append(Timing(isNextWords: isNextWords, milliseconds: milliseconds))
            }
            lock.unlock()
            job.finish(answer)
        }
    }

    /// On `queue`.
    private func run(_ job: Job) -> Answer? {
        guard let model else { return nil }
        switch job.request {
        case let .score(readings, context):
            return .scores(model.logProbabilities(of: readings, after: context))
        case let .nextWords(context, limit):
            return .words(model.nextWords(after: context, limit: limit))
        }
    }

    /// Under `lock`.
    private func store(_ answer: Answer, for request: Request) {
        if cache.updateValue(answer, forKey: request) == nil { cacheOrder.append(request) }
        if cacheOrder.count > cacheCapacity {
            cache[cacheOrder.removeFirst()] = nil
        }
    }

    /// Under `lock`.
    private func clearCache() {
        cache = [:]
        cacheOrder = []
    }
}
