// Measures the French retroactive corrections (#980) on real sentences.
//
// Every word of a Tatoeba sentence that a rule of `frenchProfile.retroactiveHomographs` can
// change is typed as a fast typist types it (`a` for `a` and `à`, `ma` for `ma` and `m'a`,
// `ou` for `où`, `la` for `là`; `sa`, `et` and `son` as written, since `ça`, `est` and `sont`
// are not typed that way by mistake of the fingers), written as the space bar writes it (the
// `a` / `à` rule of #501 decides `a`), then the word after it is committed and the rule asked.
// A word is "fixed" when the space bar had it wrong and the rule makes it what the sentence
// writes, "broken" when the space bar had it right and the rule changes it.
import DictusCore
import Foundation

let args = CommandLine.arguments
guard args.count >= 2, let text = try? String(contentsOfFile: args[1], encoding: .utf8) else {
    print("usage: retroactive-eval <fra_sentences.tsv> [--show N]")
    exit(2)
}
var show = 0
if let flag = args.firstIndex(of: "--show"), flag + 1 < args.count, let count = Int(args[flag + 1]) { show = count }

let rules = frenchProfile.retroactiveHomographs
guard let aGrave = frenchProfile.contextualHomographs.first(where: { $0.typed == "a" }) else { exit(1) }

/// What a fast typist types for `word`, or nil when no rule is about it.
func typedForm(of word: String) -> String? {
    switch word.lowercased() {
    case "a", "\u{00E0}": return word.first?.isUppercase == true ? "A" : "a"
    case "m'a", "ma": return word.first?.isUppercase == true ? "Ma" : "ma"
    case "o\u{00F9}", "ou": return word.first?.isUppercase == true ? "Ou" : "ou"
    case "l\u{00E0}", "la": return word.first?.isUppercase == true ? "La" : "la"
    case "sa", "et", "son": return word
    default: return nil
    }
}

struct Tally { var seen = 0, fixed = 0, broken = 0 }
var tallies: [String: Tally] = [:]
var brokenExamples: [String] = []
var fixedExamples: [String: [String]] = [:]
let trailingPunctuation = CharacterSet(charactersIn: ".,;:!?\u{2026})\"\u{00BB}")

for line in text.split(separator: "\n") {
    let sentence = String(line.split(separator: "\t").last ?? "").replacingOccurrences(of: "\u{2019}", with: "'")
    // Tokens as the keyboard commits them: separated by single spaces.
    let tokens = sentence.components(separatedBy: " ")
    var offset = 0
    for index in tokens.indices {
        defer { offset += tokens[index].count + 1 }
        guard index + 1 < tokens.count else { continue }
        let truth = tokens[index]
        guard let typed = typedForm(of: truth) else { continue }
        let next = tokens[index + 1].trimmingCharacters(in: trailingPunctuation)
        guard !next.isEmpty, next.allSatisfy({ $0.isLetter || $0 == "'" || $0 == "-" }) else { continue }
        let before = String(sentence.prefix(offset))
        let written: String
        if typed.lowercased() == "a" {
            written = aGrave.accentedForm(of: typed, context: before + typed) ?? typed
        } else {
            written = typed
        }
        let revised = rules.lazy.compactMap {
            $0.retroactiveForm(typed: typed, written: written, next: next, before: before)
        }.first
        let final = revised ?? written
        let key = truth.lowercased()
        var tally = tallies[key, default: Tally()]
        tally.seen += 1
        let rightBefore = written.lowercased() == key
        let rightAfter = final.lowercased() == key
        if rightBefore, !rightAfter {
            tally.broken += 1
            brokenExamples.append("\(truth) -> \(final) before \(next): \(sentence)")
        } else if !rightBefore, rightAfter {
            tally.fixed += 1
            if fixedExamples[key, default: []].count < 3 { fixedExamples[key, default: []].append(sentence) }
        }
        tallies[key] = tally
    }
}

func percent(_ part: Int, _ whole: Int) -> String {
    String(format: "%.3f%%", 100 * Double(part) / Double(max(whole, 1)))
}
print("| written in Tatoeba | typed | occurrences | fixed by the next word | broken by the next word |")
print("|---|---|---:|---:|---:|")
for key in ["a", "\u{00E0}", "m'a", "ma", "o\u{00F9}", "ou", "l\u{00E0}", "la", "sa", "et", "son"] {
    let t = tallies[key, default: Tally()]
    print("| `\(key)` | `\(typedForm(of: key) ?? key)` | \(t.seen) | \(t.fixed) (\(percent(t.fixed, t.seen))) | \(t.broken) (\(percent(t.broken, t.seen))) |")
}
let total = tallies.values.reduce(Tally()) { Tally(seen: $0.seen + $1.seen, fixed: $0.fixed + $1.fixed, broken: $0.broken + $1.broken) }
print("| all | | \(total.seen) | \(total.fixed) | \(total.broken) (\(percent(total.broken, total.seen))) |")
for example in brokenExamples.prefix(show) { print("broken: \(example)") }
if show > 0 {
    for (key, examples) in fixedExamples.sorted(by: { $0.key < $1.key }) {
        for example in examples { print("fixed \(key): \(example)") }
    }
}
