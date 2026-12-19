// DictusCore/Sources/DictusCore/SpatialDecoder/SpatialCorrection.swift
import CoreGraphics
import Foundation

/// The space bar's question to the spatial decoder (#1011), for one word as the document
/// has it: its case, its elided clitic ("J'aa"), and the taps that typed it.
public enum SpatialCorrection {
    /// The taps of one word and the keys they were made on.
    public struct Input: Equatable {
        public var taps: [CGPoint]
        /// The centres the taps are read with: the stock keys, or Adaptive touch's personal
        /// ones (#1014).
        public var keys: SpatialDecoder.Keys
        /// With personal centres in `keys`, the stock ones: what space puts in must clear
        /// these by the margin too (Hex's `decoderBaselineKeys`). Nil reads `keys` alone.
        public var baseline: SpatialDecoder.Keys?

        public init(taps: [CGPoint], keys: SpatialDecoder.Keys, baseline: SpatialDecoder.Keys? = nil) {
            self.taps = taps
            self.keys = keys
            self.baseline = baseline
        }
    }

    /// What the rest of the engine knows about the word.
    public struct Facts: Equatable {
        /// The word is a word already (the trie, the user's words): the margin is higher.
        public var isKnown: Bool
        /// The user taught the keyboard this word: the decoder is not asked (ADR 0004).
        public var isLearned: Bool
        /// The trie's correction from the letters, when it has one.
        public var trieCorrection: String?
        /// The trie's candidates, best first, lowercase and without the apostrophe prefix,
        /// when it kept the word too (#1265): they spell the decoder's reading
        /// (`spelling(of:after:ranking:model:)`).
        public var trieRanking: [String]

        public init(isKnown: Bool, isLearned: Bool, trieCorrection: String? = nil, trieRanking: [String] = []) {
            self.isKnown = isKnown
            self.isLearned = isLearned
            self.trieCorrection = trieCorrection
            self.trieRanking = trieRanking
        }
    }

    /// Whether the decoder should read `word` as a word already (`Facts.isKnown`): the
    /// dictionary has it, or the trie's correction has the same letters, accents and case
    /// aside (#1261). `visualisee` is `visualisée` once its accent is back; read as unknown, a tap
    /// near the r made it `visualiser`, a commoner sibling in the word-pair model, and the
    /// accent the trie restored was lost. Known, the decoder changes it only on its larger
    /// margin, as it would `visualisée` typed with its accent.
    public static func isKnown(_ word: String, dictionaryKnows: Bool, trieCorrection: String?) -> Bool {
        if dictionaryKnows { return true }
        guard let trieCorrection else { return false }
        return SpatialDecoder.withoutAccents(trieCorrection.lowercased())
            == SpatialDecoder.withoutAccents(word.lowercased())
    }

    public struct Result: Equatable {
        /// What replaces the word, in the document's case ("J'ai", "Je pense").
        public var correction: String
        /// The other readings that beat the word, for the bar.
        public var alternatives: [String]
        /// The letters are the decoder's and the accents the trie's (#1265): the accent
        /// rules then have their say on it, as on a word the trie corrects.
        public var isSpelledByTrie = false
    }

    /// `reading`, the decoder's, in the accents the trie ranks first for the same letters,
    /// when the word before says nothing of them (#1265).
    ///
    /// WHY: the taps cannot tell `marche` from `marché`, whose é is typed on the e key. What
    /// is left is the word pair, and without one the bare frequency in Google Books, where
    /// `marché` is the commoner: `que lqeche` gave `marché` although the trie ranks `marche`
    /// first. After `au`, the model has the pair `au marché`, and the decoder's spelling
    /// stands: that is the evidence the trie's n-grams may lack.
    static func spelling(of reading: String, after previous: String?, ranking: [String], model: SpatialDecoderModel) -> String {
        guard !reading.contains(" "), !(previous.map { model.hasPair($0, reading) } ?? false) else { return reading }
        let letters = SpatialDecoder.withoutAccents(reading)
        return ranking.first { SpatialDecoder.withoutAccents($0) == letters } ?? reading
    }

    /// The decoder's replacement for `word`, or nil to leave the word to the rest of the
    /// engine. `input.taps` holds one point per character of `word`. The decoder reads the
    /// word before as context (`decide(context: true)`, #1109).
    ///
    /// When the trie corrects the word too, to another word, the decoder scores the trie's
    /// correction on the same taps and keeps whichever costs less. A correction it cannot
    /// score (more than one edit away, two words, a word its model lacks) stays the trie's:
    /// on Pierre's device sessions the trie was right in most such cases ("sats" -> "sais",
    /// "orzt" -> "est"), and the decoder's strength is where the trie keeps the word.
    ///
    /// Except when the decoder's reading keeps every letter typed and the trie's does not
    /// (`keepsTheLetters`): "Jaihate" is "J'ai hâte" with a space, an apostrophe and an
    /// accent put in, where the trie changed three letters to write "Lainage" (Pierre's
    /// device session of 2026-11-23). The decoder then needs no score of the trie's word.
    public static func correct(
        _ word: String,
        previousWord: String?,
        input: Input,
        with decoder: SpatialDecoder,
        facts: Facts
    ) -> Result? {
        let (isKnown, isLearned) = (facts.isKnown, facts.isLearned)
        guard !isLearned, input.taps.count == word.count else { return nil }
        let chars = Array(word)
        // A capital inside the word (an acronym, "iPhone") is not the decoder's to read.
        guard chars.dropFirst().allSatisfy({ !$0.isUppercase }) else { return nil }
        let lowered = Array(word.lowercased())
        guard lowered.count == chars.count else { return nil }
        // Google Books keeps most elisions whole ("j'ai", "qu'il", "c'est") and splits off
        // "l'" and "d'" ("l'" + "homme"). So a word after a clitic the model has on its own
        // is read alone, with the clitic as the word before; any other word is read whole,
        // its apostrophes left out of the taps for the search to put back for free.
        let apostrophe = lowered.lastIndex(of: "'")
        var clitic = ""
        var tapRange = 0..<lowered.count
        if let apostrophe, apostrophe + 1 < lowered.count,
           decoder.model.contains(String(lowered[...apostrophe])) {
            clitic = String(chars[...apostrophe])
            tapRange = (apostrophe + 1)..<lowered.count
        }
        let readFrom = Array(tapRange)
        let kept = readFrom.filter { lowered[$0] != "'" }
        guard kept.count >= 2 else { return nil }
        let literal = String(lowered[tapRange])
        let previous = clitic.isEmpty ? previousWord?.lowercased() : clitic.lowercased()
        let taps = kept.map { input.taps[$0] }
        let typed = String(kept.map { lowered[$0] })
        guard var decision = decoder.decide(
            taps: taps, typed: typed, literal: literal, previous: previous, literalIsValid: isKnown, keys: input.keys,
            context: true
        ) else { return nil }
        if let baseline = input.baseline, let personal = decision.replacement {
            // Adaptive touch (#1014), as Hex has it: the personal centres rank the readings,
            // and never make a correction the keyboard wouldn't make without them. What space
            // puts in is a reading the stock centres also clear by the margin, else their own
            // decision.
            func clears(_ reading: String) -> Bool? {
                decoder.replaces(with: reading, taps: taps, typed: typed, literal: literal, previous: previous,
                                 literalIsValid: isKnown, keys: baseline)
            }
            switch clears(personal) {
            case true?:
                break
            case false?:
                decision.replacement = decision.readings.lazy.map(\.text).first { $0 != personal && clears($0) == true }
            case nil:
                decision.replacement = decoder.decide(
                    taps: taps, typed: typed, literal: literal, previous: previous, literalIsValid: isKnown, keys: baseline,
                    context: true
                )?.replacement
            }
        }
        guard let replacement = decision.replacement,
        // A change of accents alone is the accent rules' to make (#1000, #1008), which know
        // French grammar the word-pair model does not; and an accent typed with the accent
        // key was meant ("sôt" is "sont", never "sot").
        SpatialDecoder.withoutAccents(replacement) != SpatialDecoder.withoutAccents(literal) else { return nil }

        if let trie = facts.trieCorrection?.lowercased(), trie != clitic.lowercased() + replacement,
           !keepsTheLetters(replacement, typed: literal) || keepsTheLetters(trie, typed: String(lowered)) {
            // The trie's word in the decoder's terms: what follows the same clitic.
            // Weighed as `decide` ranked its own readings (#1109): the word before decides
            // between "bien" and the trie's "vie", a closer key, after "plutôt".
            let trieWord = String(trie.dropFirst(clitic.count))
            guard trie.hasPrefix(clitic.lowercased()),
                  let best = decision.readings.first(where: { $0.text == replacement }),
                  let rival = decoder.cost(of: trieWord, taps: taps, previous: previous, keys: input.keys),
                  decoder.contextRank(of: best.text, cost: best.cost, previous: previous)
                    < decoder.contextRank(of: trieWord, cost: rival, previous: previous) else { return nil }
        }

        let capitalised = chars.first?.isUppercase == true
        func display(_ reading: String) -> String {
            let whole = clitic + reading
            guard capitalised, let first = whole.first else { return whole }
            return first.uppercased() + whole.dropFirst()
        }
        let spelled = spelling(of: replacement, after: previous, ranking: facts.trieRanking, model: decoder.model)
        let others = decision.readings.map(\.text).filter { $0 != replacement && $0 != spelled }
        let alternatives = (spelled == replacement ? others : [replacement] + others).map(display)
        return Result(correction: display(spelled), alternatives: alternatives, isSpelledByTrie: spelled != replacement)
    }

    /// Whether `reading` is the letters of `typed`, in order, with nothing but spaces,
    /// apostrophes and accents put in ("jaihate" -> "j'ai hâte"), or with the one tap
    /// between its two words read as the space it was meant for ("jainhate" ->
    /// "j'ai hâte", the n just above the space bar). No letter the typist meant is changed.
    static func keepsTheLetters(_ reading: String, typed: String) -> Bool {
        func letters(_ text: Substring) -> String {
            SpatialDecoder.withoutAccents(String(text)).lowercased().filter(\.isLetter)
        }
        let typedLetters = letters(typed[...])
        if letters(reading[...]) == typedLetters { return true }
        let words = reading.split(separator: " ")
        guard words.count == 2 else { return false }
        let (left, right) = (letters(words[0]), letters(words[1]))
        return typedLetters.count == left.count + right.count + 1
            && typedLetters.hasPrefix(left) && typedLetters.hasSuffix(right)
    }
}
