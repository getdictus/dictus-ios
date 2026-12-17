// DictusCore/Sources/DictusCore/TextCorrection/AutocorrectRejectionMemory.swift
// Remembers where in the document the user refused an autocorrection (#872).
import Foundation

/// Tells the keyboard when a refused autocorrection must not be applied again,
/// and which word that refusal teaches.
///
/// WHY a position. A refusal is about one word of one text: further on, the same typo
/// is corrected as usual. At that position, what the user types next decides (#1264):
/// - the word that was corrected, typed again: they mean it, nothing corrects it and it
///   counts toward learning;
/// - another word: it is a new word, often a new typo (`lqeche` → `marché`, erased,
///   then `maeche`). It is corrected like any other, except toward the correction
///   just refused, and it is never learned.
/// Until #1264 any word typed there was kept and learned, so one refusal followed by a
/// typo filled the user dictionary with typos.
///
/// The position key is the text before the word, without trailing whitespace,
/// cut to its last `keyLength` characters:
/// - without trailing whitespace, so erasing the space before the word and typing
///   it again (`la plage` → `la` → `la plagr`) lands on the same key;
/// - the last characters only, because `documentContextBeforeInput` may be a window
///   that ends at the cursor. The window starts further right when the retyped word
///   is longer than the corrected one, but its end, right before the word, is the
///   same.
///
/// Lifetime: RAM only, one document at a time. A new `documentIdentifier` empties
/// it. Nothing here is cleared when the next word starts, which is what made the
/// old `rejectedWords` forget a refusal one keystroke after it was made. A position
/// is forgotten when a backspace erases the text before it: the field emptied and a
/// new message started with the same `Le` is another place, and a key alone would
/// not tell them apart.
///
/// Learning stays behind the #287 guard: this type only ever teaches a word whose own
/// correction the user refused at that position. A tap says so outright and teaches at
/// once (`UserDictionary.learn`); a word typed again is counted toward
/// `UserDictionary.repetitionThreshold`, like a word that was never corrected (#1264).
public final class AutocorrectRejectionMemory {

    /// Characters of the text before a word that identify its position.
    public static let keyLength = 32

    /// Refused positions kept per document. A document with more refusals than
    /// this forgets the oldest, which costs one correction made again.
    public static let capacity = 64

    /// Applied corrections watched for a backspace into them.
    static let watchedCorrections = 8

    /// What to do with the word being committed.
    public enum Decision: Equatable {
        /// Apply the proposed correction.
        case correct
        /// Undo restored this word and the user left it as it was: keep it and learn it.
        case keepAndLearn
        /// The user erased the correction of this very word and typed the word again: keep
        /// it. `countUsage` as below: one place counts once.
        case keepInsisted(countUsage: Bool)
        /// Nothing proposed: keep the word. `countUsage` is false when this exact
        /// word at this exact position was already counted (#872 scenario 13:
        /// erase the space after a word, type `.`, and the word is committed twice),
        /// when the bar was offering corrections for it (#993), and when the correction
        /// of another word was refused here (#1264).
        case keep(countUsage: Bool)
    }

    private struct Applied {
        let key: String
        let typed: String
        let corrected: String
    }

    /// The corrections refused at one position and the words they were made on, lowercased.
    private struct Refusal {
        let key: String
        var typed: Set<String>
        var corrections: Set<String>
        /// Words already counted here. Kept as long as the refusal, so a word committed
        /// elsewhere in between does not make this place count twice.
        var counted: Set<String> = []

        /// Whether `word` was typed here before and its correction refused.
        func isInsistence(_ word: String) -> Bool {
            !typed.isDisjoint(with: Self.forms(of: word))
        }

        /// `word`, and its first word when it is a revision of two (`a laver` →
        /// `à laver`, #980): that one is what sits at the position.
        static func forms(of word: String) -> Set<String> {
            let lowered = word.lowercased()
            return [lowered, String(lowered.prefix { $0 != " " })]
        }
    }

    private var document: String?
    private var applied: [Applied] = []
    private var rejected: [Refusal] = []
    /// Positions restored by Undo, mapped to the restored word. Learned when the
    /// user moves past it unchanged, or replaced by what they commit there instead.
    private var restoredByUndo: [String: String] = [:]
    private var lastCounted: (key: String, word: String)?
    /// Length of the text before each remembered position, whitespace trimmed. A
    /// backspace that leaves less text than that has erased the position.
    private var offsets: [String: Int] = [:]

    public init() {}

    // MARK: - Positions

    /// The position key of a word whose preceding text is `prefix`.
    public static func positionKey(prefix: Substring) -> String {
        String(trimmed(prefix).suffix(keyLength))
    }

    private static func trimmed(_ text: Substring) -> Substring {
        var end = text.endIndex
        while end > text.startIndex, text[text.index(before: end)].isWhitespace {
            end = text.index(before: end)
        }
        return text[..<end]
    }

    /// The word the cursor sits at the end of, and the text before it. Nil when
    /// the context does not END with a word, after a space or a comma for example.
    public static func wordAtCursor(context: String?) -> (prefix: Substring, word: String)? {
        guard let context, !context.isEmpty else { return nil }
        var last = ""
        context.enumerateSubstrings(in: context.startIndex..., options: .byWords) { sub, _, _, _ in
            if let sub { last = sub }
        }
        guard !last.isEmpty, context.hasSuffix(last) else { return nil }
        return (context.dropLast(last.count), last)
    }

    /// False in a host that gives no document identifier: nothing is remembered
    /// from one event to the next there.
    public var remembersRefusals: Bool { document != nil }

    // MARK: - Events

    /// Starts over when the keyboard is editing another document.
    ///
    /// The identifier alone is not enough: Messages empties its field when a
    /// message is sent and keeps the identifier, so the bridge also calls
    /// `documentEmptied` when the host leaves the document empty.
    ///
    /// A nil identifier starts over every time (review of #874). Nothing the
    /// extension sees tells two such fields apart, and sharing refusals between
    /// them keeps and learns typos. Those hosts get no refusal memory at all: a
    /// refused correction is made again, as before #872.
    public func enter(document id: String?) {
        guard id == nil || id != document else { return }
        document = id
        documentEmptied()
    }

    /// The host emptied the document without a backspace from this keyboard: no
    /// remembered position exists any more (risk 3 of #874, a sent message).
    public func documentEmptied() {
        applied.removeAll()
        rejected.removeAll()
        restoredByUndo.removeAll()
        lastCounted = nil
        offsets.removeAll()
    }

    /// Dictus replaced `typed`, after `prefix`, with `corrected`.
    public func correctionApplied(prefix: Substring, typed: String, corrected: String) {
        let key = remember(prefix)
        applied.removeAll { $0.key == key }
        applied.append(Applied(key: key, typed: typed, corrected: corrected))
        if applied.count > Self.watchedCorrections { applied.removeFirst() }
    }

    /// Called after every backspace with the context before and after it. Returns
    /// the correction it took as refused, if the backspace erased at least one
    /// letter of it, at its position. Erasing the space after the word, or the
    /// space before it with the caret moved back, is not a refusal. A nil context
    /// reads as empty.
    @discardableResult
    public func textDeleted(before: String?, after: String?) -> String? {
        let context = after ?? ""
        forgetPositions(beyond: Self.trimmed(Substring(context)).count)
        for (index, correction) in applied.enumerated().reversed() {
            guard let had = Self.lettersAtCaret(of: correction, in: before ?? ""), had > 0,
                  let left = Self.lettersAtCaret(of: correction, in: context), left < had
            else { continue }
            applied.remove(at: index)
            reject(correction.key, typed: correction.typed, correction: correction.corrected)
            return correction.corrected
        }
        return nil
    }

    /// The user tapped Undo: `original` is back after `prefix`. It is learned only
    /// once the user moves past it unchanged; edited, it is another word (#1264).
    public func correctionUndone(prefix: Substring, original: String) {
        let key = remember(prefix)
        let corrected = applied.last { $0.key == key }?.corrected
        applied.removeAll { $0.key == key }
        reject(key, typed: original, correction: corrected)
        restoredByUndo[key] = original
    }

    /// The user tapped the typed word, quoted in slot 0 of the corrections row.
    /// `word` is the word at the caret, `rowWord` the one the row was built for and
    /// `correction` the one the row said a space would write. Returns whether the tap
    /// is taken as a refusal, the word to be learned.
    @discardableResult
    public func typedWordKept(prefix: Substring, word: String, rowWord: String, correction: String? = nil) -> Bool {
        // A caret move does not refresh the row: a row built for another word
        // would refuse, and teach, whatever word the caret now ends (review of #874).
        guard word.lowercased() == rowWord.lowercased() else { return false }
        reject(remember(prefix), typed: word, correction: correction)
        return true
    }

    /// Called before anything is inserted. When a word restored by Undo is still
    /// in place, unchanged, and the caret has left it (a space, a punctuation
    /// mark, a prediction tap's word), the user kept it: it is returned, to be
    /// learned. The word the caret ends on is still being typed and is skipped.
    public func movingOn(context: String?) -> String? {
        guard let context, !restoredByUndo.isEmpty else { return nil }
        var kept: String?
        context.enumerateSubstrings(in: context.startIndex..., options: .byWords) { sub, range, _, stop in
            guard let word = sub, range.upperBound < context.endIndex else { return }
            let key = Self.positionKey(prefix: context[..<range.lowerBound])
            guard let restored = self.restoredByUndo[key],
                  restored.lowercased() == word.lowercased() else { return }
            self.restoredByUndo[key] = nil
            kept = word
            stop = true
        }
        return kept
    }

    /// What to do with `word`, committed after `prefix` by a space, a punctuation
    /// mark or a return. `proposedCorrection` is what the corrector would apply,
    /// nil when it keeps the word. `countable` is false when the caller will not
    /// count the word whatever is decided (autocorrect off, mirror suspect): it is
    /// then not marked as counted, so a later countable commit still counts.
    ///
    /// A proposal that only changes the casing is no proposal, unless
    /// `allowsCasingChange`: the contacts lexicon recases `zofiak` to "Zofiak"
    /// (#873), the trie never recases.
    ///
    /// `offersCorrections` is true when the corrector keeps the word but the bar was
    /// offering corrections for it, a `CorrectionProposal.suggest` (#993). A space then
    /// says nothing about the word, so it is not counted: `arribe` kept twice that way
    /// was learned, and `areibe` then became `arribe`. Only tapping the typed word in
    /// the bar (`typedWordKept`) or undoing a correction (`correctionUndone`) teaches it.
    /// The word whose correction was refused here is the exception: typed again, it counts.
    ///
    /// Where a correction was refused (#1264), the word it was made on is kept, and counted
    /// or, when Undo restored it, learned.
    /// Any other word is corrected, never toward a refused correction, and is neither
    /// learned nor counted when it stays. The caller first passes the corrector's answer
    /// through `withoutRefusals`, which replaces a refused correction by the next best.
    ///
    /// `isTextReplacement` is true when `proposedCorrection` is the phrase of one of the
    /// user's text replacement shortcuts (#1022). It is applied even where a correction
    /// was refused: Apple's keyboard expands a shortcut every time it is typed, however
    /// often it was kept, so one refusal must not turn a shortcut off at that place, nor
    /// teach the shortcut as a word.
    public func commit(
        prefix: Substring,
        word: String,
        proposedCorrection: String?,
        offersCorrections: Bool = false,
        countable: Bool = true,
        allowsCasingChange: Bool = false,
        isTextReplacement: Bool = false
    ) -> Decision {
        let key = Self.positionKey(prefix: prefix)
        let proposes = proposedCorrection.map {
            $0 != word && ($0.lowercased() != word.lowercased() || allowsCasingChange)
        } ?? false

        let refusal = rejected.first { $0.key == key }
        let insists = refusal?.isInsistence(word) == true

        // Whatever is decided below, a restore here has nothing more to teach.
        let restored = restoredByUndo.removeValue(forKey: key)

        if let proposedCorrection, proposes {
            guard let refusal, !isTextReplacement else { return .correct }
            guard insists else {
                let wasRefused = refusal.corrections.contains(proposedCorrection.lowercased())
                return wasRefused ? .keep(countUsage: false) : .correct
            }
            if restored?.lowercased() == word.lowercased() { return .keepAndLearn }
            return .keepInsisted(countUsage: countsOnce(word, at: prefix, countable: countable))
        }

        // Typing the refused word again is a statement about it, whatever the bar offers.
        if !insists, offersCorrections || refusal != nil { return .keep(countUsage: false) }
        return .keep(countUsage: countsOnce(word, at: prefix, countable: countable))
    }

    /// What the refusals at the position after `prefix` say about `word`, typed there
    /// now (#1264). Nil where nothing was refused.
    public func retype(prefix: Substring, word: String) -> AutocorrectRetype? {
        let key = Self.positionKey(prefix: prefix)
        return rejected.first { $0.key == key }.map {
            AutocorrectRetype(isIdentical: $0.isInsistence(word), excluded: $0.corrections)
        }
    }

    /// `retype(prefix:word:)` for the word at the caret, so the suggestion bar previews
    /// what the space bar will do. Decided by position, like it (review of #874).
    public func retype(context: String?) -> AutocorrectRetype? {
        Self.wordAtCursor(context: context).flatMap { retype(prefix: $0.prefix, word: $0.word) }
    }

    /// Whether a correction refused at the position after `prefix` is remembered.
    public func isRejected(prefix: Substring) -> Bool {
        let key = Self.positionKey(prefix: prefix)
        return rejected.contains { $0.key == key }
    }

    // MARK: - Private

    /// Whether `word` counts as one more use: false when it is the last word counted, at
    /// this same place, or when it was ever counted at a place where a correction was refused.
    private func countsOnce(_ word: String, at prefix: Substring, countable: Bool) -> Bool {
        let key = Self.positionKey(prefix: prefix)
        let lowered = word.lowercased()
        if let last = lastCounted, last.key == key, last.word == lowered { return false }
        let refused = rejected.firstIndex { $0.key == key }
        if let refused, rejected[refused].counted.contains(lowered) { return false }
        if countable {
            lastCounted = (remember(prefix), lowered)
            if let refused { rejected[refused].counted.insert(lowered) }
        }
        return true
    }

    /// How many letters of the corrected word sit right before the caret, at its
    /// position (trailing whitespace ignored). Nil when the caret is elsewhere.
    private static func lettersAtCaret(of correction: Applied, in context: String) -> Int? {
        let text = trimmed(Substring(context))
        let letters = Array(correction.corrected)
        for kept in stride(from: letters.count, through: 0, by: -1) {
            let fragment = String(letters[0..<kept])
            guard text.hasSuffix(fragment) else { continue }
            if positionKey(prefix: text.dropLast(fragment.count)) == correction.key { return kept }
        }
        return nil
    }

    /// The key of the position after `prefix`, with its offset noted for erasure.
    private func remember(_ prefix: Substring) -> String {
        let key = Self.positionKey(prefix: prefix)
        offsets[key] = Self.trimmed(prefix).count
        // Every counted word notes an offset; keep only the ones still referenced.
        if offsets.count > Self.capacity + Self.watchedCorrections + 1 {
            let referenced = Set(rejected.map(\.key) + applied.map(\.key) + restoredByUndo.keys + [key])
            offsets = offsets.filter { referenced.contains($0.key) }
        }
        return key
    }

    private func forgetPositions(beyond reach: Int) {
        let erased = Set(offsets.filter { $0.value > reach }.keys)
        guard !erased.isEmpty else { return }
        applied.removeAll { erased.contains($0.key) }
        rejected.removeAll { erased.contains($0.key) }
        for key in erased {
            restoredByUndo[key] = nil
            offsets[key] = nil
        }
        if let last = lastCounted, erased.contains(last.key) { lastCounted = nil }
    }

    /// Adds a refusal at `key` to those already there: once `trouce` → `trouvé` and
    /// `troce` → `trouve` are both refused, neither comes back for a third word.
    private func reject(_ key: String, typed: String, correction: String?) {
        var refusal = rejected.first { $0.key == key } ?? Refusal(key: key, typed: [], corrections: [])
        refusal.typed.formUnion(Refusal.forms(of: typed))
        if let correction { refusal.corrections.insert(correction.lowercased()) }
        rejected.removeAll { $0.key == key }
        rejected.append(refusal)
        // Every restored word sits at a refused position, so evicting the oldest
        // refusal with its restore keeps both within `capacity`.
        if rejected.count > Self.capacity { restoredByUndo[rejected.removeFirst().key] = nil }
    }
}
