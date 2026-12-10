// DictusCore/Sources/DictusCore/Stats/DictationLanguageCache.swift
// The measured language of History records saved before #728 measured it.
import Foundation

/// The language of each History record, for the stats (#728): the one stored at write
/// time when there is one, measured from the stored text otherwise and kept here.
///
/// WHY a cache and not a rewrite of the History file: records saved before the
/// measurement existed are the user's own transcriptions, and the stats only read them.
/// Measuring at read time recalculates old dictations (Pierre, 2026-12-10) without
/// touching the file; the cache does it once per record and per launch.
public final class DictationLanguageCache: @unchecked Sendable {

    public static let shared = DictationLanguageCache()

    /// Keyed by id, with the text measured: a record whose text changed is measured again.
    private var measured: [UUID: (text: String, code: String)] = [:]
    /// Guards `measured`: the stats compute off the main actor.
    private let lock = NSLock()

    public init() {}

    /// `record.measuredLanguage`, or the language measured on its stored text.
    public func language(of record: TranscriptionRecord) -> String {
        if let stored = record.measuredLanguage { return stored }
        if let hit = lock.withLock({ measured[record.id] }), hit.text == record.text {
            return hit.code
        }
        let code = DictationLanguageDetector.measure(record.text)
        lock.withLock { measured[record.id] = (record.text, code) }
        return code
    }

    /// The stats' languages over `records`, through this cache.
    public func breakdown(of records: [TranscriptionRecord]) -> DictationStats.LanguageBreakdown {
        DictationStats.languages(in: records, language: language(of:))
    }
}
