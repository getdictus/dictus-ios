// DictusCore/Sources/DictusCore/SpokenNumbers/SpokenNumberRules.swift
// The rewrite itself: which spans convert, and the small rules for dates, times, decimals,
// percents and phone numbers (#1068).
import Foundation

/// One pass over a sentence, left to right. At each word it tries, in order, a French "premier"
/// before a month, an English date after its month, then a span of number words; anything else
/// is copied as written.
struct SpokenNumberRules {

    let sentence: SpokenNumberSentence
    let lexicon: SpokenNumberLexicon
    let isFrench: Bool

    /// Built once per sentence: every span the pass parses reads the same word keys, and
    /// rebuilding them per span made a number-heavy transcript quadratic.
    private let parser: SpokenNumberParser

    init(sentence: SpokenNumberSentence, lexicon: SpokenNumberLexicon, isFrench: Bool) {
        self.sentence = sentence
        self.lexicon = lexicon
        self.isFrench = isFrench
        self.parser = SpokenNumberParser(lexicon: lexicon, isFrench: isFrench, words: sentence.words.map(\.key))
    }

    private var words: [SpokenNumberSentence.Word] { sentence.words }

    /// A rewrite of the words from an index up to `end` (excluded).
    private struct Rewrite {
        let end: Int
        let text: String
    }

    /// The rewritten sentence, and how far the text after each rewrite moved: `end` is where the
    /// rewritten words ended in the original, in UTF-8, and `shift` the total move from there.
    func rewritten() -> (text: String, shifts: [(end: Int, shift: Int)]) {
        var output = ""
        var shifts: [(end: Int, shift: Int)] = []
        var offset = 0
        var index = 0
        while index < words.count {
            let rewrite = firstOfMonth(at: index) ?? englishDate(at: index) ?? span(at: index)
            let end = rewrite?.end ?? index + 1
            let original = sentence.original(index..<end)
            output += words[index].gapBefore + (rewrite?.text ?? original)
            offset += words[index].gapBefore.utf8.count + original.utf8.count
            if let rewrite, rewrite.text != original { shifts.append((offset, output.utf8.count - offset)) }
            index = end
        }
        return (output + sentence.trailing, shifts)
    }

    // MARK: - Spans

    /// The end of the run of number words starting at `start`: words joined by spaces or one
    /// hyphen, with the joiner allowed between two number words ("vingt et un").
    private func spanEnd(from start: Int) -> Int {
        var end = start + 1
        while end < words.count, sentence.joinsNumber(end) {
            let key = words[end].key
            if lexicon.isNumberWord(key) {
                end += 1
            } else if key == lexicon.joiner, end + 1 < words.count, sentence.joinsNumber(end + 1),
                      lexicon.isNumberWord(words[end + 1].key) {
                end += 2
            } else {
                break
            }
        }
        return end
    }

    /// The cardinals of the run starting at `start`, without the one that begins an ordinal.
    private func pieces(from start: Int) -> [SpokenNumberPiece] {
        let pieces = allPieces(from: start)
        guard let last = pieces.last, beginsOrdinal(last) else { return pieces }
        return Array(pieces.dropLast())
    }

    private func allPieces(from start: Int) -> [SpokenNumberPiece] {
        guard start < words.count, lexicon.isNumberWord(words[start].key) else { return [] }
        return parser.pieces(in: start..<spanEnd(from: start))
    }

    /// Whether `piece` begins a compound ordinal, which stays in words (#1466): "twenty-first",
    /// « vingt et unième », « deux cent cinquantième », "one hundred and first". Not « vingt
    /// premiers », nor "fifteen first prizes", nor "twenty second" with a space, a duration.
    private func beginsOrdinal(_ piece: SpokenNumberPiece) -> Bool {
        let end = piece.range.upperBound
        let last = words[end - 1].key
        let isTens = lexicon.tens[last] != nil
        let isRound = lexicon.hundreds.contains(last) || lexicon.scales[last] != nil
        let hasJoiner = end < words.count && words[end].key == lexicon.joiner && sentence.joinsNumber(end)
        let index = hasJoiner ? end + 1 : end
        guard index < words.count, sentence.joinsNumber(index) else { return false }
        let isHyphenated = words[index].gapBefore == "-"
        var word = words[index].key
        // « les vingt-cinquièmes rencontres », but « vingt centièmes » is a fraction.
        if isFrench, isHyphenated, word.hasSuffix("s") { word.removeLast() }
        guard let ordinal = lexicon.ordinals[word] else { return false }
        // "twenty first-class tickets": the ordinal belongs to the word a hyphen ties it to.
        if !isHyphenated, index + 1 < words.count, words[index + 1].gapBefore == "-" { return false }
        if hasJoiner {
            guard isFrench else { return isRound }
            return (isTens && ordinal == 1) || (last == "soixante" && ordinal == 11)
        }
        if word == "second", !isHyphenated { return false }
        if isRound || ordinal >= 100 { return true }
        if isTens {
            // After 60 and 80 French goes on to 19: « soixante-dixième », « quatre-vingt-onzième ».
            return ordinal <= 9 || (isFrench && [60, 80].contains(piece.value % 100) && ordinal <= 16)
        }
        // « soixante-dix-septième ».
        return isFrench && last == "dix" && (7...9).contains(ordinal)
    }

    /// The digit run right before or right after a word, with only spaces, one hyphen or
    /// nothing in between: the "5" and the "6" of "5 cent 6 euros".
    private func digits(at index: Int, gapBefore gapIndex: Int) -> String? {
        guard words.indices.contains(index), words.indices.contains(gapIndex),
              words[index].text.allSatisfy(\.isNumber),
              words[gapIndex].gapBefore.isEmpty || sentence.joinsNumber(gapIndex) else {
            return nil
        }
        return words[index].text
    }

    /// Include trailing digits in the protected range so a suffix starts after them (#1221).
    private func mixedNumberEnd(from start: Int) -> Int? {
        let end = spanEnd(from: start)
        if digits(at: end, gapBefore: end) != nil { return end + 1 }
        if joinsDigitContinuation(at: end, from: start) { return end + 2 }
        return digits(at: start - 1, gapBefore: start) == nil ? nil : end
    }

    /// Mirror the parser's "one hundred and five", "vingt et un" and "soixante et onze".
    /// A conjunction between independent amounts ("vingt et 30") ends the number.
    private func joinsDigitContinuation(at end: Int, from start: Int) -> Bool {
        guard end + 1 < words.count, words[end].key == lexicon.joiner,
              sentence.joinsNumber(end), sentence.joinsNumber(end + 1),
              let value = Int(words[end + 1].text),
              let last = parser.pieces(in: start..<end).last, last.range.upperBound == end else { return false }
        if !isFrench {
            return lexicon.hundreds.contains(words[end - 1].key) && (1...99).contains(value)
        }
        // "cent vingt" ends in 20, but "quatre-vingt" ends in 80.
        guard let tens = lexicon.tens[words[end - 1].key], last.value % 100 == tens else { return false }
        return value == 1 || (tens == 60 && value == 11)
    }

    /// Where a kept span ends once what belongs to it is taken too: its decimal part
    /// ("virgule cinq", "virgule 5") and its percent ("pour cent"), which would otherwise be
    /// rewritten apart from it ("12 trois virgule 5 %", "12 trois pour 100"). The decimal
    /// only before a unit or a percent, as in `decimal(_:)`: otherwise "virgule" is the
    /// spoken comma, and the number after it is its own.
    private func keptEnd(after end: Int) -> Int {
        var end = end
        let fraction = end + 1
        if fraction < words.count, words[end].key == lexicon.decimalMark, sentence.joinsNumber(end),
           sentence.joinsNumber(fraction) {
            let fractionEnd = words[fraction].text.allSatisfy(\.isNumber)
                ? fraction + 1 : pieces(from: fraction).last?.range.upperBound
            if let fractionEnd, trigger(at: fractionEnd) != nil { end = fractionEnd }
        }
        if case let .percent(percentEnd) = trigger(at: end) { end = percentEnd }
        return end
    }

    private func span(at start: Int) -> Rewrite? {
        if lexicon.isNumberWord(words[start].key), let numberEnd = mixedNumberEnd(from: start) {
            let end = keptEnd(after: numberEnd)
            return Rewrite(end: end, text: sentence.original(start..<end))
        }
        let pieces = pieces(from: start)
        guard let last = pieces.last else {
            // The number that begins an ordinal is kept whole: read again from its second word,
            // « quatre-vingt-dixième » would become « quatre-20-dixième ».
            return allPieces(from: start).first.map {
                Rewrite(end: $0.range.upperBound, text: sentence.original($0.range))
            }
        }
        // In "5 pour cent", "cent" belongs to the digit's percent phrase. In
        // "5 pour cent vingt", the cardinal extends past that phrase and still means 120.
        if isFrench, digits(at: start - 2, gapBefore: start - 1) != nil,
           case let .percent(end) = trigger(at: start - 1), pieces.first?.range.upperBound == end {
            return nil
        }
        if let phone = phoneNumber(pieces) {
            return Rewrite(end: last.range.upperBound, text: phone)
        }
        var text = ""
        var position = 0
        var end = start
        while position < pieces.count {
            let piece = pieces[position]
            let gap = position == 0 ? "" : words[piece.range.lowerBound].gapBefore
            if let time = englishTime(pieces, at: position) {
                text += gap + time.text
                end = time.end
                position += 2
                continue
            }
            if let year = englishYear(pieces, at: position) {
                text += gap + year.text
                end = year.end
                position += 2
                continue
            }
            let isLast = position == pieces.count - 1
            if isLast, let rewrite = tail(of: piece) {
                return Rewrite(end: rewrite.end, text: text + gap + rewrite.text)
            }
            let triggered = (isLast && trigger(at: piece.range.upperBound) != nil)
                || (position == 0 && followsNumberingWord(start))
            text += gap + (shouldConvert(piece, triggered: triggered) ? rendered(piece) : sentence.original(piece.range))
            end = piece.range.upperBound
            position += 1
        }
        return Rewrite(end: end, text: text)
    }

    /// The guard of the #1068 diagnosis.
    private func shouldConvert(_ piece: SpokenNumberPiece, triggered: Bool) -> Bool {
        let keys = piece.range.map { words[$0].key }
        if keys.count == 1, lexicon.neverAlone.contains(keys[0]) { return false }
        // "un million de fois", "one thousand thanks": the article and a scale word.
        if keys.count == 2, lexicon.units[keys[0]] == 1, lexicon.scales[keys[1]] != nil { return false }
        if isIdiom(piece) { return false }
        return keys.count >= 2 || piece.value >= 13 || triggered
    }

    private func isIdiom(_ piece: SpokenNumberPiece) -> Bool {
        lexicon.idioms.contains { idiom in
            let start = piece.range.lowerBound - idiom.numberAt
            // The idiom covers the whole piece: "son trente et un mille euros" is 31 000.
            guard start >= 0, start + idiom.words.count >= piece.range.upperBound,
                  start + idiom.words.count <= words.count else { return false }
            // One phrase, with no punctuation inside: "sur son. Trente et un euros" is not it.
            return idiom.words.indices.allSatisfy {
                words[start + $0].key == idiom.words[$0] && ($0 == 0 || sentence.joinsNumber(start + $0))
            }
        }
    }

    // MARK: - What precedes a number

    /// Whether the word before `start` numbers it: "numéro cinq", "n° cinq", "page trois",
    /// "issue five" (#1215). Only spaces between the two, as between a number and its unit.
    private func followsNumberingWord(_ start: Int) -> Bool {
        guard start > 0 else { return false }
        let gap = words[start].gapBefore
        guard !gap.isEmpty, gap.allSatisfy({ $0 == " " }) else { return false }
        let before = words[start - 1]
        if lexicon.numberingWords.contains(before.key) { return true }
        // "n°": the degree sign glued to the letter before it.
        return before.key == "°" && before.gapBefore.isEmpty && start >= 2
            && lexicon.numberingWords.contains(words[start - 2].key + before.key)
    }

    // MARK: - What follows a number

    private enum Trigger {
        /// A percent phrase ending before `end`.
        case percent(end: Int)
        /// A unit, a month (French) or an acronym, kept as written.
        case kept
    }

    /// What the word at `index` makes of the number before it, if anything.
    private func trigger(at index: Int) -> Trigger? {
        guard index < words.count, words[index].gapBefore.allSatisfy({ $0 == " " }) else { return nil }
        for phrase in lexicon.percentWords {
            let end = index + phrase.count
            guard end <= words.count else { continue }
            let matches = phrase.indices.allSatisfy { offset in
                words[index + offset].key == phrase[offset] && (offset == 0 || sentence.joinsNumber(index + offset))
            }
            if matches { return .percent(end: end) }
        }
        let word = words[index]
        // The text and not the key: a unit the vocabulary wrote ("cinq Go") is not rewritten
        // here, it only says that the number before it counts something.
        if lexicon.unitWords.contains(word.text.lowercased()) { return .kept }
        if isFrench, lexicon.months.contains(word.key) { return .kept }
        if isAcronym(at: index) { return .kept }
        return nil
    }

    /// "PR", "PRs", "API"; or Nemotron's spelled "P R".
    private func isAcronym(at index: Int) -> Bool {
        let text = words[index].text
        let letters = text.hasSuffix("s") ? String(text.dropLast()) : text
        if letters.count >= 2, letters.allSatisfy(\.isUppercase) { return true }
        guard text.count == 1, text.allSatisfy(\.isUppercase), index + 1 < words.count, sentence.joinsNumber(index + 1) else {
            return false
        }
        let next = words[index + 1].text
        return next.count == 1 && next.allSatisfy(\.isUppercase)
    }

    /// The rules that may take words after the last piece of a span: a French time, a
    /// decimal, a percent.
    private func tail(of piece: SpokenNumberPiece) -> Rewrite? {
        if let time = frenchTime(piece) { return time }
        if let decimal = decimal(piece) { return decimal }
        if case let .percent(end) = trigger(at: piece.range.upperBound), !isIdiom(piece),
           !(piece.range.count == 1 && lexicon.neverAlone.contains(words[piece.range.lowerBound].key)) {
            return Rewrite(end: end, text: rendered(piece) + lexicon.percentSign)
        }
        return nil
    }

    /// "quatorze heures trente" → "14 h 30", "une heure cinq" → "1 h 05". Not when the
    /// minutes are counted ("deux heures trente minutes"). Without minutes, the hour stays a
    /// number before a unit: "neuf heures" → "9 heures". Nor when the minutes touch digits
    /// ("quatorze heures vingt 5").
    private func frenchTime(_ hour: SpokenNumberPiece) -> Rewrite? {
        let hourWord = hour.range.upperBound
        guard isFrench, (0...24).contains(hour.value), hourWord < words.count,
              lexicon.hourWords.contains(words[hourWord].key), sentence.joinsNumber(hourWord),
              hourWord + 1 < words.count, sentence.joinsNumber(hourWord + 1), mixedNumberEnd(from: hourWord + 1) == nil,
              let minutes = pieces(from: hourWord + 1).first, (1...59).contains(minutes.value) else {
            return nil
        }
        let after = minutes.range.upperBound
        if after < words.count, lexicon.durationWords.contains(words[after].key) { return nil }
        return Rewrite(end: after, text: "\(hour.value) h " + twoDigits(minutes.value))
    }

    /// "trois virgule cinq pour cent" → "3,5 %", "three point five percent" → "3.5%". Only
    /// before a unit or a percent: a lone "virgule" is the user's spoken comma.
    private func decimal(_ whole: SpokenNumberPiece) -> Rewrite? {
        let mark = whole.range.upperBound
        guard mark + 1 < words.count, words[mark].key == lexicon.decimalMark, sentence.joinsNumber(mark),
              sentence.joinsNumber(mark + 1) else {
            return nil
        }
        let fraction = pieces(from: mark + 1)
        guard let last = fraction.last else { return nil }
        let end = last.range.upperBound
        // "two point five million": the scale closes the number, it is not a fractional digit,
        // and stays a word, as in `rendered`. A scale anywhere else, or a hundred in the
        // decimal part ("two point five million five hundred"), makes the amount unclear: the
        // whole expression stays as spoken, percent phrase included. Words are better than a
        // wrong amount (#1328 review).
        let closing = words[end - 1]
        let scale = lexicon.scales[closing.key]
        let digitWords = (mark + 1)..<(scale == nil ? end : end - 1)
        var isUnclear = digitWords.contains { isScale($0) || lexicon.hundreds.contains(words[$0].key) }
        var keptEnd = end
        if case let .percent(percentEnd) = trigger(at: end) { keptEnd = percentEnd }
        if scale != nil {
            isUnclear = isUnclear || last.range.count < 2 || keptEnd > end || whole.range.contains(where: isScale)
        }
        if isUnclear {
            return Rewrite(end: keptEnd, text: sentence.original(whole.range.lowerBound..<keptEnd))
        }
        if let scale {
            let digits = (fraction.dropLast().map(\.value) + [last.value / scale]).map(String.init).joined()
            return Rewrite(end: end, text: "\(whole.value)" + lexicon.decimalSeparator + digits + " " + closing.text)
        }
        let digits = fraction.map { String($0.value) }.joined()
        let number = "\(whole.value)" + lexicon.decimalSeparator + digits
        switch trigger(at: end) {
        case let .percent(end):
            return Rewrite(end: end, text: number + lexicon.percentSign)
        case .kept:
            return Rewrite(end: last.range.upperBound, text: number)
        case nil:
            return nil
        }
    }

    private func isScale(_ index: Int) -> Bool {
        lexicon.scales[words[index].key] != nil
    }

    // MARK: - Phone numbers

    /// French: "zéro six douze trente-quatre cinquante-six soixante-dix-huit" → "06 12 34 56
    /// 78". English: seven digits or more read one by one, "five five five one two three four
    /// five six seven" → "555 123 4567".
    private func phoneNumber(_ pieces: [SpokenNumberPiece]) -> String? {
        if isFrench {
            guard pieces.count >= 4, pieces[0].value == 0, pieces.allSatisfy({ $0.value <= 99 }) else { return nil }
            var groups: [String] = []
            var position = 0
            while position < pieces.count {
                if pieces[position].value == 0, position + 1 < pieces.count, pieces[position + 1].value <= 9 {
                    groups.append("0\(pieces[position + 1].value)")
                    position += 2
                } else {
                    groups.append(String(pieces[position].value))
                    position += 1
                }
            }
            return groups.joined(separator: " ")
        }
        guard pieces.count >= 7, pieces.allSatisfy({ $0.range.count == 1 && $0.value <= 9 }) else { return nil }
        let digits = pieces.map { String($0.value) }.joined()
        guard digits.count == 10 else { return digits }
        let characters = Array(digits)
        return String(characters[0..<3]) + " " + String(characters[3..<6]) + " " + String(characters[6...])
    }

    /// Whether a hyphen ties the number that stops at `end` to a word that is not a number: it
    /// counts that word ("twenty-dollar bills", "thirty-page reports"), so it is neither the end
    /// of a year nor the minutes of a time (#1465).
    private func isTiedToNextWord(_ end: Int) -> Bool {
        end < words.count && words[end].gapBefore == "-" && !lexicon.isNumberWord(words[end].key)
    }

    // MARK: - Dates

    /// French "premier" before a month: "le premier décembre" → "le 1er décembre". The only
    /// ordinal the pass writes in French.
    private func firstOfMonth(at index: Int) -> Rewrite? {
        guard let first = lexicon.firstOfMonth, words[index].key == first, index + 1 < words.count,
              sentence.joinsNumber(index + 1), words[index + 1].gapBefore != "-",
              lexicon.months.contains(words[index + 1].key) else {
            return nil
        }
        return Rewrite(end: index + 1, text: "1er")
    }

    /// English day after a capitalised month, with its year: "December seven twenty twenty
    /// six" → "December 7, 2026", "March seventh" → "March 7". Capitalised because "may" is
    /// also a verb.
    private func englishDate(at index: Int) -> Rewrite? {
        guard !isFrench, index > 0, sentence.joinsNumber(index) else { return nil }
        let month = words[index - 1]
        guard lexicon.months.contains(month.key), month.text.first?.isUppercase == true,
              let day = englishDay(at: index) else {
            return nil
        }
        let date = withYear(day, at: index)
        return date.end == day.end && isMayOneQuestion(at: index) ? nil : date
    }

    /// Whether the "one" at `index`, after "May" and with no year after it, opens a question:
    /// "May one ask why?" (#1466). Inside a sentence the verb is written "may", so only a "May"
    /// that starts one can be it, and only with a word right after "one" that no date takes.
    private func isMayOneQuestion(at index: Int) -> Bool {
        guard words[index - 1].key == "may", words[index].key == "one", startsSentence(index - 1), index + 1 < words.count else {
            return false
        }
        let next = words[index + 1]
        return !next.gapBefore.isEmpty && next.gapBefore.allSatisfy { $0 == " " }
            && !next.text.allSatisfy(\.isNumber) && !lexicon.mayOneDateFollowers.contains(next.key)
    }

    /// Whether the word at `index` is the first of the text, of a line, or after ". ! ? …",
    /// quotes and brackets in between aside. Not after a colon or a comma.
    private func startsSentence(_ index: Int) -> Bool {
        let gap = words[index].gapBefore
        if index == 0 || gap.contains(where: \.isNewline) { return true }
        let mark = gap.last { !$0.isWhitespace && !"\"'“”‘’«»()[]".contains($0) }
        return mark.map { ".!?…".contains($0) } ?? false
    }

    /// The `day` that starts at `index`, with the year after it if there is one.
    private func withYear(_ day: Rewrite, at index: Int) -> Rewrite {
        // Digits after the day are its year ("December seven 2026"), or the rest of the day
        // itself ("December twenty 5", "December twenty first 5"), which stays as written.
        if let after = digits(at: day.end, gapBefore: day.end), after.count != 4 {
            return Rewrite(end: day.end, text: sentence.original(index..<day.end))
        }
        if day.end < words.count, sentence.joinsNumber(day.end), mixedNumberEnd(from: day.end) == nil {
            let year = pieces(from: day.end)
            if let first = year.first, (1000...2999).contains(first.value) {
                return Rewrite(end: first.range.upperBound, text: day.text + ", \(first.value)")
            }
            if let pair = englishYear(year, at: 0) {
                return Rewrite(end: pair.end, text: day.text + ", " + pair.text)
            }
        }
        return day
    }

    /// "seven", "seventh", "twenty-first", as the day of a date.
    private func englishDay(at index: Int) -> Rewrite? {
        let key = words[index].key
        if let ordinal = lexicon.dayOrdinals[key] {
            return Rewrite(end: index + 1, text: String(ordinal))
        }
        if let tens = lexicon.tens[key], tens <= 30, index + 1 < words.count, sentence.joinsNumber(index + 1),
           let unit = lexicon.dayOrdinals[words[index + 1].key], unit <= 9, tens + unit <= 31 {
            return Rewrite(end: index + 2, text: String(tens + unit))
        }
        guard let day = pieces(from: index).first, (1...31).contains(day.value) else { return nil }
        return Rewrite(end: day.range.upperBound, text: String(day.value))
    }

    /// English year read in two halves: "twenty twenty-six" → "2026", "nineteen eighty-four" →
    /// "1984". Only 19xx and 20xx, the years a dictation names.
    private func englishYear(_ pieces: [SpokenNumberPiece], at position: Int) -> Rewrite? {
        guard !isFrench, position + 1 < pieces.count else { return nil }
        let century = pieces[position]
        let rest = pieces[position + 1]
        guard century.value == 19 || century.value == 20, century.range.count == 1, (10...99).contains(rest.value),
              !isTiedToNextWord(rest.range.upperBound) else {
            return nil
        }
        return Rewrite(end: rest.range.upperBound, text: String(century.value * 100 + rest.value))
    }

    // MARK: - English clock times

    /// "at two thirty" → "at 2:30", "two thirty PM" → "2:30 PM". Needs the word before
    /// ("at", "by", "around"…) or "am"/"pm" after, and no hyphen after the minutes: "from three
    /// thirty-page reports" is not a time.
    private func englishTime(_ pieces: [SpokenNumberPiece], at position: Int) -> Rewrite? {
        guard !isFrench, position + 1 < pieces.count else { return nil }
        let hour = pieces[position]
        let minutes = pieces[position + 1]
        guard (1...12).contains(hour.value), hour.range.count == 1, (10...59).contains(minutes.value),
              !isTiedToNextWord(minutes.range.upperBound) else { return nil }
        let start = hour.range.lowerBound
        let hasPrefix = position == 0 && start > 0 && lexicon.timePrefixes.contains(words[start - 1].key)
        let hasSuffix = position + 1 == pieces.count - 1 && isMeridiem(at: minutes.range.upperBound)
        guard hasPrefix || hasSuffix else { return nil }
        return Rewrite(end: minutes.range.upperBound, text: "\(hour.value):" + twoDigits(minutes.value))
    }

    /// "am", "pm", "PM", "a.m.", "p.m.".
    private func isMeridiem(at index: Int) -> Bool {
        guard index < words.count, words[index].gapBefore == " " else { return false }
        let key = words[index].key
        if key == "am" || key == "pm" { return true }
        return (key == "a" || key == "p") && index + 1 < words.count && words[index + 1].key == "m"
            && words[index + 1].gapBefore == "."
    }

    // MARK: - Writing

    /// Digits, grouped by thousands from 10 000 up ("12 500", "12,500"). A round number of
    /// millions keeps its scale word: "trois millions" → "3 millions".
    private func rendered(_ piece: SpokenNumberPiece) -> String {
        let lastWord = words[piece.range.upperBound - 1]
        if let scale = lexicon.scales[lastWord.key], scale >= 1_000_000, piece.value % scale == 0 {
            return grouped(piece.value / scale) + " " + lastWord.text
        }
        return grouped(piece.value)
    }

    private func grouped(_ value: Int) -> String {
        let digits = String(value)
        guard value >= 10_000 else { return digits }
        var groups: [String] = []
        var remaining = Substring(digits)
        while remaining.count > 3 {
            groups.insert(String(remaining.suffix(3)), at: 0)
            remaining = remaining.dropLast(3)
        }
        groups.insert(String(remaining), at: 0)
        return groups.joined(separator: lexicon.thousandsSeparator)
    }

    private func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : String(value)
    }
}
