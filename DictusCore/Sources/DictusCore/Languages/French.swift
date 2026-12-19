// DictusCore/Sources/DictusCore/Languages/French.swift
// French language profile. Mirrors the data previously hardcoded in
// AOSPTrieEngine and SupportedLanguage; behavior must be byte-identical
// pre/post the LanguageProfile refactor.
import Foundation

/// French (`fr`) — Dictus's default and most-used language.
public let frenchProfile = LanguageProfile(
    code: "fr",
    displayName: "Fran\u{00E7}ais",
    shortCode: "FR",
    defaultLayout: .azerty,
    spaceName: "espace",
    returnName: "retour",
    overrides: [
        // Common unambiguous accent-missing words. These are NOT valid French without accents.
        // Excluded: "a"/"à" (both valid), "ou"/"où" (both valid), "meme" (could be English)
        "ca": "\u{00E7}a",                       // ca -> ça
        "tres": "tr\u{00E8}s",                   // tres -> très
        "apres": "apr\u{00E8}s",                 // apres -> après
        "deja": "d\u{00E9}j\u{00E0}",            // deja -> déjà
        "ete": "\u{00E9}t\u{00E9}",              // ete -> été
        "etre": "\u{00EA}tre",                   // etre -> être
        "voila": "voil\u{00E0}",                 // voila -> voilà
        "bientot": "bient\u{00F4}t",             // bientot -> bientôt
        "plutot": "plut\u{00F4}t",               // plutot -> plutôt
        "probleme": "probl\u{00E8}me",           // probleme -> problème
        "systeme": "syst\u{00E8}me",             // systeme -> système
        "etait": "\u{00E9}tait",                 // etait -> était
        "etaient": "\u{00E9}taient",             // etaient -> étaient
        "evenement": "\u{00E9}v\u{00E9}nement",  // evenement -> événement
        // Missed-apostrophe contractions colliding with rare-but-real dictionary
        // words. Without an override, the valid-word guard protects the rare word
        // and the contraction never fires ("je lai vu" stays broken). The rare
        // legitimate uses (a medieval "lai", nautical "lest") lose to the
        // overwhelmingly more frequent contraction (#222).
        // Excluded: "louvre" (l'ouvre) — the override lookup re-capitalizes, so
        // it would corrupt "Louvre" (the museum) into "L'ouvre".
        "lai": "l'ai",                           // lai -> l'ai (je l'ai vu)
        "lest": "l'est",                        // lest -> l'est (il l'est)
        // "jusqu'a" is never the verb: "jusqu'" only elides before "à" here (#501).
        "jusqu'a": "jusqu'\u{00E0}"
    ],
    // A possessive never follows a subject pronoun, so after one, "ma" and "ta"
    // are a missed apostrophe (#500). "la" is left alone: "il la voit" is right.
    contextOverrides: [
        "il": ["ma": "m'a", "ta": "t'a"],
        "elle": ["ma": "m'a", "ta": "t'a"],
        "on": ["ma": "m'a", "ta": "t'a"],
        "\u{00E7}a": ["ma": "m'a", "ta": "t'a"],   // ça ma plu -> ça m'a plu
        "tu": ["ma": "m'as"]                      // tu ma dit -> tu m'as dit
    ],
    accentMap: [
        "e": ["\u{00E9}", "\u{00E8}", "\u{00EA}", "\u{00EB}"],  // é, è, ê, ë
        "a": ["\u{00E0}", "\u{00E2}"],                          // à, â
        "i": ["\u{00EE}", "\u{00EF}"],                          // î, ï
        "o": ["\u{00F4}"],                                      // ô
        "u": ["\u{00F9}", "\u{00FB}", "\u{00FC}"],              // ù, û, ü
        "c": ["\u{00E7}"]                                      // ç
    ],
    contractionPrefixes: [
        // 1-character prefixes (l', d', c', j', n', s', m', t')
        "l'", "d'", "c'", "j'", "n'", "s'", "m'", "t'",
        // 2-character prefix (qu')
        "qu'"
    ],
    elisionRepair: ElisionRepair(
        // AZERTY neighbours of the prefix that was meant. Valid prefixes are not keys.
        prefixSlips: [
            "v": "c", "x": "c",              // v'est, x'est → c'est
            "f": "d",                        // f'un → d'un
            "g": "j", "h": "j", "k": "j",    // g'ai, h'ai, k'ai → j'ai
            "b": "n",                        // b'est → n'est
            "y": "t", "r": "t", "u": "t",    // y'es, r'es, u'es → t'es
            "q": "qu",                       // q'il → qu'il
            "qy": "qu", "qi": "qu", "qj": "qu"  // the keys left of, right of and under `u`
        ],
        // The key left of the apostrophe on the AZERTY letter page: `qunil` → `qu'il`.
        apostropheNeighbours: ["n"],
        // Only the elisions a slip or a space is repaired into: the shapes also occur
        // inside words and their typos.
        elidedWords: [
            "qu": ["il", "ils", "elle", "elles", "on", "un", "une"],
            "c": ["est", "\u{00E9}tait"]  // est, était
        ]
    ),
    // French elides before a vowel or a mute h, never before a consonant: `d'cirre` must
    // not become `d'votre` (device report, 2026-11-23).
    elisionOnset: ElisionOnset(
        prefixes: [
            "d'", "l'", "j'", "m'", "n'", "t'", "s'", "c'",
            "qu'", "jusqu'", "lorsqu'", "puisqu'"
        ],
        initials: [
            "a", "e", "i", "o", "u", "y", "h",
            "\u{00E0}", "\u{00E2}", "\u{00E4}",               // à â ä
            "\u{00E9}", "\u{00E8}", "\u{00EA}", "\u{00EB}",  // é è ê ë
            "\u{00EE}", "\u{00EF}",                          // î ï
            "\u{00F4}", "\u{00F6}",                          // ô ö
            "\u{00F9}", "\u{00FB}", "\u{00FC}",               // ù û ü
            "\u{00FF}", "\u{0153}", "\u{00E6}"                // ÿ œ æ
        ]
    ),
    // `il est arrive` → `arrivé`, `il arrive` stays (#994). The auxiliaries être and
    // avoir in their simple tenses, and the adverbs that sit between an auxiliary and
    // its participle (`sont déjà couchés`, `était presque déchargé`). French puts these
    // adverbs after a conjugated verb, so before one they announce a participle.
    // Excluded: `été`, also the noun (`l'été arrive`), and `tout`, also a pronoun
    // (`tout arrive`).
    participleContext: ParticipleContext(
        triggers: [
            "suis", "es", "est", "sommes", "\u{00EA}tes", "sont",
            "\u{00E9}tais", "\u{00E9}tait", "\u{00E9}tions", "\u{00E9}tiez", "\u{00E9}taient",
            "serai", "seras", "sera", "serons", "serez", "seront",
            "serais", "serait", "serions", "seriez", "seraient",
            "sois", "soit", "soyons", "soyez", "soient", "\u{00EA}tre", "\u{00E9}tant",
            "ai", "as", "a", "avons", "avez", "ont",
            "avais", "avait", "avions", "aviez", "avaient",
            "aurai", "auras", "aura", "aurons", "aurez", "auront",
            "aurais", "aurait", "aurions", "auriez", "auraient",
            "aie", "aies", "ait", "ayons", "ayez", "aient", "eu", "avoir", "ayant",
            "d\u{00E9}j\u{00E0}", "presque", "bien", "pas", "jamais", "encore", "toujours",
            "plus", "rien", "vraiment", "trop", "tr\u{00E8}s", "souvent", "tellement",
            "compl\u{00E8}tement"
        ],
        endings: ["\u{00E9}", "\u{00E9}e", "\u{00E9}s", "\u{00E9}es"],  // é, ée, és, ées
        // #1265: after these a verb is conjugated, so `je trouce` is `trouve` although the
        // corpus has `trouvé` a little more often. Not `le`, `la`, `les` nor `leur`, also
        // determiners (`le marché`), and not `que`, which a subject follows.
        verbTriggers: [
            "je", "tu", "il", "elle", "on", "nous", "vous", "ils", "elles", "qui",
            "ne", "me", "te", "se", "lui"
        ]
    ),
    // The only letters that are words on their own (#977): `problème z` is `problème a`.
    loneLetterWords: ["a", "\u{00E0}", "y"],  // a, à, y
    // After a determiner or `lettre` a lone letter is the letter (`le h aspiré`, `un z`):
    // none of them can come before `a`, `à` or `y`. `les` is left out, being also the
    // pronoun of `il les a vus`.
    loneLetterMarkers: [
        "le", "la", "l'", "un", "une", "du", "des", "de", "d'",
        "ce", "cet", "cette", "chaque", "lettre", "lettres"
    ],
    contextualHomographs: [frenchAGrave],
    retroactiveHomographs: [frenchAGrave] + frenchRetroactivePairs,
    longPressAccents: LongPressAccents.french
)

/// `a` (avoir) or `à` (#501). The sets were tuned on Tatoeba's French sentences;
/// `tools/a-grave-eval` reruns the measurement.
let frenchAGrave = ContextualHomograph(
    typed: "a",
    accented: "\u{00E0}",
    // Subjects and object pronouns: `il a`, `qui a`, `il y a`, `il nous a`.
    typedAfter: [
        "je", "tu", "il", "elle", "on", "nous", "vous", "ils", "elles",
        "le", "la", "les", "lui", "leur", "y", "en", "me", "te", "se",
        "qui", "\u{00E7}a", "cela", "ceci", "ce", "tout", "chacun", "chacune", "personne",
        "quoi", "lequel", "laquelle", "celui", "celle", "aucun", "aucune", "nul",
        "et", "ou", "o\u{00F9}",
        // `elle aussi a`, `nous deux a`: after a subject pronoun these are part of the subject.
        "aussi", "deux", "trois", "tous", "toutes"
    ],
    accentedAfter: [
        // être and aller: `est à`, `vais à`.
        "est", "suis", "es", "sommes", "\u{00EA}tes", "sont", "\u{00E9}tait", "\u{00E9}tais", "\u{00E9}taient", "sera",
        "va", "vais", "vas", "allons", "allez", "vont", "aller",
        // avoir itself: `il a à faire`.
        "a", "as", "ai", "ont", "avons", "avez", "avait", "avais",
        "pas", "plus", "jamais", "rien", "jusqu", "gr\u{00E2}ce", "quant", "pr\u{00EA}te", "pr\u{00EA}tes",
        "attention", "face", "confiance", "du mal", "de mal",
        // An object pronoun elided onto a verb: `m'aider à`, `s'attendre à`.
        "m'", "t'", "s'"
    ],
    // A subject, an auxiliary or a pronoun before it makes the word before a verb.
    accentedTwoAfter: [
        "je", "tu", "il", "elle", "on", "nous", "vous", "ils", "elles",
        "a", "ai", "as", "avons", "avez", "ont", "avait", "avais", "avaient", "aura", "aurait",
        "est", "suis", "es", "sommes", "\u{00EA}tes", "sont", "\u{00E9}tait", "\u{00E9}tais", "\u{00E9}taient", "sera", "serait",
        "se", "me", "te", "ne", "n'", "s'", "m'", "t'"
    ],
    clauseOpeners: [
        "que", "qui", "dont", "o\u{00F9}", "quoi", "qu'",
        "lequel", "laquelle", "lesquels", "lesquelles", "duquel", "desquels", "desquelles", "auquel", "auxquels"
    ],
    accentedAtSentenceStart: true,
    // #980: the word after, once it is committed.
    accentedBefore: FrenchRetroactiveWords.aGraveBefore,
    typedBefore: FrenchRetroactiveWords.aTypedBefore
)

/// The pairs only the word after decides (#980). Their left-hand sets are empty, so the
/// space bar's `accentedForm` never fires for them; only `retroactiveForm` does.
let frenchRetroactivePairs: [ContextualHomograph] = [
    retroactivePair("ma", "m'a", before: FrenchRetroactiveWords.maBefore),
    // The next word alone rules the typed spelling out, so a sentence's first word counts too
    // (`Sa va` -> `Ça va`, `Ou est` -> `Où est`). Not `ma`: `M'a dit` has no subject.
    retroactivePair("sa", "\u{00E7}a", before: FrenchRetroactiveWords.saBefore, atClauseStart: true),
    retroactivePair("ou", "o\u{00F9}", before: FrenchRetroactiveWords.ouBefore, atClauseStart: true),
    retroactivePair("la", "l\u{00E0}", before: FrenchRetroactiveWords.laBefore, atClauseStart: true),
    // A spelling mistake, not a missing accent: only right after a subject pronoun, where
    // `et` can never be the conjunction (`venu et parti` stays). Not `ça` nor `cela`, which
    // coordinate (`comme ça et pas autrement`), and only before a participle or an adjective:
    // `elle et pas moi` stays (#980, Tatoeba).
    retroactivePair("et", "est", before: FrenchRetroactiveWords.etBefore, after: ["il", "elle", "on"]),
    retroactivePair("son", "sont", before: FrenchRetroactiveWords.sonBefore, after: ["ils", "elles"])
]

private func retroactivePair(
    _ typed: String, _ corrected: String, before: Set<String>, after: Set<String> = [], atClauseStart: Bool = false
) -> ContextualHomograph {
    ContextualHomograph(
        typed: typed, accented: corrected, typedAfter: [], accentedAfter: [], accentedTwoAfter: [],
        clauseOpeners: [], accentedBefore: before, retroactiveAfter: after, retroactiveAtClauseStart: atClauseStart
    )
}
