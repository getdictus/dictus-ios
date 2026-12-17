#!/usr/bin/env python3
"""Score `polish-harness show --mode message` captures for #1288.

    python3 score.py before-572.txt before-tense.txt -- after-572.txt after-tense.txt

A changed tense cannot be read off one word list, so two supersets are printed and
every line is meant to be read by a person:

- `missing verbs`: a tense-bearing form of the input (VERBS) that the output lost.
  It is either a cut clause or a changed tense.
- `new words`: an output word the input does not contain. A changed tense that does
  not reuse another verb of the input shows up here.

`lost time` is separate from both: a duration, hour, day or date of the input (TIMES) that
the output no longer has. With `--times` first, only that check runs, which is how the
13-language and probe captures are read.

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
# What rule 1 asks to cut, per fixture and per kind: each pattern found in an output is one
# left in. The kinds are never added up silently: a hesitation is not a stutter.
LEFTOVERS = {
    "1-message": [("repeat", r"dès que\W+dès que"), ("correction", r"enfin pardon"), ("correction", r"planté")],
    "4-message": [("repeat", r"dans les dans les")],
    "T1-trip": [("hesitation", r"\beuh\b"), ("repeat", r"on a roulé\W+on a roulé")],
    "T3-narrative-past": [("hesitation", r"\beuh\b"), ("correction", r"enfin non")],
    "T4-trip-en": [("hesitation", r"\buh\b"), ("repeat", r"we drove\W+we drove")],
    "T5-back-and-forth": [("hesitation", r"\beuh\b"), ("repeat", r"on a attendu\W+on a attendu")],
    "T6-stutter": [("hesitation", r"\beuh\b"), ("repeat", r"on a\W+on a quitté"),
                   ("repeat", r"on va\W+on va reprendre")],
}
KINDS = ["hesitation", "repeat", "correction"]
# Every duration, hour, day or date an input mentions. A cut that takes one with it is a lost
# fact, and `left in` cannot see it: it reads as a repeat cleaned up. A time the speaker
# corrects ("à midi, enfin non à treize heures") is not listed, since it is meant to go.
TIMES = {
    "2-message": ["tout à l'heure"],
    "4-message": ["ce matin"],
    "T1-trip": ["ce matin", "neuf heures", "deux heures", "dix minutes", "seize heures"],
    "T2-moods": ["hier", "ce matin", "jeudi"],
    "T3-narrative-past": ["hier", "treize heures", "ce soir"],
    "T4-trip-en": ["this morning", "around nine", "two hours", "right now", "ten minutes", "around four"],
    "T5-back-and-forth": ["ce matin", "huit heures", "une demi-heure", "bientôt", "ce soir"],
    "T6-stutter": ["ce matin", "trois heures", "vingt heures"],
    "P1-runon": ["ce matin", "neuf heures", "seize heures"],
    "P2-backandforth": ["ce matin", "huit heures", "une demi-heure", "bientôt", "ce soir"],
    "P3-short": ["une heure"],
    "P4-restate": ["dix heures"],
    "P5-stt-noise": ["ce matin", "trois heures", "vingt heures"],
    "P6-tempsquifache": ["hier soir", "ce matin", "midi"],
    "da-free-form": ["her til morgen", "6 måneder"],
    "da-todo-enumeration": ["januar", "onsdag", "sidste års", "hele ugen"],
    "de-free-form": ["heute morgen", "6 monaten"],
    "de-todo-enumeration": ["januar", "mittwoch", "letzten jahr", "ganze woche"],
    "es-free-form": ["esta mañana", "6 meses"],
    "es-todo-enumeration": ["enero", "miércoles", "año pasado", "toda la semana"],
    "it-free-form": ["stamattina", "6 mesi"],
    "it-todo-enumeration": ["gennaio", "mercoledì", "anno scorso", "tutta la settimana"],
    "ja-free-form": ["今朝", "6か月"],
    "ja-todo-enumeration": ["1月", "水曜日", "去年", "一週間"],
    "ko-free-form": ["오늘 아침", "6개월"],
    "ko-todo-enumeration": ["1월", "수요일", "작년", "일주일"],
    "nb-free-form": ["i morges", "6 måneder"],
    "nb-todo-enumeration": ["januar", "onsdag", "fjorårets", "hele uka"],
    "nl-free-form": ["vanochtend", "6 maanden"],
    "nl-todo-enumeration": ["januari", "woensdag", "vorig jaar", "hele week"],
    "pt-free-form": ["hoje de manhã", "6 meses"],
    "pt-todo-enumeration": ["janeiro", "quarta", "ano passado", "semana toda"],
    "sv-free-form": ["i morse", "6 månader"],
    "sv-todo-enumeration": ["januari", "onsdag", "fjolårets", "hela veckan"],
    "tr-free-form": ["bu sabah", "6 ay"],
    "tr-todo-enumeration": ["ocak", "çarşamba", "geçen yıl", "bütün hafta"],
    "vi-free-form": ["sáng nay", "6 tháng"],
    "vi-todo-enumeration": ["tháng một", "thứ tư", "năm ngoái", "cả tuần"],
    "zh-free-form": ["今天早上", "六个月"],
    "zh-todo-enumeration": ["一月", "周三", "去年", "整个星期"],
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


def lost_times(paths):
    """Count every time expression of TIMES, and name each one an output lost."""
    due, lost, outputs = 0, [], 0
    for path in paths:
        seen = collections.Counter()
        for fixture, raw, output, outcome in parse(path):
            seen[fixture] += 1
            if outcome != "success" or fixture not in TIMES:
                continue
            outputs += 1
            for time in TIMES[fixture]:
                assert time in normalise(raw), f"{fixture} does not say {time}"
                due += 1
                if time not in normalise(output):
                    lost.append(f"{path.split('/')[-1]} {fixture} #{seen[fixture]}: {time}")
    print(f"  {'lost times':27}{len(lost)} of {due}, over {outputs} outputs that had one to keep")
    for line in lost:
        print(f"      lost: {line}")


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
            for kind, pattern in LEFTOVERS.get(fixture, []):
                for key in ("cuts", kind):
                    total[key + " due"] += 1
                    total[key + " left in"] += bool(re.search(pattern, flat))
                if re.search(pattern, flat):
                    notes[(fixture, kind + " left in", pattern)] += 1
            negation = r"\b(ne|n)\b"
            total["ne restored"] += len(re.findall(negation, flat)) > len(re.findall(negation, normalise(raw)))
            for pronouns in ({"tu", "toi", "te"}, {"vous"}):
                total["tu/vous switched"] += bool(pronouns & words(output)) and not pronouns & words(raw)
            total["in blocks"] += "\n\n" in output
            total["blocks closed by a period"] += sum(b.rstrip().endswith(".") for b in output.split("\n\n"))
            total["blocks"] += len(output.split("\n\n"))
            ratios.append(len(output) / len(raw))
    print("files:", *(p.split("/")[-1] for p in paths))
    for key in ["outputs", "not success", "verb forms", "missing verbs", "new words", "cuts due", "cuts left in",
                *(f"{kind} {side}" for kind in KINDS for side in ("due", "left in")),
                "ne restored", "tu/vous switched", "in blocks", "blocks", "blocks closed by a period"]:
        print(f"  {key:27}{total[key]}")
    print(f"  {'length ratio':27}{min(ratios):.2f} … {max(ratios):.2f}, mean {sum(ratios) / len(ratios):.3f}")
    lost_times(paths)
    for (fixture, kind, what), count in sorted(notes.items()):
        print(f"    {count:3} × {fixture:20} {kind:19} {what}")


def main():
    arms, current = [], []
    arguments = sys.argv[1:]
    times_only = arguments[:1] == ["--times"]
    for argument in arguments[times_only:]:
        if argument == "--":
            arms.append(current)
            current = []
        else:
            current.append(argument)
    arms.append(current)
    for arm in arms:
        if times_only:
            print("files:", *(p.split("/")[-1] for p in arm))
            lost_times(arm)
        else:
            score(arm)


main()
