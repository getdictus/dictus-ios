// DictusCore/Sources/DictusCore/SpokenNumbers/SpokenNumberParser.swift
// Reads a run of number words as one or more cardinals (#1068).
import Foundation

/// One cardinal read from consecutive number words: "vingt et un" is one piece of value 21
/// over three words; "deux trois" is two pieces.
struct SpokenNumberPiece: Equatable {
    let value: Int
    /// Word indices in the sentence, end excluded.
    let range: Range<Int>
}

/// Splits a run of number words into cardinals, greedily: each piece takes as many words as
/// still make one well-formed number, and the next piece starts where that stops.
///
/// WHY greedy splitting rather than one value per run: speech engines that write numbers in
/// words (Nemotron) leave out the hyphens and the commas, so a phone number arrives as
/// "zéro six douze trente-quatre", and "vingt-trois, vingt-quatre" as "vingt trois vingt
/// quatre". A number never follows a smaller one of the same order ("douze trente", "deux
/// trois"), which is exactly where a piece ends.
struct SpokenNumberParser {

    let lexicon: SpokenNumberLexicon
    let isFrench: Bool
    /// The lowercased words of the sentence.
    let words: [String]

    private func word(_ index: Int) -> String? {
        index < words.count ? words[index] : nil
    }

    /// The pieces of the run `start..<end`. Stops early, and returns what it has, at a word
    /// that cannot start a piece (a joiner left over, as in "deux et trois").
    func pieces(in run: Range<Int>) -> [SpokenNumberPiece] {
        var pieces: [SpokenNumberPiece] = []
        var index = run.lowerBound
        while index < run.upperBound, let piece = number(at: index, limit: run.upperBound) {
            pieces.append(piece)
            index = piece.range.upperBound
        }
        return pieces
    }

    // MARK: - Grammar

    /// A full cardinal: groups below a thousand, each optionally followed by a scale word
    /// smaller than the previous one ("deux millions trois cent mille quatre").
    private func number(at start: Int, limit: Int) -> SpokenNumberPiece? {
        var total = 0
        var index = start
        var lastScale = Int.max
        while index < limit {
            let group = belowThousand(at: index, limit: limit)
            let afterGroup = group?.end ?? index
            if afterGroup < limit, let scaleWord = word(afterGroup), let scale = lexicon.scales[scaleWord], scale < lastScale {
                total += (group?.value ?? 1) * scale
                lastScale = scale
                index = afterGroup + 1
                continue
            }
            if let group {
                // A group below a thousand after a scale must be smaller than it, which it
                // always is; it ends the number either way.
                total += group.value
                index = group.end
            }
            break
        }
        guard index > start else { return nil }
        return SpokenNumberPiece(value: total, range: start..<index)
    }

    /// 0 to 999: "[unit] cent [below hundred]", or a value below a hundred.
    private func belowThousand(at start: Int, limit: Int) -> (value: Int, end: Int)? {
        var value = 0
        var index = start
        if let multiplier = hundredMultiplier(at: start, limit: limit) {
            value = multiplier.value * 100
            index = multiplier.end
            // English "one hundred and five".
            if !isFrench, index + 1 < limit, word(index) == lexicon.joiner,
               let rest = belowHundred(at: index + 1, limit: limit) {
                return (value + rest.value, rest.end)
            }
            if let rest = belowHundred(at: index, limit: limit) {
                return (value + rest.value, rest.end)
            }
            return (value, index)
        }
        return belowHundred(at: start, limit: limit)
    }

    /// "cent" alone (French), "<unit> cent(s)", English "<1–99> hundred" ("nineteen hundred").
    private func hundredMultiplier(at start: Int, limit: Int) -> (value: Int, end: Int)? {
        guard let first = word(start) else { return nil }
        if lexicon.hundreds.contains(first) { return isFrench ? (1, start + 1) : nil }
        guard let prefix = belowHundred(at: start, limit: limit),
              prefix.end < limit, let next = word(prefix.end), lexicon.hundreds.contains(next) else {
            return nil
        }
        // French says "deux cents" but never "vingt cents"; English says both.
        let allowed = isFrench ? (2...9).contains(prefix.value) && prefix.end == start + 1 : (1...99).contains(prefix.value)
        return allowed ? (prefix.value, prefix.end + 1) : nil
    }

    /// 0 to 99.
    private func belowHundred(at start: Int, limit: Int) -> (value: Int, end: Int)? {
        guard start < limit, let first = word(start) else { return nil }
        if isFrench, first == "quatre", start + 1 < limit, let next = word(start + 1), next == "vingt" || next == "vingts" {
            return tensFollowers(of: 80, at: start + 2, limit: limit)
        }
        if let tens = lexicon.tens[first] {
            return tensFollowers(of: tens, at: start + 1, limit: limit)
        }
        if let teen = lexicon.teens[first] {
            // French "dix sept", "dix-huit", "dix neuf".
            if isFrench, teen == 10, start + 1 < limit, let unit = word(start + 1).flatMap({ lexicon.units[$0] }), (7...9).contains(unit) {
                return (17 + unit - 7, start + 2)
            }
            return (teen, start + 1)
        }
        if let unit = lexicon.units[first] {
            return (unit, start + 1)
        }
        return nil
    }

    /// What may follow a tens word: a unit ("vingt-trois"), "et un" ("vingt et un", "nonante et
    /// un"), and in French after 60 and 80 a teen ("soixante-dix-huit", "quatre-vingt-onze").
    private func tensFollowers(of tens: Int, at index: Int, limit: Int) -> (value: Int, end: Int) {
        guard index < limit, let next = word(index) else { return (tens, index) }
        if isFrench, tens == 60 || tens == 80 {
            if let teen = belowHundred(at: index, limit: limit), (10...19).contains(teen.value), lexicon.teens[next] != nil {
                return (tens + teen.value, teen.end)
            }
            if tens == 60, next == lexicon.joiner, index + 1 < limit, word(index + 1) == "onze" {
                return (71, index + 2)
            }
        }
        // Not after "quatre-vingt", whose last word is worth 20 and not 80.
        if isFrench, next == lexicon.joiner, lexicon.tens[words[index - 1]] == tens, index + 1 < limit,
           let after = word(index + 1), after == "un" || after == "une" {
            return (tens + 1, index + 2)
        }
        if let unit = lexicon.units[next], (1...9).contains(unit) {
            return (tens + unit, index + 1)
        }
        return (tens, index)
    }
}
