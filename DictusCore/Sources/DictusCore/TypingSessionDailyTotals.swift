// DictusCore/Sources/DictusCore/TypingSessionDailyTotals.swift
//
// The `typingSession` counts summed per day and per switch state, kept in a small App Group
// file outside the rotating log. The log holds about 1 MB, which a heavy day of diagnostic
// lines fills in hours (Titus's review of #1250: Pierre's export of 2026-12-14 covered 12 h),
// so the session lines alone cannot carry a six-day A/B/A measurement. These totals can:
// one entry per day and state, 14 days kept, exported once at the end.
//
// Counts only, as the line: no character, no word, no key name.

import Foundation

/// The session counts per day (Europe/Paris) and per Adaptive touch / "Fix the previous
/// word" state. Pure value: `TypingSessionDailyStore` reads and writes it.
public struct TypingSessionDailyTotals: Codable, Equatable, Sendable {

    /// One day in one switch state.
    public struct Entry: Codable, Equatable, Sendable {
        /// `yyyy-MM-dd` in Europe/Paris.
        public var day: String
        public var adaptive: Bool
        public var retro: Bool
        public var sessions = 0
        public var keys = 0
        public var backspaces = 0
        public var autocorrections = 0
        public var autocorrectionsUndone = 0
        public var suggestionsPicked = 0
        public var retroRevisions = 0
        public var retroUndone = 0

        public init(day: String, adaptive: Bool, retro: Bool) {
            self.day = day
            self.adaptive = adaptive
            self.retro = retro
        }

        mutating func add(_ session: TypingSessionCounters) {
            sessions += 1
            keys += session.keys
            backspaces += session.backspaces
            autocorrections += session.autocorrections
            autocorrectionsUndone += session.autocorrectionsUndone
            suggestionsPicked += session.suggestionsPicked
            retroRevisions += session.retroRevisions
            retroUndone += session.retroUndone
        }

        /// The export line the report script parses, in a fixed order.
        public var exportLine: String {
            "typingSessionDaily day=\(day) adaptive=\(adaptive ? "on" : "off") retro=\(retro ? "on" : "off") "
                + "sessions=\(sessions) keys=\(keys) backspaces=\(backspaces) autocorrections=\(autocorrections) "
                + "autocorrectionsUndone=\(autocorrectionsUndone) suggestionsPicked=\(suggestionsPicked) "
                + "retroRevisions=\(retroRevisions) retroUndone=\(retroUndone)"
        }
    }

    /// Days kept, today included. Older days are dropped at each write.
    public static let retentionDays = 14

    /// The time zone a day is counted in: the phone's user is in France, and a measurement
    /// day ends at their midnight, not at UTC's.
    public static let timeZone = TimeZone(identifier: "Europe/Paris") ?? TimeZone(secondsFromGMT: 3600) ?? .current

    /// Sorted by day, then adaptive, then retro.
    public private(set) var entries: [Entry] = []

    public init() {}

    // MARK: - Recording

    /// Adds a session that ended at `date`, in its day and the switch state it ran with,
    /// then drops the days older than `retentionDays`. An empty session adds nothing, as it
    /// writes no `typingSession` line.
    public mutating func add(_ session: TypingSessionCounters, endedAt date: Date) {
        guard !session.isEmpty else { return }
        let day = Self.day(of: date)
        if let index = entries.firstIndex(where: {
            $0.day == day && $0.adaptive == session.adaptive && $0.retro == session.retro
        }) {
            entries[index].add(session)
        } else {
            var entry = Entry(day: day, adaptive: session.adaptive, retro: session.retro)
            entry.add(session)
            entries.append(entry)
        }
        prune(now: date)
    }

    /// Drops the days older than `retentionDays` before `now`'s day, and sorts what is left.
    public mutating func prune(now: Date) {
        let cutoff = Self.day(of: now, addingDays: -(Self.retentionDays - 1))
        // `yyyy-MM-dd` sorts as dates.
        entries = entries.filter { $0.day >= cutoff }.sorted {
            ($0.day, $0.adaptive ? 1 : 0, $0.retro ? 1 : 0) < ($1.day, $1.adaptive ? 1 : 0, $1.retro ? 1 : 0)
        }
    }

    /// `date`'s calendar day in Europe/Paris, `yyyy-MM-dd`, moved by `addingDays`.
    public static func day(of date: Date, addingDays: Int = 0) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let start = calendar.startOfDay(for: date)
        let moved = calendar.date(byAdding: .day, value: addingDays, to: start) ?? start
        let parts = calendar.dateComponents([.year, .month, .day], from: moved)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // MARK: - File format

    /// The totals in `data`; empty when there is no file or it cannot be read, so a damaged
    /// file costs its counts and nothing else.
    public static func decoded(from data: Data?) -> TypingSessionDailyTotals {
        guard let data, let totals = try? JSONDecoder().decode(TypingSessionDailyTotals.self, from: data) else {
            return TypingSessionDailyTotals()
        }
        return totals
    }

    public func encoded() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(self)
    }

    // MARK: - Export

    /// The block appended to the log export: a heading, then one `typingSessionDaily` line
    /// per entry (`tools/typing-session-report` reads them).
    public var exportSection: String {
        let heading = "\n=== Typing session daily totals (Europe/Paris, \(Self.retentionDays) days kept) ===\n"
        guard !entries.isEmpty else { return heading + "none\n" }
        return heading + entries.map(\.exportLine).joined(separator: "\n") + "\n"
    }
}

/// The App Group file behind `TypingSessionDailyTotals`.
public enum TypingSessionDailyStore {
    static let fileName = "typing-session-daily.json"

    /// The App Group file, or nil without the App Group (no Full Access).
    public static var defaultURL: URL? {
        AppGroup.containerURL?
            .appendingPathComponent("TypingSession", isDirectory: true)
            .appendingPathComponent(fileName)
    }

    /// The totals on disk; empty when the file is missing or unreadable.
    public static func read(url: URL? = defaultURL) -> TypingSessionDailyTotals {
        guard let url else { return TypingSessionDailyTotals() }
        return .decoded(from: try? Data(contentsOf: url))
    }

    /// Adds `session` to the file, atomically. Without an App Group, or when the write fails,
    /// nothing happens: diagnostics never stop the keyboard.
    public static func record(_ session: TypingSessionCounters, endedAt date: Date = Date(),
                              url: URL? = defaultURL) {
        guard let url, !session.isEmpty else { return }
        var totals = read(url: url)
        totals.add(session, endedAt: date)
        guard let data = totals.encoded() else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    /// The block the log export appends.
    public static func exportSection(url: URL? = defaultURL) -> String {
        read(url: url).exportSection
    }
}
