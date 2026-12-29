// DictusApp/Views/LicensesView.swift
// Open-source license attributions for third-party dependencies.
import SwiftUI
import DictusCore

/// Displays license text for all open-source dependencies used in Dictus.
///
/// WHY a dedicated view:
/// Apple App Store guidelines require attribution for open-source licenses.
/// Placing them in Settings > A propos > Licences follows the standard iOS
/// convention (e.g., Settings > General > Legal & Regulatory).
///
/// All 20 entries are listed alphabetically: DeviceKit, Dictus, DM Sans, FluidAudio,
/// FrequencyWords, German wordlist, giellakbd-ios, Google Books Ngram, Google Books Ngram
/// Corpus, Grammalecte, Hex, Lexique 3.83, Nemotron 3.5 ASR, RLA-ES, SCOWL, Unicode emoji data
/// and CLDR, VivaDicta, WhisperKit, Wikidata, Wikimedia projects. FluidAudio uses Apache 2.0,
/// Nemotron 3.5 ASR OpenMDW-1.1, DM Sans the SIL Open Font License, the German wordlist and
/// Wikidata CC0 1.0, both Google Books Ngram entries CC BY 3.0, FrequencyWords and Lexique 3.83
/// CC BY-SA 4.0, the Wikimedia projects CC BY-SA 4.0, the GNU Free Documentation License,
/// CC BY 4.0 and CC BY 2.5, Grammalecte MPL 2.0, RLA-ES MPL 1.1, SCOWL its own notice, the
/// Unicode data the Unicode licence; all others use MIT.
///
/// The two Google Books entries credit two different routes to the same corpus (#1143):
/// "Google Books Ngram" is the Hex models (*.hextm) and the English word list, built from
/// Google's own v3 files; "Google Books Ngram Corpus" is the next-word models (*_ngrams.dict), built by
/// tools/ngram_builder.py from orgtre's frequency extracts, which are CC BY 3.0 too.
///
/// The English word list (`en_frequency.json`, and so en_spellcheck.dict) is built by
/// scripts/curate_en_dictionary.py from Google Books' counts, SCOWL's words and Hex's chat
/// and tech words, so those three entries cover it (32 bare contractions, "thats", come from our
/// own `English.swift`). It replaced Peter Norvig's count_1w.txt, whose corpus (LDC2006T13) is
/// not licensed for commercial use (#1147).
///
/// FrequencyWords and Lexique 3.83 are the sources of the keyboard's word frequency lists:
/// `de_frequency.json` (scripts/curate_de_dictionary.py) and the French everyday words
/// (`FrenchEverydayWords`, #1118) come from FrequencyWords, `fr_frequency.json`
/// (scripts/curate_fr_dictionary.py) from Lexique 3.83. CC BY-SA 4.0 asks for the
/// attribution, the licence and the changes made.
///
/// Wikidata is the source of the brand names swipe typing reads (`SwipeBrands`, #1090). CC0
/// asks for no attribution; it is credited anyway, as the German wordlist is.
///
/// The Wikimedia projects are another source of the next-word models, through tools/ngram_builder.py (#1430).
///
/// Nemotron 3.5 ASR is a MODEL, not code (#558): NVIDIA's weights, converted to Core ML by
/// FluidInference and downloaded by the user from HuggingFace. It is listed because its
/// licence asks for its agreement and NVIDIA's notices to travel with any distribution, and
/// because the brief asks for NVIDIA's attribution. The FluidAudio entry covers the SDK that
/// runs it and stays as it was.
///
/// "Dependency" is the loose sense here, and three entries are not packages at all.
/// giellakbd-ios is vendored source, Hex is the return key's glyph-and-colour table in
/// `ReturnKeyStyle.swift` (#1023), and VivaDicta is a ported data table — the host-app
/// return catalogue in `KnownAppSchemes.swift`, copied with its annotations (#23). All
/// are redistribution of MIT-licensed work, and MIT requires the copyright notice and the
/// licence text to travel with it, so all three belong on this screen exactly like a linked
/// package. A provenance comment in the source file is honest but does not discharge the
/// condition.
///
/// Hex is listed for the keyboard's key geometry (`KeyPlaneGeometry`): no code is copied,
/// but the approach is Hex's (MIT), and the entry says so. Its entry also covers the spatial
/// decoder (#1011), the swipe decoder (#948), the emoji panel (#1027) and the delete swipe
/// (`DeleteWordSwipe`, #609), which are ported Hex code. The decoder adds five entries for where its
/// models come from: word and word-pair counts from Google Books Ngram (CC BY 3.0, which
/// asks for the attribution), and the word lists that filter them, SCOWL for English (its
/// notice asks to travel with the output), Grammalecte's French dictionary (MPL 2.0,
/// whose notice and source location travel with a derived file), RLA-ES's Spanish
/// dictionaries (MPL 1.1, the same, for Hex's `es.hextm`, shipped unmodified) and Markus
/// Enzenberger's German wordlist (CC0 1.0, which asks for nothing: credited anyway, #948).
/// Hex's per-language long-press accent lists are copied as data (`LongPressAccents`, #1042), under the same
/// MIT notice. Adaptive touch (#1014) is ported Hex code too, and the entry names it.
///
/// The bilingual check (#1015) reuses Hex's approach too, not its code: the second
/// language's fallback, the tie-break by the last words and the partner check. Hex's
/// entry says where Dictus follows it.
struct LicensesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                licenseBlock(
                    name: "DeviceKit",
                    author: "Dennis Weissmann",
                    url: "https://github.com/devicekit/DeviceKit",
                    license: mitLicense(copyright: "Copyright (c) 2015 Dennis Weissmann")
                )

                licenseBlock(
                    name: "Dictus",
                    author: "PIVI Solutions",
                    url: "https://github.com/getdictus/dictus-ios",
                    license: mitLicense(copyright: "Copyright (c) 2026 PIVI Solutions")
                )

                licenseBlock(
                    name: "DM Sans",
                    author: "The DM Sans Project Authors",
                    url: "https://github.com/googlefonts/dm-fonts",
                    license: dmSansLicense
                )

                licenseBlock(
                    name: "FluidAudio",
                    author: "NVIDIA Corporation",
                    url: "https://github.com/FluidInference/FluidAudio",
                    license: apache2License(copyright: "Copyright NVIDIA Corporation")
                )

                licenseBlock(
                    name: "FrequencyWords",
                    author: "Hermit Dave",
                    url: "https://github.com/hermitdave/FrequencyWords",
                    license: Self.frequencyWordsNotice
                )

                licenseBlock(
                    name: "German wordlist",
                    author: "Markus Enzenberger and contributors",
                    url: "https://github.com/enz/german-wordlist",
                    license: Self.germanWordlistNotice
                )

                licenseBlock(
                    name: "giellakbd-ios",
                    author: "UiT The Arctic University of Norway",
                    url: "https://github.com/divvun/giellakbd-ios",
                    license: mitLicense(copyright: "Copyright (c) 2019 UiT The Arctic University of Norway, Samediggi")
                )

                licenseBlock(
                    name: "Google Books Ngram",
                    author: "Google",
                    url: "https://storage.googleapis.com/books/ngrams/books/datasetsv3.html",
                    license: Self.googleBooksNgramNotice
                )

                licenseBlock(
                    name: "Google Books Ngram Corpus",
                    author: "Google Books / orgtre frequency extracts",
                    url: "https://github.com/orgtre/google-books-ngram-frequency",
                    license: Self.orgtreNgramNotice
                )

                licenseBlock(
                    name: "Grammalecte (dictionnaire français)",
                    author: "Olivier R. and contributors",
                    url: "https://grammalecte.net",
                    license: Self.grammalecteNotice
                )

                licenseBlock(
                    name: "Hex",
                    author: "Christopher Langton",
                    url: "https://github.com/anomalyco/hex",
                    license: Self.hexNotice + "\n\n" + mitLicense(copyright: "Copyright (c) 2026 Christopher Langton")
                )

                licenseBlock(
                    name: "Lexique 3.83",
                    author: "Boris New and Christophe Pallier",
                    url: "http://www.lexique.org",
                    license: Self.lexiqueNotice
                )

                licenseBlock(
                    name: "Nemotron 3.5 ASR",
                    author: "NVIDIA Corporation",
                    url: "https://huggingface.co/nvidia/nemotron-3.5-asr-streaming-0.6b",
                    license: openMDWLicense(
                        notice: "Nemotron 3.5 ASR Streaming 0.6B, developed by NVIDIA Corporation. "
                            + "Core ML conversion by FluidInference "
                            + "(huggingface.co/FluidInference/Nemotron-3.5-ASR-Streaming-Multilingual-0.6b-CoreML)."
                    )
                )

                licenseBlock(
                    name: "RLA-ES (diccionario español)",
                    author: "Santiago Bosio and contributors",
                    url: "https://github.com/sbosio/rla-es",
                    license: Self.rlaESNotice
                )

                licenseBlock(
                    name: "SCOWL",
                    author: "Kevin Atkinson",
                    url: "http://wordlist.aspell.net",
                    license: scowlNotice
                )

                licenseBlock(
                    name: "Unicode emoji data and CLDR",
                    author: "Unicode, Inc.",
                    url: "https://cldr.unicode.org",
                    license: "The emoji search index is built from Unicode's emoji-test.txt 18.0 and CLDR 49's "
                        + "emoji names and keywords in French, English, Spanish and German.\n\n"
                        + EmojiDataLicense.text
                )

                licenseBlock(
                    name: "VivaDicta",
                    author: "Anton Novoselov",
                    url: "https://github.com/n0an/VivaDicta",
                    license: mitLicense(copyright: "Copyright (c) 2026 Anton Novoselov")
                )

                licenseBlock(
                    name: "WhisperKit",
                    author: "Argmax, Inc.",
                    url: "https://github.com/argmaxinc/WhisperKit",
                    license: mitLicense(copyright: "Copyright (c) 2024 Argmax, Inc.")
                )

                licenseBlock(
                    name: "Wikidata",
                    author: "Wikidata contributors",
                    url: "https://www.wikidata.org",
                    license: Self.wikidataNotice
                )

                licenseBlock(
                    name: "Wikimedia projects",
                    author: "Wikimedia contributors",
                    url: "https://dumps.wikimedia.org/other/cirrussearch/",
                    license: Self.wikimediaNotice
                )

                Spacer(minLength: 32)
            }
            .padding()
        }
        .navigationTitle("Licenses")
    }

    // MARK: - Private

    /// Legal notices, so they stay in English like the other licences on this screen.
    private static let googleBooksNgramNotice = """
        The keyboard's swipe typing and spatial autocorrect models (fr.hextm, en.hextm, \
        es.hextm, de.hextm) and the German capitals table (de.capitals) are derived from \
        the Google Books Ngram Viewer data, version 3 (2020-02-17), by Google, licensed \
        under the Creative Commons Attribution 3.0 Unported License \
        (https://creativecommons.org/licenses/by/3.0/). Changes: word and word-pair counts \
        summed over 1980-2019, lowercased, kept only for words in the word lists on this \
        screen, probabilities quantized; for German, the share of capitalised uses \
        computed per word. The English and Spanish models are Hex's; the French and German \
        ones are Dictus's, built with Hex's script.

        The English keyboard's word list (en_frequency.json) and its spelling dictionary \
        (en_spellcheck.dict) are derived from the same data, its English and English \
        Fiction corpora. Changes: word counts summed over 2000-2019, lowercased, the two \
        corpora averaged, kept only for words in SCOWL (sizes up to 70) or of one or two \
        letters, chat and tech words from Hex added, known misspellings removed, the most \
        frequent words kept, 40,000 in all with 32 contractions without their apostrophe \
        ("thats") from the keyboard's own table, their counts flattened and rescaled, and \
        compiled into a trie.
        """

    private static let orgtreNgramNotice = """
        CC BY 3.0 Unported

        The keyboard's next-word prediction and word-split models (fr_ngrams.dict, \
        en_ngrams.dict, es_ngrams.dict, de_ngrams.dict) are derived in part from orgtre's \
        2- and 3-gram frequency extracts of the Google Books Ngram Corpus \
        (https://github.com/orgtre/google-books-ngram-frequency), licensed under the \
        Creative Commons Attribution 3.0 Unported License. Changes: the French, English, \
        Spanish and German extracts were filtered and lowercased, merged with word pairs \
        from other texts, capped at 16 next words per entry, their counts rescaled to \
        scores, and converted to Dictus's NGRM v1 format, with a few hand-written word \
        pairs added for French, English and Spanish. The build is tools/ngram_builder.py \
        in the Dictus repository.

        https://creativecommons.org/licenses/by/3.0/
        """

    private static let frequencyWordsNotice = """
        The German keyboard's word list (de_frequency.json) and the French everyday words \
        the keyboard keeps (FrenchEverydayWords) are derived from "FrequencyWords" by \
        Hermit Dave (https://github.com/hermitdave/FrequencyWords), 2018 lists built from \
        OpenSubtitles 2018, licensed under the Creative Commons Attribution-ShareAlike 4.0 \
        International License (https://creativecommons.org/licenses/by-sa/4.0/). Changes: \
        word counts filtered and reduced to a frequency list (German: the 40,000 most \
        frequent words, unaccented duplicates of umlaut words removed); for French, a short \
        list of everyday words picked from the French list.
        """

    private static let lexiqueNotice = """
        The French keyboard's word list (fr_frequency.json) is derived from "Lexique 3.83" \
        by Boris New and Christophe Pallier (http://www.lexique.org), licensed under the \
        Creative Commons Attribution-ShareAlike 4.0 International License \
        (https://creativecommons.org/licenses/by-sa/4.0/). Changes: word counts filtered \
        and reduced to a frequency list (film subtitle and book frequencies combined, the \
        40,000 most frequent words kept; fr_spellcheck.dict also keeps the rarer accented \
        forms whose spelling without accents is not a word, and the other forms of their \
        verbs, with the regular endings of verbs in -er added), with texting abbreviations \
        and common proper nouns added.
        """

    private static let germanWordlistNotice = """
        The German swipe typing and spatial autocorrect model (de.hextm) and its capitals \
        table (de.capitals) keep only the words of "German wordlist" by Markus Enzenberger \
        and contributors (https://github.com/enz/german-wordlist, commit 1071d87d), \
        dedicated to the public domain under CC0 1.0 Universal \
        (https://creativecommons.org/publicdomain/zero/1.0/).
        """

    private static let wikidataNotice = """
        The brand names swipe typing reads in their casing (Apple, Samsung, GitHub…) come \
        from Wikidata (https://www.wikidata.org), queried on 2026-11-27 at \
        https://query.wikidata.org/sparql. Wikidata's data is dedicated to the public domain \
        under CC0 1.0 Universal (https://creativecommons.org/publicdomain/zero/1.0/).
        """

    private static let wikimediaNotice = """
        The keyboard's next-word prediction and word-split models (fr_ngrams.dict, \
        en_ngrams.dict, es_ngrams.dict, de_ngrams.dict) are derived in part from the text of \
        the French, English, Spanish and German editions of Wikinews \
        (https://www.wikinews.org), Wikiquote (https://www.wikiquote.org), Wikibooks \
        (https://www.wikibooks.org) and Wikivoyage (https://www.wikivoyage.org), by their \
        contributors, taken from the Wikimedia search dumps of 2025-12-29.

        Wikiquote, Wikibooks and Wikivoyage text is licensed under the Creative Commons \
        Attribution-ShareAlike 4.0 International License \
        (https://creativecommons.org/licenses/by-sa/4.0/) and the GNU Free Documentation \
        License; some text may be available only under the Creative Commons license. \
        Wikimedia's page (https://dumps.wikimedia.org/legal.html) gives no version of the GNU \
        license; version 1.3 is at https://www.gnu.org/licenses/fdl-1.3.html.

        Wikinews text is licensed under these Creative Commons licenses: Attribution 2.5 \
        (https://creativecommons.org/licenses/by/2.5/), Attribution 4.0 International \
        (https://creativecommons.org/licenses/by/4.0/) and Attribution-ShareAlike 4.0 \
        International.
        English: Attribution 4.0 after 2024-12-16, Attribution 2.5 before.
        French: Attribution-ShareAlike 4.0 since 2025-01-02, Attribution 2.5 from 2005-09-24 \
        to that date.
        Spanish: the site publishes two statements. Its page footer gives Attribution 4.0 for \
        content created after 2005-09-25; its Creative Commons page gives Attribution 2.5 from \
        2005-09-25.
        German: Attribution 2.5.
        Text published before 2005-09-25 (2005-09-24 in French) is in the public domain.

        Changes: up to 50,000 pages per language were split into words and lowercased, and \
        only counts of two- and three-word sequences seen at least twice were kept. The \
        counts were merged with those from other sources, capped at 16 next words per entry, \
        limited to the 50,000 one-word and 30,000 two-word entries with the highest total \
        counts, rescaled to scores, and converted to Dictus's NGRM v1 format. The build is \
        tools/ngram_builder.py in the Dictus repository.
        """

    private static let hexNotice = """
        The keyboard's key geometry (KeyPlaneGeometry) follows Hex's approach: Apple's key \
        plane measured per iPhone size, and touch targets that tile the keyboard.

        The keyboard's emoji panel is Hex's, ported (#1027): its views, search, \
        suggestions, shortcodes, skin tones and the builder of its emoji index.

        The spatial autocorrect decoder (SpatialDecoder) is ported from Hex's TypingDecoder.

        Adaptive touch, which learns where you tap each key (#1014), is ported from Hex's \
        AdaptiveTouch.

        The swipe typing decoder (SwipeDecoder) is ported from Hex's SwipeDecoder; the swipe \
        gesture, its trail and its text rules from Hex's SwipeTyping.

        The Spanish swipe typing and spatial autocorrect model (es.hextm) is Hex's file, \
        unmodified (Hex commit c14df5a4).

        The English word list (en_frequency.json) includes Hex's chat and tech words \
        (en-extra-words.tsv), and is built the way Hex builds its English model (#1147).

        German's swipe capitals (GermanCapitals, de.capitals) are ported from Hex's \
        GermanCapitals and its build-german-capitals.py.

        The long-press accents of each keyboard language are Hex's lists (#1042), in the \
        order Apple's keyboard shows them.

        Sliding left from the delete key to delete word by word, and back right to get the \
        words back, is Hex's delete swipe, ported (#609).

        The keyboard's bilingual autocorrect follows Hex's: the second language fixes a typo \
        only it can fix but never guesses a name, the last words typed choose between two \
        fixes, a word of the other language typed after words of that language stays, and a \
        second language whose dictionary accepts any word is left out.
        """

    private static let grammalecteNotice = """
        The French spatial autocorrect model (fr.hextm) keeps only the words the \
        "Classique" French dictionary of Grammalecte accepts (LibreOffice's fr_FR \
        dictionary, version 7.7). That dictionary is licensed under the Mozilla Public \
        License, version 2.0 (https://mozilla.org/MPL/2.0/). Its source form is \
        available at https://github.com/LibreOffice/dictionaries/tree/master/fr_FR. \
        The model file fr.hextm, derived from it, is offered under the same licence.
        """

    private static let rlaESNotice = """
        The Spanish swipe typing and spatial autocorrect model (es.hextm) is Hex's file, \
        unmodified (https://github.com/anomalyco/hex, commit c14df5a4). It keeps only \
        the spellings of the RLA-ES Hunspell dictionaries (es_ES and es_MX), coordinated \
        by Santiago Bosio, used under the Mozilla Public License, version 1.1 \
        (https://www.mozilla.org/MPL/1.1/). Their source form is available at \
        https://github.com/LibreOffice/dictionaries/tree/762abe74008b94b2ff06db6f4024b59a8254c467/es. \
        The model file es.hextm, derived from them, is offered under the same licence.
        """

    /// SCOWL's notice: what Dictus takes from it, then the whole Copyright file of the pinned
    /// release, read from the bundle so the text shown is the one distributed.
    ///
    /// WHY the whole file: the sizes used hold other people's material, each with a notice to
    /// carry (WordNet, VarCon, and Ispell's word lists inside VarCon).
    private var scowlNotice: String {
        let use = """
            The English spatial autocorrect model (en.hextm) and the English keyboard's word \
            list (en_frequency.json, en_spellcheck.dict) keep only words of SCOWL (Spell \
            Checker Oriented Word Lists, version 2020.12.07) and VarCon, sizes up to 70, \
            besides one- and two-letter words and Hex's extra words. They are modified \
            versions: lowercased, filtered, and given frequencies from Google Books. The word \
            list also keeps 32 contractions without their apostrophe ("thats"), from the \
            keyboard's own table. It takes nothing from sizes 80 and 95, which the notice \
            below also describes.
            """
        guard let url = Bundle.main.url(forResource: "SCOWL-Copyright", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return use + "\n\nCopyright 2000-2018 by Kevin Atkinson. http://wordlist.aspell.net"
        }
        return use + "\n\n" + text
    }

    /// The SIL Open Font License shipped with the DM Sans files (#913), read from the
    /// bundle so the text shown is the one distributed. OFL 1.1 asks for the license
    /// to accompany the font.
    private var dmSansLicense: String {
        guard let url = Bundle.main.url(forResource: "OFL", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return "Copyright 2014 The DM Sans Project Authors. SIL Open Font License, Version 1.1."
        }
        return text
    }

    private func licenseBlock(name: String, author: String, url: String, license: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(name)
                .font(.dictusSubheading)

            Text(author)
                .font(.dictusCaption)
                .foregroundColor(.secondary)

            if let link = URL(string: url) {
                Link(url, destination: link)
                    .font(.dictusCaption)
            }

            Text(license)
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(.secondary)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemBackground))
                .cornerRadius(8)
        }
    }

    /// Standard MIT license text with customizable copyright line.
    private func mitLicense(copyright: String) -> String {
        """
        MIT License

        \(copyright)

        Permission is hereby granted, free of charge, to any person obtaining a copy \
        of this software and associated documentation files (the "Software"), to deal \
        in the Software without restriction, including without limitation the rights \
        to use, copy, modify, merge, publish, distribute, sublicense, and/or sell \
        copies of the Software, and to permit persons to whom the Software is \
        furnished to do so, subject to the following conditions:

        The above copyright notice and this permission notice shall be included in all \
        copies or substantial portions of the Software.

        THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
        IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, \
        FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE \
        AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER \
        LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
        OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE \
        SOFTWARE.
        """
    }

    /// The OpenMDW License Agreement, version 1.1, in full, under the model's notice of origin.
    ///
    /// WHY IN FULL, unlike the Apache short form below: the agreement is short, and its one
    /// condition on distribution is to retain "a copy of this agreement". Transcribed from
    /// openmdw.ai/license/1-1, read 2026-09-14. Legal text, so it stays in English, like the
    /// other licences on this screen.
    private func openMDWLicense(notice: String) -> String {
        """
        \(notice)

        OpenMDW License Agreement, version 1.1 (OpenMDW-1.1)

        By exercising rights granted to you under this agreement, you accept and agree to its terms.

        As used in this agreement, "Model Materials" means the materials provided to you under this \
        agreement, consisting of: (1) one or more machine learning models (including architecture and \
        parameters); and (2) all related artifacts (including associated data, documentation and \
        software) that are provided to you hereunder.

        Subject to your compliance with this agreement, permission is hereby granted, free of charge, \
        to deal in the Model Materials without restriction, including under all copyright, patent, \
        database, and trade secret rights included or embodied therein.

        If you distribute any portion of the Model Materials, you shall retain in your distribution \
        (1) a copy of this agreement, and (2) all copyright notices and other notices of origin \
        included in the Model Materials that are applicable to your distribution.

        If you file, maintain, or voluntarily participate in a lawsuit against any person or entity \
        asserting that the Model Materials directly or indirectly infringe any patent or copyright, \
        then all rights and grants made to you hereunder are terminated, unless that lawsuit was in \
        response to a corresponding lawsuit first brought against you.

        This agreement does not impose any restrictions or obligations with respect to any use, \
        modification, or sharing of any outputs generated by using the Model Materials.

        THE MODEL MATERIALS ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, \
        INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR \
        PURPOSE, TITLE, NONINFRINGEMENT, ACCURACY, OR THE ABSENCE OF LATENT OR OTHER DEFECTS OR \
        ERRORS, WHETHER OR NOT DISCOVERABLE, ALL TO THE GREATEST EXTENT PERMISSIBLE UNDER APPLICABLE LAW.

        YOU ARE SOLELY RESPONSIBLE FOR (1) CLEARING RIGHTS OF OTHER PERSONS THAT MAY APPLY TO THE \
        MODEL MATERIALS OR ANY USE THEREOF, INCLUDING WITHOUT LIMITATION ANY PERSON'S COPYRIGHTS OR \
        OTHER RIGHTS INCLUDED OR EMBODIED IN THE MODEL MATERIALS; (2) OBTAINING ANY NECESSARY \
        CONSENTS, PERMISSIONS OR OTHER RIGHTS REQUIRED FOR ANY USE OF THE MODEL MATERIALS; OR \
        (3) PERFORMING ANY DUE DILIGENCE OR UNDERTAKING ANY OTHER INVESTIGATIONS INTO THE MODEL \
        MATERIALS OR ANYTHING INCORPORATED OR EMBODIED THEREIN.

        IN NO EVENT SHALL THE PROVIDERS OF THE MODEL MATERIALS BE LIABLE FOR ANY CLAIM, DAMAGES OR \
        OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF \
        OR IN CONNECTION WITH THE MODEL MATERIALS, THE USE THEREOF OR OTHER DEALINGS THEREIN.
        """
    }

    /// Short-form Apache 2.0 license notice (Section 4d compliant).
    /// Uses the standard boilerplate rather than the full 175-line text,
    /// which is the common practice for in-app attribution screens.
    private func apache2License(copyright: String) -> String {
        """
        Apache License, Version 2.0

        \(copyright)

        Licensed under the Apache License, Version 2.0 (the "License"); \
        you may not use this file except in compliance with the License. \
        You may obtain a copy of the License at

            http://www.apache.org/licenses/LICENSE-2.0

        Unless required by applicable law or agreed to in writing, software \
        distributed under the License is distributed on an "AS IS" BASIS, \
        WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. \
        See the License for the specific language governing permissions and \
        limitations under the License.
        """
    }
}
