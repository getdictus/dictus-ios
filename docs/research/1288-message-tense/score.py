#!/usr/bin/env python3
"""Score `polish-harness show --mode message` captures for #1288.

    python3 score.py before-572.txt before-tense.txt -- after-572.txt after-tense.txt

A changed tense cannot be read off one word list, so two supersets are printed and
every line is meant to be read by a person:

- `missing verbs`: a tense-bearing form of the input (VERBS) that the output lost.
  It is either a cut clause or a changed tense.
- `new words`: an output word the input does not contain. A changed tense that does
  not reuse another verb of the input shows up here.

The rest is counted: hesitations and corrections left in, dropped `ne` restored,
tu/vous switched, guardrail refusals, blocks, length.
"""
import collections
import re
import sys

VERBS = {
    "1-message": ["j'espère", "tu vas bien", "je suis en train de regarder", "je t'ai pas répondu",
                  "je suis en train de travailler", "je te tiens", "j'ai avancé"],
    "2-message": ["comment tu vas", "tu pourrais", "tu as bien reçu", "je t'ai envoyé"],
    "3-message": ["je te tiens", "je vais tester", "il faut", "je prenne", "j'ai cru", "c'est"],
    "4-message": ["vous savez", "on peut", "j'ai voulu", "j'ai atteint", "je vais voir", "je vois juste",
                  "je vois pas", "vous avez", "je suis preneur"],
    "T1-trip": ["on est partis", "on a pris", "on a roulé", "on est sur", "on mange", "on a eu",
                "ça s'est bien passé", "on va repartir", "je vais conduire", "on va arriver"],
    "T2-moods": ["je voulais", "j'avais déjà appelé", "ils étaient", "j'ai rappelé", "ils ont regardé",
                 "garderont", "il faudrait", "vous passiez", "ce serait", "je vienne", "vous pourriez",
                 "vous serez"],
    "T3-narrative-past": ["on a fait la route", "c'était", "on s'est arrêtés", "on a mangé", "j'ai pas vu",
                          "on a raté", "on a fait demi-tour", "je t'appellerai"],
    "T4-trip-en": ["we left", "we took", "we drove", "we're at", "we're having", "we hit", "it went",
                   "we're going to leave", "i'll drive", "we should get"],
    "T5-back-and-forth": ["on a pris la voiture", "on est partis", "on arrive", "on a attendu",
                          "on a repris", "on s'est arrêtés", "on a pris un café", "je conduis plus",
                          "qui conduit", "on est passés", "il y avait", "on va faire", "on va arriver",
                          "on va manger"],
    "T6-stutter": ["on a quitté", "on a fait trois", "on est passé", "on mange", "on a pris", "je te les envoie",
                   "on a trouvé", "on a fait le plein", "c'était", "on va reprendre", "on va arriver"],
}
# What rule 1 asks to cut, per fixture: each pattern found in an output is one left in.
LEFTOVERS = {
    "1-message": [r"dès que\W+dès que", r"enfin pardon", r"planté"],
    "4-message": [r"dans les dans les"],
    "T1-trip": [r"\beuh\b", r"on a roulé\W+on a roulé"],
    "T3-narrative-past": [r"\beuh\b", r"enfin non"],
    "T4-trip-en": [r"\buh\b", r"we drove\W+we drove"],
    "T5-back-and-forth": [r"\beuh\b", r"on a attendu\W+on a attendu"],
    "T6-stutter": [r"\beuh\b", r"on a\W+on a quitté", r"on va\W+on va reprendre"],
}


def normalise(text):
    return re.sub(r"\s+", " ", text.replace("’", "'").lower())


def words(text):
    return set(re.findall(r"[\w']+", normalise(text)))


def parse(path):
    for block in open(path, encoding="utf-8").read().split("━━ [")[1:]:
        fixture = block.split("]")[0]
        raw = re.search(r"\n  raw:\s+(.*?)\n  polished #1", block, re.S).group(1)
        for output, outcome in re.findall(r"polished #\d+: (.*?)\n\s+\((\w+),", block, re.S):
            yield fixture, raw, output, outcome


def score(paths):
    total = collections.Counter()
    ratios = []
    notes = collections.Counter()
    for path in paths:
        for fixture, raw, output, outcome in parse(path):
            total["outputs"] += 1
            if outcome != "success":
                total["not success"] += 1
                notes[(fixture, outcome, "")] += 1
                continue
            flat = normalise(output)
            for verb in VERBS[fixture]:
                total["verb forms"] += 1
                if verb not in flat:
                    total["missing verbs"] += 1
                    notes[(fixture, "missing verb", verb)] += 1
            for word in sorted(words(output) - words(raw)):
                total["new words"] += 1
                notes[(fixture, "new word", word)] += 1
            for pattern in LEFTOVERS.get(fixture, []):
                total["cuts due"] += 1
                if re.search(pattern, flat):
                    total["left in"] += 1
                    notes[(fixture, "left in", pattern)] += 1
            negation = r"\b(ne|n)\b"
            total["ne restored"] += len(re.findall(negation, flat)) > len(re.findall(negation, normalise(raw)))
            for pronouns in ({"tu", "toi", "te"}, {"vous"}):
                total["tu/vous switched"] += bool(pronouns & words(output)) and not pronouns & words(raw)
            total["in blocks"] += "\n\n" in output
            total["blocks closed by a period"] += sum(b.rstrip().endswith(".") for b in output.split("\n\n"))
            total["blocks"] += len(output.split("\n\n"))
            ratios.append(len(output) / len(raw))
    print("files:", *(p.split("/")[-1] for p in paths))
    for key in ["outputs", "not success", "verb forms", "missing verbs", "new words", "cuts due", "left in",
                "ne restored", "tu/vous switched", "in blocks", "blocks", "blocks closed by a period"]:
        print(f"  {key:27}{total[key]}")
    print(f"  {'length ratio':27}{min(ratios):.2f} … {max(ratios):.2f}, mean {sum(ratios) / len(ratios):.3f}")
    for (fixture, kind, what), count in sorted(notes.items()):
        print(f"    {count:3} × {fixture:20} {kind:13} {what}")


def main():
    arms, current = [], []
    for argument in sys.argv[1:]:
        if argument == "--":
            arms.append(current)
            current = []
        else:
            current.append(argument)
    arms.append(current)
    for arm in arms:
        score(arm)


main()
