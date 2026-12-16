#!/usr/bin/env python3
"""
lexique_forms.py -- Size #1261 and write the word lists of the two fixes.

Reads Lexique 3.83 (the TSV `scripts/curate_fr_dictionary.py` downloads) and the two
files the French trie is built from, `DictusKeyboard/Resources/fr_frequency.json` and
`scripts/fr_trie_only_words.json`.

    python3 -I docs/research/1261-rare-verb-forms/lexique_forms.py Lexique383.tsv <out dir>

Prints the size of the problem and writes to <out dir>:
- `option-a.json`: option (a), every Lexique form of each verb lemma one of whose forms
  is in fr_trie_only_words.json, that the trie lacks, at its Lexique count;
- `option-a-prime.json`: option (a'), option (a) plus the regular endings of each such
  verb in -er that Lexique does not attest, derived from the forms it does: the present's
  -e form takes -s and -nt (`temporise` -> `temporises`, `temporisent`), the infinitive
  takes -ez (`temporiser` -> `temporisez`), the participle in -é takes -e, -s and -es
  (`temporisé` -> `temporisée`, `temporisés`, `temporisées`). A derived form has no
  Lexique count, so it takes the lowest, 1;
- `option-b.json`: option (b), every Lexique form the trie lacks, at count 1 (the
  builder then has to store it without suggestion weight, see README);
- `affected-verbs.tsv`: per verb lemma, its forms in the trie-only file and its forms
  missing from the trie.
The count is the curation script's: max over a form's rows of 0.7 x films + 0.3 x books,
times 100, at least 1.
"""

import collections
import json
import os
import sys
import unicodedata

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")


def without_accents(word):
    return "".join(c for c in unicodedata.normalize("NFD", word) if not unicodedata.combining(c))


def trie_word(word):
    """The word as tools/dict_builder.py keeps it, or None when it drops it."""
    w = word.lower().strip()
    if not w or " " in w or "-" in w:
        return None
    return w


def main():
    tsv, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    freq_list = json.load(open(os.path.join(ROOT, "DictusKeyboard/Resources/fr_frequency.json"), encoding="utf-8"))
    trie_only = json.load(open(os.path.join(ROOT, "scripts/fr_trie_only_words.json"), encoding="utf-8"))
    trie = {w for w in map(trie_word, list(freq_list) + list(trie_only)) if w}

    count = {}                                   # form -> Lexique count, as the curation script computes it
    lemmas = collections.defaultdict(set)        # verb lemma -> its forms
    lemmas_of = collections.defaultdict(set)     # form -> its verb lemmas
    present_e = collections.defaultdict(set)     # verb lemma -> its present 3rd singular forms in -e
    with open(tsv, encoding="utf-8") as f:
        header = f.readline().rstrip("\n").split("\t")
        col = {name: header.index(name) for name in ("ortho", "lemme", "cgram", "freqfilms2", "freqlivres", "infover")}
        for line in f:
            parts = line.rstrip("\n").split("\t")
            form = parts[col["ortho"]].strip().lower()
            if not form:
                continue
            freq = float(parts[col["freqfilms2"]] or 0) * 0.7 + float(parts[col["freqlivres"]] or 0) * 0.3
            count[form] = max(count.get(form, 0), max(1, int(freq * 100)))
            if parts[col["cgram"]] in ("VER", "AUX"):
                lemma = parts[col["lemme"]].strip().lower()
                lemmas[lemma].add(form)
                lemmas_of[form].add(lemma)
                if "ind:pre:3s" in parts[col["infover"]] and form.endswith("e"):
                    present_e[lemma].add(form)

    # Verbs with a form in the trie-only file (#1016's accented forms below the cut).
    affected = {}
    for lemma, forms in lemmas.items():
        in_file = sorted(f for f in forms if f in trie_only)
        if not in_file:
            continue
        missing = sorted(f for f in forms if trie_word(f) and trie_word(f) not in trie)
        affected[lemma] = (in_file, missing)

    plain_missing = {l: [f for f in m if without_accents(f) == f] for l, (_, m) in affected.items()}
    verbs_with_plain_gap = [l for l, m in plain_missing.items() if m]
    endings = collections.Counter()
    for lemma in verbs_with_plain_gap:
        for form in plain_missing[lemma]:
            for end in ("ez", "es", "er", "e"):
                if form.endswith(end):
                    endings[end] += 1
                    break

    trie_only_verb_forms = [w for w in trie_only if w in lemmas_of]
    print(f"trie words: {len(trie)}")
    print(f"trie-only forms: {len(trie_only)}, of which verb forms: {len(trie_only_verb_forms)}")
    print(f"verb lemmas with a form in the trie-only file: {len(affected)}")
    print(f"  ... with at least one accent-free form missing from the trie: {len(verbs_with_plain_gap)}")
    print(f"  accent-free forms missing: {sum(len(m) for m in plain_missing.values())}"
          f" (ending -ez {endings['ez']}, -es {endings['es']}, -er {endings['er']}, -e {endings['e']})")
    print(f"  all forms missing (option a): {len({f for _, m in affected.values() for f in m})}")

    option_a = {f: count[f] for _, m in affected.values() for f in m}
    option_a_prime = dict(option_a)
    for lemma in affected:
        if not lemma.endswith("er") or not trie_word(lemma) or "'" in lemma:
            continue
        derived = {f + "s" for f in present_e[lemma]} | {f + "nt" for f in present_e[lemma]}
        derived.add(lemma[:-2] + "ez")
        participle = lemma[:-2] + "\u00e9"
        derived |= {participle, participle + "e", participle + "s", participle + "es"}
        for form in derived:
            if form not in trie and form not in option_a_prime:
                option_a_prime[form] = count.get(form, 1)
    print(f"option a' adds {len(option_a_prime)} forms ({len(option_a_prime) - len(option_a)} derived)")
    option_b = {w: 1 for w in (trie_word(f) for f in count) if w and w not in trie and "'" not in w}
    print(f"option a adds {len(option_a)} forms; option b adds {len(option_b)} forms")

    def dump(name, data):
        with open(os.path.join(out, name), "w", encoding="utf-8") as f:
            json.dump(dict(sorted(data.items(), key=lambda x: (-x[1], x[0]))), f, ensure_ascii=False,
                      separators=(",", ":"))

    dump("option-a.json", option_a)
    dump("option-a-prime.json", option_a_prime)
    dump("option-b.json", option_b)
    with open(os.path.join(out, "affected-verbs.tsv"), "w", encoding="utf-8") as f:
        f.write("lemma\tlemma_count\tin_trie_only\tmissing_from_trie\n")
        for lemma in sorted(affected, key=lambda l: (-count.get(l, 0), l)):
            in_file, missing = affected[lemma]
            f.write(f"{lemma}\t{count.get(lemma, 0)}\t{' '.join(in_file)}\t{' '.join(missing)}\n")


if __name__ == "__main__":
    main()
