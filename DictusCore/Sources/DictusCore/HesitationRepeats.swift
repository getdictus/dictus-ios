// DictusCore/Sources/DictusCore/HesitationRepeats.swift
// Takes the repeats of a hesitation out of a dictation: "le le chat" (#1378).
import Foundation

/// The pass after `HesitationSounds`: "le le chat" → "le chat", "de la de la maison" →
/// "de la maison".
///
/// It drops a copy of the one to three words just before it, whatever the capitals, when only
/// spaces separate the two. A comma, any other mark, a quote, a bracket or a line break between
/// them keeps both. It never adds a word.
///
/// In doubt the text stays: a repeat left in is a small fault, a lost word is not. A noun, a verb
/// or an adjective can always be doubled on purpose (« un café café », « ceux qui restent
/// restent »), so a repeat goes only when it is made of small grammar words, its last word leaves the
/// phrase unfinished (« le », « de la », « on va »), and a word follows. See "What is hesitated".
///
/// Only in French and English: "die die" is right in German.
///
/// It runs in DictusApp for every dictation, with no switch (`DictationTranscript.withoutHesitations`).
public enum HesitationRepeats {

    /// `text` without its hesitation repeats.
    ///
    /// - Parameter protecting: UTF-8 ranges of `text` to leave as written: what the custom
    ///   vocabulary wrote.
    public static func collapsed(_ text: String, languageCode: String?, protecting: [Range<Int>] = []) -> String {
        guard let language = SpokenNumbers.Language(code: languageCode) else { return text }
        let pieces = pieces(of: text, protecting: protecting)
        var kept: [Piece] = []
        for (index, piece) in pieces.enumerated() {
            kept.append(piece)
            let upcoming = pieces[(index + 1)...]
            for size in 1...3 where isCopy(kept, size: size) && isHesitated(kept, size: size, upcoming: upcoming, language: language) {
                // The first copy stays, with the marks that followed the last one.
                kept.removeLast(size)
                kept[kept.count - 1].marks = piece.marks
                break
            }
        }
        guard kept.count < pieces.count else { return text }
        return kept.map { $0.gap + $0.word + $0.marks }.joined()
    }

    // MARK: - The text in pieces

    /// A run of characters without a space, and the spaces before it.
    private struct Piece {
        let gap: String
        /// Letters, apostrophes and hyphens ("c'est"), or the whole run when it is anything else.
        let word: String
        /// The punctuation attached after the word.
        var marks: String
        /// The word to compare, lowercased. Nil for a run that no repeat may include: a number in
        /// digits, a symbol, an opening quote, a word of the custom vocabulary.
        let spoken: String?

        var isCapitalized: Bool { word.first?.isUppercase == true }
        /// Whether a sentence may open after it: it ends with a stop ("V2."), or it is a mark alone ("»", "-").
        var endsSentence: Bool {
            let run = word + marks
            let end = run.reversed().prefix { !$0.isLetter && !$0.isNumber }
            return end.count == run.count || end.contains { ".!?…:".contains($0) }
        }
    }

    private static func pieces(of text: String, protecting: [Range<Int>]) -> [Piece] {
        var pieces: [Piece] = []
        var rest = text[...]
        var offset = 0
        while !rest.isEmpty {
            let gap = rest.prefix(while: \.isWhitespace)
            let run = rest.dropFirst(gap.count).prefix { !$0.isWhitespace }
            let start = offset + gap.utf8.count
            offset = start + run.utf8.count
            rest = rest[run.endIndex...]

            let word = run.prefix { $0.isLetter || "'’-‐‑".contains($0) }
            let marks = run[word.endIndex...]
            let isWord = word.first?.isLetter == true && marks.allSatisfy { ",;:.!?…»”\")]".contains($0) }
                && !protecting.contains { $0.overlaps(start..<offset) }
            pieces.append(Piece(
                gap: String(gap),
                word: String(isWord ? word : run),
                marks: isWord ? String(marks) : "",
                spoken: isWord ? word.lowercased().replacingOccurrences(of: "’", with: "'") : nil
            ))
        }
        return pieces
    }

    /// Whether the last `size` pieces say again the `size` before them, with only spaces between.
    private static func isCopy(_ kept: [Piece], size: Int) -> Bool {
        let both = kept.suffix(2 * size)
        return both.count == 2 * size
            && both.prefix(size).map(\.spoken) == both.suffix(size).map(\.spoken)
            && both.allSatisfy { $0.spoken != nil }
            && both.dropLast().allSatisfy(\.marks.isEmpty)
            && !both.dropFirst().contains { $0.gap.contains(where: \.isNewline) }
    }

    // MARK: - What is hesitated

    /// Whether the repeat that ends `kept` cannot be what the user meant to say.
    private static func isHesitated(_ kept: [Piece], size: Int, upcoming: ArraySlice<Piece>, language: SpokenNumbers.Language) -> Bool {
        let first = Array(kept.suffix(2 * size).prefix(size))
        let second = Array(kept.suffix(size))
        let words = first.compactMap(\.spoken)
        let earlier = kept.dropLast(2 * size).suffix(2).map { $0.spoken ?? "" }
        let before = kept.dropLast(2 * size).last

        // The copies before this one were kept: so is this one. « On chante la la la la pour rire ».
        if (1...size).contains(where: { isCopy(kept.dropLast(), size: $0) }) { return false }
        // Before a mark or the end, nothing was left unfinished: « ta ta ta, pas si vite », "oh my my", « le le » in quotes.
        guard let next = follower(of: words, last: second[size - 1], upcoming: upcoming) else { return false }
        // A word cut short: « para- para- parachutiste ».
        if size == 1, words[0].hasSuffix("-") { return true }
        if isName(first, second, before: before) { return false }
        // The word right after may be a third copy: « et un et un et un gâteau » counts.
        if [next, upcoming.first ?? next].contains(where: { hasNumber(words, earlier: earlier, before: before, next: $0, language: language) }) {
            return false
        }
        // "on and on and on", "you and I | you and I know": a chain or a pair, not a restart.
        if words.dropFirst().contains(where: ["and", "or", "et", "ou"].contains) { return false }
        guard language == .french else {
            // "Oh my my", "My my how tall you are".
            if words == ["my"], earlier.last == "oh" || before?.endsSentence != false { return false }
            // Not "back to the back to the wall".
            return englishUnfinished.contains(words[size - 1]) && words.allSatisfy(englishUnfinished.union(englishInside).contains)
        }
        if size == 1 { return frenchUnfinished.contains(words[0]) && !isFrenchGrammar(words[0], earlier: earlier, next: next) }
        return isUnfinishedFrench(words, before: before, next: next)
    }

    /// The word after the repeat, and after its third and fourth copies: "la la la la", "de la de la
    /// de la". Nil when a mark, a line break or the end comes first.
    private static func follower(of words: [String], last: Piece, upcoming: ArraySlice<Piece>) -> Piece? {
        var last = last
        for (offset, piece) in upcoming.enumerated() {
            guard last.marks.isEmpty, piece.word.contains(where: { $0.isLetter || $0.isNumber }),
                  !piece.gap.contains(where: \.isNewline) else { return nil }
            guard words[offset % words.count] == piece.spoken else { return piece }
            last = piece
        }
        return nil
    }

    /// « de la », « je viens de », « on va », « un petit ».
    private static func isUnfinishedFrench(_ words: [String], before: Piece?, next: Piece) -> Bool {
        let last = words[words.count - 1], previous = words[words.count - 2]
        if oneWords.contains(previous), words.count == 2, adjectivesBeforeNoun.contains(last) { return true }
        // Around a noun or a full verb, two phrases can meet: « la main dans la main dans la rue », « de plus en plus en retard ».
        guard words.allSatisfy(frenchUnfinished.union(frenchSubjects).union(frenchAuxiliaries).union(frenchInside).contains) else { return false }
        if oneWords.contains(last) { return frenchUnfinished.contains(previous) }
        if linkWords.contains(last), oneWords.contains(previous) { return false } // « un par un par ordre de taille »
        if words == ["que", "ce"] { return false } // « il faut que ce que ce garçon dit soit vrai »
        if frenchUnfinished.contains(last) { return true }
        // « là où il est il est bien », « tu peux tu peux pas », « ça va ça va »: two clauses.
        return frenchAuxiliaries.contains(last) && (frenchSubjects.contains(previous) || previous == "y" && last == "a")
            && !(previous == "ça" && last == "va") && next.spoken != "pas" && !clauseOpeners.contains(before?.spoken ?? "")
    }

    /// Any number word, "un" and "une" beside one, and "un" where no article can be: « le score de un un ».
    private static func hasNumber(_ words: [String], earlier: [String], before: Piece?, next: Piece, language: SpokenNumbers.Language) -> Bool {
        let lexicon = SpokenNumberLexicon.lexicon(for: language)
        func isNumber(_ word: String) -> Bool {
            !oneWords.contains(word) && word.split(separator: "-").contains { lexicon.isNumberWord(String($0)) }
        }
        if words.contains(where: isNumber) { return true }
        // « un », and « et un » as in « vingt et un et un ».
        guard words.allSatisfy(oneWords.union(["et"]).contains), oneWords.contains(words[words.count - 1]) else { return false }
        // « vingt et un | un ami », with the numbers left in words.
        if earlier.count == 2, earlier[1] == "et", isNumber(earlier[0]) { return true }
        return isNoArticle(next: next) || ["de", "le", "la", "du", "au", "numéro", "un", "une"].contains(before?.spoken ?? "")
            || [before, next].contains { $0?.word.contains(where: \.isNumber) == true || isNumber($0?.spoken ?? "") }
    }

    /// "The The", « je parle de De Gaulle », « il joue dans Dans la maison ». The English "I" is no name.
    private static func isName(_ first: [Piece], _ second: [Piece], before: Piece?) -> Bool {
        func isNameLike(_ piece: Piece) -> Bool {
            piece.isCapitalized && piece.spoken != "i" && piece.spoken?.hasPrefix("i'") != true
        }
        if isNameLike(second[0]) { return true }
        let opensSentence = before?.endsSentence != false || first[0].gap.contains(where: \.isNewline)
        return isNameLike(first[0]) && !second[0].isCapitalized && !opensSentence
    }

    /// « il a eu un un en dictée », « on chante la la la jusqu'à midi »: no article stands before a preposition.
    private static func isNoArticle(next: Piece) -> Bool {
        let word = next.spoken ?? ""
        return linkWords.contains(word) || ["dans", "chez", "pour", "avec", "avant", "après", "contre", "jusqu'à"].contains(word)
    }

    /// The unfinished words whose double is right in one construction.
    private static func isFrenchGrammar(_ word: String, earlier: [String], next: Piece) -> Bool {
        let previous = earlier.last ?? ""
        switch word {
        case "en": return next.spoken?.hasSuffix("ant") == true // « en en parlant »
        case "qui": return previous == "c'est" // « c'est qui qui vient ? »
        case "de": return next.spoken == "gaulle" // « les mémoires de de Gaulle »
        case "ce": return previous == "sur" // « sur ce ce sera tout »
        case "la": // « oh la la », « tra la la », « fa sol la la », « joue un la la prochaine fois »
            return isNoArticle(next: next) || next.spoken == "land" || ["oh", "ah", "ho", "ouh", "tra", "sol", "un", "le"].contains(previous)
        case "c'est" where previous == "que": // « ce que c'est | c'est facile », but « parce que c'est c'est » hesitates
            return earlier.count == 2 && ["ce", "est-ce", "qu'est-ce"].contains(earlier[0])
        case "c'est", "j'ai": return clauseOpeners.contains(previous) // « tout ce que j'ai | j'ai dû le payer »
        default: return false
        }
    }

    /// French words that call for the next one: no clause ends with them. Words that can end one
    /// are left out, whatever their use: « pour », « avec », « avant », « donc », « est », « nous ».
    private static let frenchUnfinished = words("""
        le la les un une des du de au aux à en dans sur par chez et ou que qui je tu il ils on ne me te se \
        ce cet cette ces mon ma mes ta tes sa ses \
        c'est j'ai qu'on qu'il qu'ils qu'elle qu'elles qu'un qu'une d'un d'une
        """)

    /// The same in English, where a preposition can end a clause: "the place I come from from time to time".
    private static let englishUnfinished = words("""
        the a an and i we they my your i'm i've i'll i'd it's we're we've we'll they're they've they'll you're you've you'll he's she's
        """)

    /// Allowed inside a group, never as its last word: « je viens de », « parce que », "in the".
    private static let frenchInside = words("y viens vient faut parce est-ce")
    private static let englishInside = words("to of in on at for with from by is are was it he she you this that")

    /// Unfinished words that also link a word to itself: « petit à petit ».
    private static let linkWords = words("à en et ou par sur de")

    private static let oneWords = words("un une")

    private static let frenchSubjects = words("je tu il elle on nous vous ils elles ça qui")

    /// Verbs that call for another one, right after their subject: « il peut », « on est ».
    private static let frenchAuxiliaries = words("""
        ai as a avons avez ont m'as m'a t'as t'a suis es est sommes êtes sont vais vas va allons allez vont \
        peux peut pouvons pouvez peuvent pourrais pourrait dois doit devons devez doivent devrais devrait
        """)

    /// The words after which the first copy is a clause of its own: « quand on est on est ».
    private static let clauseOpeners = words("si quand lorsque où que qui comme comment dès")

    private static let adjectivesBeforeNoun = words("petit petite grand grande gros grosse beau bel belle bon bonne vieux vieil vieille nouveau nouvel nouvelle")

    private static func words(_ list: String) -> Set<String> {
        Set(list.split(whereSeparator: \.isWhitespace).map(String.init))
    }
}
