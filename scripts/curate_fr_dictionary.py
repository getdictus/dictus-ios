#!/usr/bin/env python3
"""
Curate French frequency dictionary from Lexique 3.83.

Downloads Lexique383.tsv, filters to top 40K words by combined frequency
(70% film subtitles + 30% books), adds SMS abbreviations and common proper nouns.
Outputs JSON {word: count} where higher count = more common.
Also writes scripts/fr_trie_only_words.json, which the trie reads after
fr_frequency.json: the accented forms below the cut whose spelling without accents is
not a word (#1016, `accented_forms_below_cut`), and every other form of the verbs those
forms belong to (#1261, `verb_forms_below_cut`):

    python3 tools/dict_builder.py DictusKeyboard/Resources/fr_frequency.json \
        scripts/fr_trie_only_words.json DictusKeyboard/Resources/fr_spellcheck.dict
"""

import json
import os
import sys
import unicodedata
import urllib.request

LEXIQUE_URL = "http://www.lexique.org/databases/Lexique383/Lexique383.tsv"
TSV_FILE = "Lexique383.tsv"
OUTPUT = os.path.join(os.path.dirname(__file__), "..", "DictusKeyboard", "Resources", "fr_frequency.json")
# Words for the trie only (#1016, #1261), not bundled: `tools/dict_builder.py` reads it after
# fr_frequency.json (`tools/onboard_language.py build-dicts fr` passes it).
TRIE_ONLY_OUTPUT = os.path.join(os.path.dirname(__file__), "fr_trie_only_words.json")

# --- SMS / texting abbreviations with moderate frequency counts ---
SMS_ABBREVS = {
    "mdr": 500, "stp": 400, "bcp": 300, "jsp": 250, "slt": 200,
    "tkt": 200, "ptdr": 150, "pk": 150, "pcq": 150, "dsl": 150,
    "bjr": 100, "msg": 100, "rdv": 100, "tps": 100, "bsr": 80,
    "cc": 80, "cv": 80, "pb": 70, "svp": 70, "mtn": 60,
    "jpp": 60, "osef": 60, "tmtc": 50, "bg": 50, "ptn": 50,
    "oklm": 40, "tg": 40, "cad": 40, "jtm": 40, "jsuis": 40,
    "chui": 40, "bref": 40, "wsh": 35, "tqt": 35,
    "askip": 30, "deso": 30, "biz": 30, "att": 30,
    "omg": 25, "lol": 25, "btw": 25, "asap": 20, "fyi": 20,
    "imo": 20, "tlm": 20, "pq": 20, "nrv": 15, "sms": 15,
    "snap": 15, "insta": 15, "fb": 15,
}

# --- Common proper nouns (lowercased in dictionary, freq count 50) ---
PROPER_NOUNS = [
    # French cities
    "paris", "lyon", "marseille", "toulouse", "nice", "nantes", "strasbourg",
    "montpellier", "bordeaux", "lille", "rennes", "reims", "toulon", "grenoble",
    "dijon", "angers", "nimes", "clermont-ferrand", "rouen", "tours",
    "limoges", "amiens", "perpignan", "metz", "besancon", "orleans",
    "caen", "mulhouse", "brest", "avignon", "cannes", "antibes",
    "saint-etienne", "le havre", "aix-en-provence", "boulogne", "versailles",
    "nancy", "pau", "poitiers", "calais", "dunkerque", "valence",
    "ajaccio", "bastia", "colmar", "troyes", "chambery", "bayonne",

    # Countries
    "france", "espagne", "allemagne", "italie", "angleterre", "belgique",
    "suisse", "canada", "japon", "chine", "russie", "inde",
    "bresil", "maroc", "algerie", "tunisie", "senegal", "portugal",
    "grece", "turquie", "egypte", "mexique", "argentine", "colombie",
    "australie", "irlande", "ecosse", "pays-bas", "pologne", "roumanie",
    "hongrie", "autriche", "suede", "norvege", "danemark", "finlande",
    "ukraine", "israel", "liban", "iran", "irak", "syrie",
    "coree", "vietnam", "thailande", "indonesie", "pakistan", "afghanistan",
    "nigeria", "cameroun", "kenya", "afrique", "europe", "amerique", "asie",

    # Common first names (French)
    "pierre", "marie", "jean", "jacques", "louis", "philippe",
    "michel", "nicolas", "thomas", "antoine", "paul", "julie",
    "sophie", "claire", "anne", "catherine", "isabelle", "nathalie",
    "patrick", "christophe", "laurent", "stephane", "sylvie", "sandrine",
    "valerie", "veronique", "dominique", "pascal", "alain", "bernard",
    "christian", "daniel", "eric", "serge", "olivier", "thierry",
    "jerome", "bruno", "denis", "herve", "franck", "cedric",
    "arnaud", "romain", "alexandre", "maxime", "mathieu", "julien",
    "florian", "adrien", "hugo", "lucas", "leo", "gabriel",
    "raphael", "arthur", "louis", "emma", "jade", "louise",
    "alice", "chloe", "lina", "mila", "rose", "lea",
    "manon", "camille", "sarah", "laura", "marine", "emilie",
    "audrey", "lucie", "margaux", "charlotte", "mathilde", "clara",

    # International first names commonly used in France
    "mohamed", "ahmed", "karim", "youssef", "fatima", "aisha",
    "david", "william", "james", "john", "robert", "michael",
    "maria", "anna", "elena", "sofia", "luca", "marco",

    # Major world cities
    "londres", "berlin", "madrid", "rome", "bruxelles", "amsterdam",
    "lisbonne", "vienne", "prague", "varsovie", "moscou", "pekin",
    "tokyo", "new york", "washington", "los angeles", "chicago",
    "montreal", "toronto", "quebec", "geneve", "zurich", "berne",
    "barcelone", "milan", "florence", "venise", "naples", "athenes",
    "istanbul", "dubai", "le caire", "casablanca", "dakar", "abidjan",
    "tunis", "alger", "rabat", "beyrouth",

    # Geographic / cultural
    "seine", "loire", "rhone", "garonne", "rhin", "danube",
    "mediterranee", "atlantique", "pacifique", "arctique", "sahara",
    "alpes", "pyrenees", "normandie", "bretagne", "provence",
    "alsace", "bourgogne", "champagne", "corse", "aquitaine",

    # Brands / cultural references commonly typed
    "google", "apple", "facebook", "instagram", "tiktok", "youtube",
    "twitter", "whatsapp", "snapchat", "netflix", "spotify", "amazon",
    "uber", "airbnb", "wikipedia", "linkedin", "telegram", "discord",

    # Sports / cultural
    "psg", "olympique", "marseillaise", "sorbonne", "louvre", "eiffel",
]


# --- Words reported missing in the field, below the top-40K cut ---
# Each keeps its own Lexique count, so it ranks where the corpus puts it. Before
# this list, "vocaux" was corrected to "bocaux" and "stylé" to "style" (#500).
FIELD_REPORTED_WORDS = [
    "vocaux",
    "stylé", "stylée", "stylés", "stylées",
    # Halves of Latin locutions French writes as two words. Lexique lists
    # "curriculum vitae" only as one two-word entry, which dict_builder.py drops for
    # its space, and has no "ex aequo" at all, so the trie knew neither half: typed
    # with its ligature, "vitæ" became "vite" and "æquo" "qui" (#1042). The
    # dictionary spells them without the ligature, as it spells "coeur";
    # `Ligature.spelledOut` is how the keyboard finds the typed form.
    "vitae", "aequo",
]


def download_lexique():
    """Download Lexique 3.83 TSV if not already present."""
    if os.path.exists(TSV_FILE):
        print(f"[INFO] Using existing {TSV_FILE}")
        return
    print(f"[INFO] Downloading Lexique 3.83 from {LEXIQUE_URL}...")
    urllib.request.urlretrieve(LEXIQUE_URL, TSV_FILE)
    print(f"[INFO] Downloaded {os.path.getsize(TSV_FILE)} bytes")


def parse_lexique(tsv_path):
    """Parse Lexique TSV and return {word: combined_frequency} dict."""
    word_freq = {}

    with open(tsv_path, "r", encoding="utf-8") as f:
        header = f.readline().strip().split("\t")
        # Find column indices
        try:
            ortho_idx = header.index("ortho")
        except ValueError:
            # Try alternate column names
            for i, col in enumerate(header):
                if col.strip().lower() in ("ortho", "1_ortho"):
                    ortho_idx = i
                    break
            else:
                print(f"[ERROR] Could not find 'ortho' column. Headers: {header[:10]}")
                sys.exit(1)

        # Find frequency columns
        freqfilms_idx = None
        freqlivres_idx = None
        for i, col in enumerate(header):
            col_clean = col.strip().lower()
            if col_clean in ("freqfilms2", "7_freqfilms2"):
                freqfilms_idx = i
            elif col_clean in ("freqlivres", "6_freqlivres"):
                freqlivres_idx = i

        if freqfilms_idx is None or freqlivres_idx is None:
            # Try numbered columns
            for i, col in enumerate(header):
                if "freqfilm" in col.lower():
                    freqfilms_idx = i
                elif "freqlivr" in col.lower():
                    freqlivres_idx = i

        if freqfilms_idx is None or freqlivres_idx is None:
            print(f"[ERROR] Could not find frequency columns. Headers: {header[:15]}")
            sys.exit(1)

        print(f"[INFO] Columns: ortho={ortho_idx}, freqfilms2={freqfilms_idx}, freqlivres={freqlivres_idx}")

        for line in f:
            parts = line.strip().split("\t")
            if len(parts) <= max(ortho_idx, freqfilms_idx, freqlivres_idx):
                continue

            word = parts[ortho_idx].strip().lower()
            if not word:
                continue

            try:
                ff = float(parts[freqfilms_idx].replace(",", "."))
            except (ValueError, IndexError):
                ff = 0.0
            try:
                fl = float(parts[freqlivres_idx].replace(",", "."))
            except (ValueError, IndexError):
                fl = 0.0

            # Combined frequency: 70% films, 30% books
            freq = ff * 0.7 + fl * 0.3

            # Keep highest frequency for each word (Lexique has multiple POS entries)
            if freq > word_freq.get(word, 0):
                word_freq[word] = freq

    return word_freq


def without_accents(word):
    """`word` with its combining marks removed: "décalée" -> "decalee", "ça" -> "ca".
    A ligature (œ, æ) has no decomposition and stays."""
    return "".join(c for c in unicodedata.normalize("NFD", word) if not unicodedata.combining(c))


def accented_forms_below_cut(word_freq, freq_dict):
    """The accented Lexique forms the top-40K cut leaves out, at their Lexique count (#1016).

    A French typist types fast without accents ("decalee"), and the keyboard puts the
    accents back from the trie. The cut keeps "décalé" but drops inflected forms such as
    "décalée", "téléchargées", "repassées", so "decalee" stayed as typed and "repassees"
    became "dépassées". A form is added only when its spelling without accents is not a
    word: neither a Lexique word written without accents nor the accent-free spelling of
    a word already in `freq_dict`. So no word typed correctly without accents can be read
    as one of these forms, which is what keeps the addition from breaking a word.
    Measured on the keyboard bench (#954, PR for #1016): 0 new broken word.
    Returns them most frequent first; `main` writes them to the trie-only file.
    """
    taken = {without_accents(w) for w in freq_dict}
    taken |= {w for w in word_freq if without_accents(w) == w}
    added = {}
    for word, freq in word_freq.items():
        if freq <= 0 or word in freq_dict or any(c in word for c in " -'"):
            continue
        plain = without_accents(word)
        if plain == word or plain in taken:
            continue
        added[word] = max(1, int(freq * 100))
    # Most frequent first, then alphabetical, so the output does not depend on Lexique's row order.
    return dict(sorted(added.items(), key=lambda x: (-x[1], x[0])))


def parse_verb_forms(tsv_path):
    """The verbs of Lexique: ({lemma: its forms}, {lemma: its present 3rd singular forms in -e}).

    Lexique has one row per form and part of speech; a verb row (cgram VER or AUX) names
    its lemma, the infinitive, and its tenses in `infover` ("ind:pre:3s;sub:pre:1s;...").
    """
    forms = {}
    present_e = {}
    with open(tsv_path, "r", encoding="utf-8") as f:
        header = f.readline().rstrip("\n").split("\t")
        col = {name: header.index(name) for name in ("ortho", "lemme", "cgram", "infover")}
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) <= max(col.values()) or parts[col["cgram"]] not in ("VER", "AUX"):
                continue
            form = parts[col["ortho"]].strip().lower()
            lemma = parts[col["lemme"]].strip().lower()
            if not form or not lemma:
                continue
            forms.setdefault(lemma, set()).add(form)
            if "ind:pre:3s" in parts[col["infover"]] and form.endswith("e"):
                present_e.setdefault(lemma, set()).add(form)
    return forms, present_e


def verb_forms_below_cut(tsv_path, word_freq, freq_dict, accented):
    """Every other form of each verb `accented_forms_below_cut` adds a form of (#1261).

    #1016 added "visualisée" and "visualisées" below the cut, but "visualiser" is below
    it too, and so are "visualise", "visualises" and "visualisez". Typed right, each of
    them was then an unknown word with one close reading, "visualisée", and the keyboard
    wrote it. So for each verb with a form in `accented`, this adds every form the trie
    would still lack:
    - the forms Lexique lists, at their Lexique count;
    - for a verb in -er, the regular endings Lexique does not list, at count 1. Lexique
      only lists forms seen in its corpora: it has "visualises" but not "temporises".
      They are derived from forms it does list, and only where the stem cannot change:
      the present's -e form takes -s and -nt ("temporise" -> "temporises",
      "temporisent"), the infinitive -ez ("temporisez"), the participle in -é takes -e,
      -s and -es.
    Measured on the keyboard bench (#954, docs/research/1261-rare-verb-forms): of the
    4,222 accent-free forms of these verbs ending in -e, -es, -ez or -er, typed right,
    the keyboard kept 1,106 before and 4,130 after, and no word of any other run moved.
    """
    def in_trie(word):
        # tools/dict_builder.py drops a word with a space or a hyphen.
        return bool(word) and " " not in word and "-" not in word

    trie = {w for w in list(freq_dict) + list(accented) if in_trie(w)}
    forms, present_e = parse_verb_forms(tsv_path)
    added = {}
    for lemma, lemma_forms in forms.items():
        if not any(f in accented for f in lemma_forms):
            continue
        for form in lemma_forms:
            if in_trie(form) and form not in trie:
                added[form] = max(1, int(word_freq.get(form, 0) * 100))
        if not lemma.endswith("er") or not in_trie(lemma) or "'" in lemma:
            continue
        stem = lemma[:-2]
        derived = {stem + "ez", stem + "é", stem + "ée", stem + "és", stem + "ées"}
        for form in present_e.get(lemma, ()):
            derived |= {form + "s", form + "nt"}
        for form in derived:
            if form not in trie and form not in added:
                added[form] = max(1, int(word_freq.get(form, 0) * 100))
    return dict(sorted(added.items(), key=lambda x: (-x[1], x[0])))


def main():
    download_lexique()
    print("[INFO] Parsing Lexique 3.83...")
    word_freq = parse_lexique(TSV_FILE)
    print(f"[INFO] Parsed {len(word_freq)} unique words from Lexique")

    # Filter: freq > 0, sort descending
    filtered = {w: f for w, f in word_freq.items() if f > 0}
    sorted_words = sorted(filtered.items(), key=lambda x: -x[1])

    # Take top 40,000
    top_words = sorted_words[:40000]

    # Convert to {word: count} where count = max(1, int(freq * 100))
    freq_dict = {}
    for word, freq in top_words:
        count = max(1, int(freq * 100))
        freq_dict[word] = count

    print(f"[INFO] Top words: {len(freq_dict)} entries")

    # Add SMS abbreviations (don't overwrite existing higher-frequency words)
    added_sms = 0
    for word, count in SMS_ABBREVS.items():
        if word not in freq_dict:
            freq_dict[word] = count
            added_sms += 1
    print(f"[INFO] Added {added_sms} SMS abbreviations")

    # Add proper nouns (don't overwrite existing higher-frequency words)
    added_proper = 0
    for word in PROPER_NOUNS:
        word = word.strip().lower()
        if word and word not in freq_dict:
            freq_dict[word] = 50
            added_proper += 1
    print(f"[INFO] Added {added_proper} proper nouns")

    # Add field-reported words at their Lexique count
    added_field = 0
    for word in FIELD_REPORTED_WORDS:
        if word not in freq_dict:
            freq_dict[word] = max(1, int(word_freq.get(word, 0) * 100))
            added_field += 1
    print(f"[INFO] Added {added_field} field-reported words")

    # WHY a second file and not fr_frequency.json: the keyboard keeps only the 10,000
    # most frequent words of fr_frequency.json (`FrequencyDictionary.maxWords`), and no
    # accented form below the cut reaches them, so in the JSON they would change nothing
    # but the parse: measured with `FrequencyDictionary.load`, its peak goes from 3.0 MB
    # to 7.4 MB above the baseline, in the keyboard's memory budget (~177 MB measured on iPhone 15 Pro Max (#992), varies by device). The trie, memory-
    # mapped, is where they act.
    accented = accented_forms_below_cut(word_freq, freq_dict)
    verb_forms = verb_forms_below_cut(TSV_FILE, word_freq, freq_dict, accented)
    trie_only = dict(sorted({**accented, **verb_forms}.items(), key=lambda x: (-x[1], x[0])))
    with open(os.path.abspath(TRIE_ONLY_OUTPUT), "w", encoding="utf-8") as f:
        json.dump(trie_only, f, ensure_ascii=False, separators=(",", ":"))
    print(f"[INFO] Wrote {len(accented)} accented forms below the top-40K cut and "
          f"{len(verb_forms)} other forms of their verbs to {TRIE_ONLY_OUTPUT}")

    # Output
    output_path = os.path.abspath(OUTPUT)
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    with open(output_path, "w", encoding="utf-8") as f:
        json.dump(freq_dict, f, ensure_ascii=False, separators=(",", ":"))

    print(f"[DONE] Wrote {len(freq_dict)} entries to {output_path}")

    # Cleanup downloaded file
    if os.path.exists(TSV_FILE):
        os.remove(TSV_FILE)
        print(f"[INFO] Cleaned up {TSV_FILE}")


if __name__ == "__main__":
    main()
