// DictusCore/Sources/DictusCore/SpokenNumbers/SpokenNumberLexicon.swift
// The words the spoken-number pass reads, per language (#1068): numbers, units, months, idioms.
import Foundation

/// Every word list `SpokenNumbers` decides with, for one language.
///
/// WHY tables and not a grammar: the pass converts a narrow, listed set of shapes (option C of
/// the #1068 diagnosis). A word that is not in a table here is never touched, which is what
/// keeps the pass from the false positives NeMo's full grammar produced (`plus` → `+`,
/// `at` → `@`, `premier ministre` → `1ᵉʳ ministre`). NeMo's French grammar served as the
/// reference for spellings; nothing of it is linked.
///
/// All keys are lowercase. The pass lowercases a word before looking it up, so
/// "Vingt-Trois" reads as "vingt-trois" at the start of a sentence.
struct SpokenNumberLexicon {

    /// zero to nine.
    let units: [String: Int]
    /// ten to nineteen in English; ten to sixteen in French, where 17 to 19 are "dix-sept"…
    let teens: [String: Int]
    /// twenty to ninety.
    let tens: [String: Int]
    /// "cent" / "hundred".
    let hundreds: Set<String>
    /// "mille", "million"… with their value.
    let scales: [String: Int]
    /// The word allowed inside a number: French "vingt et un", English "one hundred and five".
    let joiner: String
    /// The word between the two parts of a decimal: "virgule", "point".
    let decimalMark: String
    /// How the decimal mark is written: "," or ".".
    let decimalSeparator: String
    /// Written between thousands from 10 000 up: a space in French, a comma in English.
    let thousandsSeparator: String
    /// Never converted when they make the whole number, whatever follows: the article
    /// "un"/"une"/"one", and a scale word on its own ("Mille excuses", "a hundred people").
    let neverAlone: Set<String>
    /// Words after a number that make it a quantity worth writing in digits even below 13:
    /// currencies, measures, "ans". Kept as spoken.
    let unitWords: Set<String>
    /// Words that number what follows them: a cardinal right after one is written in digits
    /// whatever its size ("numéro cinq" → "numéro 5", #1215). "n°" is listed as written; the
    /// sentence reads it as the letter, then the degree sign.
    let numberingWords: Set<String>
    /// Word sequences after a number that are written as a symbol: "pour cent" → "%".
    let percentWords: [[String]]
    /// How the percent sign follows the number: " %" in French, "%" in English.
    let percentSign: String
    /// Month names. In French a month after a day number makes the day a date; in English
    /// a month before one does.
    let months: Set<String>
    /// "heure"/"heures" in French; empty in English, where a time is "two thirty".
    let hourWords: Set<String>
    /// Words after a time's minutes that make it a duration instead ("deux heures trente
    /// minutes").
    let durationWords: Set<String>
    /// Phrases left in words even though they hold a number that would convert. Each is a
    /// word sequence and the index of its first number word.
    let idioms: [(words: [String], numberAt: Int)]

    /// "premier" before a month, in French only: "le premier décembre" → "le 1er décembre".
    let firstOfMonth: String?
    /// English ordinals a date may use after its month: "December seventh" → "December 7".
    let dayOrdinals: [String: Int]
    /// English words before "two thirty" that make it a clock time.
    let timePrefixes: Set<String>
    /// English words after "May one" that make it a date even at the start of a sentence (#1466):
    /// "May one to May five", "May one is a holiday".
    let mayOneDateFollowers: Set<String>
    /// Ordinals that can end a compound one: "twenty-first", « deux cent cinquantième » (#1466).
    let ordinals: [String: Int]

    static func lexicon(for language: SpokenNumbers.Language) -> SpokenNumberLexicon {
        switch language {
        case .french: return french
        case .english: return english
        }
    }

    static let french = SpokenNumberLexicon(
        units: [
            "zéro": 0, "zero": 0, "un": 1, "une": 1, "deux": 2, "trois": 3, "quatre": 4,
            "cinq": 5, "six": 6, "sept": 7, "huit": 8, "neuf": 9
        ],
        teens: ["dix": 10, "onze": 11, "douze": 12, "treize": 13, "quatorze": 14, "quinze": 15, "seize": 16],
        tens: [
            "vingt": 20, "vingts": 20, "trente": 30, "quarante": 40, "cinquante": 50,
            "soixante": 60, "septante": 70, "huitante": 80, "octante": 80, "nonante": 90
        ],
        hundreds: ["cent", "cents"],
        scales: [
            "mille": 1_000, "million": 1_000_000, "millions": 1_000_000,
            "milliard": 1_000_000_000, "milliards": 1_000_000_000
        ],
        joiner: "et",
        decimalMark: "virgule",
        decimalSeparator: ",",
        thousandsSeparator: " ",
        neverAlone: ["un", "une", "mille", "million", "millions", "milliard", "milliards"],
        unitWords: [
            "euro", "euros", "€", "centime", "centimes", "dollar", "dollars", "$", "livre", "livres",
            "franc", "francs", "ans", "kilo", "kilos", "kg", "gramme", "grammes", "g", "litre", "litres",
            "km", "kilomètre", "kilomètres", "mètre", "mètres", "m", "centimètre", "centimètres", "cm",
            "millimètre", "millimètres", "mm", "degré", "degrés", "°", "heure", "heures"
        ],
        numberingWords: ["numéro", "n°", "issue", "pr", "page", "chapitre"],
        percentWords: [["pour", "cent"], ["pourcent"], ["pourcents"]],
        percentSign: " %",
        months: [
            "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre",
            "octobre", "novembre", "décembre"
        ],
        hourWords: ["heure", "heures"],
        durationWords: ["minute", "minutes", "seconde", "secondes"],
        idioms: [
            (["cent", "fois"], 0),
            (["les", "cent", "pas"], 1),
            (["quatre", "cents", "coups"], 0),
            (["quatre", "cent", "coups"], 0),
            (["trente", "six", "chandelles"], 0),
            (["trente", "six", "mille"], 0),
            (["deux", "temps", "trois", "mouvements"], 0),
            (["trois", "mousquetaires"], 0),
            (["sept", "nains"], 0),
            (["quatre", "quarts"], 0),
            // « se mettre sur son trente et un », with every possessive.
            (["sur", "son", "trente", "et", "un"], 2),
            (["sur", "mon", "trente", "et", "un"], 2),
            (["sur", "ton", "trente", "et", "un"], 2),
            (["sur", "leur", "trente", "et", "un"], 2),
            (["sur", "notre", "trente", "et", "un"], 2),
            (["sur", "votre", "trente", "et", "un"], 2)
        ],
        firstOfMonth: "premier",
        dayOrdinals: [:],
        timePrefixes: [],
        mayOneDateFollowers: [],
        // Not « premier », which counts what follows: « les vingt premiers clients ».
        ordinals: [
            "unième": 1, "deuxième": 2, "troisième": 3, "quatrième": 4, "cinquième": 5, "sixième": 6,
            "septième": 7, "huitième": 8, "neuvième": 9, "dixième": 10, "onzième": 11, "douzième": 12,
            "treizième": 13, "quatorzième": 14, "quinzième": 15, "seizième": 16, "vingtième": 20,
            "trentième": 30, "quarantième": 40, "cinquantième": 50, "soixantième": 60, "septantième": 70,
            "huitantième": 80, "octantième": 80, "nonantième": 90, "centième": 100, "millième": 1_000,
            "millionième": 1_000_000, "milliardième": 1_000_000_000
        ]
    )

    private static let englishDays = [
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7,
        "eighth": 8, "ninth": 9, "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13,
        "fourteenth": 14, "fifteenth": 15, "sixteenth": 16, "seventeenth": 17, "eighteenth": 18,
        "nineteenth": 19, "twentieth": 20, "thirtieth": 30
    ]

    static let english = SpokenNumberLexicon(
        units: [
            "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6,
            "seven": 7, "eight": 8, "nine": 9
        ],
        teens: [
            "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
            "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19
        ],
        tens: [
            "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70,
            "eighty": 80, "ninety": 90
        ],
        hundreds: ["hundred"],
        scales: ["thousand": 1_000, "million": 1_000_000, "billion": 1_000_000_000],
        joiner: "and",
        decimalMark: "point",
        decimalSeparator: ".",
        thousandsSeparator: ",",
        neverAlone: ["one", "hundred", "thousand", "million", "billion"],
        unitWords: [
            "dollar", "dollars", "$", "euro", "euros", "€", "pound", "pounds", "cent", "cents",
            "kilo", "kilos", "kg", "gram", "grams", "kilometer", "kilometers", "km", "mile", "miles",
            "meter", "meters", "foot", "feet", "inch", "inches", "liter", "liters", "degree", "degrees", "°"
        ],
        numberingWords: ["number", "issue", "page", "chapter"],
        percentWords: [["percent"], ["per", "cent"]],
        percentSign: "%",
        months: [
            "january", "february", "march", "april", "may", "june", "july", "august", "september",
            "october", "november", "december"
        ],
        hourWords: [],
        durationWords: [],
        idioms: [
            (["twenty", "four", "seven"], 0),
            (["forty", "winks"], 0),
            (["sixty", "four", "thousand", "dollar"], 0)
        ],
        firstOfMonth: nil,
        dayOrdinals: englishDays,
        timePrefixes: ["at", "to", "by", "around", "until", "till", "from", "before", "after", "since"],
        mayOneDateFollowers: ["to", "through", "until", "till", "and", "is", "was", "will"],
        ordinals: englishDays.merging([
            "fortieth": 40, "fiftieth": 50, "sixtieth": 60, "seventieth": 70, "eightieth": 80, "ninetieth": 90,
            "hundredth": 100, "thousandth": 1_000, "millionth": 1_000_000, "billionth": 1_000_000_000
        ]) { day, _ in day }
    )

    // MARK: - Lookups

    /// Whether `word` (lowercased) can be part of a number span, the joiner aside.
    func isNumberWord(_ word: String) -> Bool {
        units[word] != nil || teens[word] != nil || tens[word] != nil || hundreds.contains(word) || scales[word] != nil
    }
}
