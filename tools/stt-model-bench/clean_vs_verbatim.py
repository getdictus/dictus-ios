#!/usr/bin/env python3
"""Cohere Nano's clean transcript mode against verbatim, on the same audio (#1268).

usage:
  clean_vs_verbatim.py report <corpus> <verbatim.tsv> <clean.tsv> [--label <name>]
  clean_vs_verbatim.py fixtures <corpus> <verbatim.tsv> <clean.tsv> <out-dir>
  clean_vs_verbatim.py polish <corpus> <verbatim.tsv> <clean.tsv> <show-verbatim.txt> <show-clean.txt>

`report` reads the `warm` rows of two stt-model-bench runs (`nano`, `nano-clean`) and prints:
- WER of each mode against the reference, where the clip has one (`text`); for the scripted
  filler corpus also against what was said (`verbatim_text`);
- hesitation sounds and immediate repeats left in each output;
- every word verbatim has and clean does not, sorted into hesitation sounds, repeats (a
  stutter or a false start said again right after) and everything else. "Everything else"
  is the risk #1268 is about, a content word lost, and is printed with its context so each
  case can be read, never only counted;
- words clean adds or changes;
- the #1205 rules (hesitation sounds + immediate same-word stutters, as specified in the
  polish study; not in the app yet), run on both outputs: what they would still remove;
- decode time per dictation, both modes.

`fixtures` writes polish-harness fixtures (one per clip, Cohere Nano, per-language path) for
both outputs. `polish` reads `polish-harness show` for both and compares what the shipped
Natural polish (Apple Foundation Models) removes or adds on each.

Words are normalized by `tokens` from tools/closing-phrase-bench/score.py: lowercase,
punctuation stripped, so a dropped comma is not a word.
"""
import csv
import difflib
import importlib.util
import json
import os
import re
import statistics
import sys
from collections import Counter, defaultdict

_spec = importlib.util.spec_from_file_location(
    "closing_phrase_score",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "closing-phrase-bench", "score.py"))
_score = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_score)
tokens, align = _score.tokens, _score.align

# Hesitation sounds: no meaning of their own. "ah" and "oh" are left out (« ah bon »).
HESITATIONS = {
    "fr": {"euh", "heu", "euhh", "hum", "hmm", "mmh", "mh", "bah", "beh"},
    "en": {"uh", "um", "uhm", "umm", "er", "erm", "hmm", "mm", "mhm"},
}
# The #1205 rule list, as the polish study (#141) specifies it.
RULE_HESITATIONS = {"fr": {"euh", "heu", "hum", "bah"}, "en": {"um", "uh", "erm", "hmm"}}


def warm_rows(path):
    return {r["file"]: r for r in csv.DictReader(open(path), delimiter="\t") if r["pass"] == "warm"}


def load(corpus, verbatim_path, clean_path):
    clips = {c["file"]: c for c in json.load(open(f"{corpus}/manifest.json"))["clips"]}
    verbatim, clean = warm_rows(verbatim_path), warm_rows(clean_path)
    assert verbatim.keys() == clean.keys(), "the two runs did not decode the same clips"
    return clips, verbatim, clean


def group(clip):
    file, category = clip["file"], clip.get("category")
    if category == "fillers":
        return "TTS with scripted fillers"
    if category == "human-spontaneous" or (file.startswith("pierre/") and not clip.get("text")):
        return "Pierre, spontaneous (no reference)"
    if file.startswith("pierre/"):
        return "Pierre reading"
    return "TTS long" if category == "long-codeswitch" else "TTS short"


def repeats(words):
    return sum(1 for a, b in zip(words, words[1:]) if a == b)


def removal_kind(span, lang, left, right):
    """Only an exact adjacent copy in an equal alignment block proves a repeat."""
    if all(w in HESITATIONS[lang] for w in span):
        return "hesitation"
    if left[-len(span):] == span or right[:len(span)] == span:
        return "repeat"
    return "other"


def diff(v, c, lang):
    """Removed spans (kind, words, context) and added/changed spans, verbatim → clean."""
    removed, added = [], []
    matcher = difflib.SequenceMatcher(a=v, b=c, autojunk=False)
    ops = matcher.get_opcodes()

    def retained(index):
        if 0 <= index < len(ops):
            op, _, _, start, end = ops[index]
            if op == "equal":
                return c[start:end]
        return []

    for index, (op, i1, i2, j1, j2) in enumerate(ops):
        if op == "equal":
            continue
        if op in ("delete", "replace") and i2 > i1:
            context = " ".join(v[max(0, i1 - 5):i1]) + " [" + " ".join(v[i1:i2]) + "] " + " ".join(v[i2:i2 + 5])
            kind = "changed"
            if op == "delete":
                kind = removal_kind(v[i1:i2], lang, retained(index - 1), retained(index + 1))
            removed.append((kind, v[i1:i2], context, c[j1:j2]))
        elif op == "insert":
            context = " ".join(c[max(0, j1 - 5):j1]) + " [+" + " ".join(c[j1:j2]) + "] " + " ".join(c[j2:j2 + 5])
            added.append((c[j1:j2], context))
    return removed, added


def rules_1205(words, lang):
    """Hesitation sounds dropped, then immediate same-word stutters collapsed."""
    kept = [w for w in words if w not in RULE_HESITATIONS[lang]]
    return [w for i, w in enumerate(kept) if i == 0 or w != kept[i - 1]]


def pct(errors, total):
    return f"{100 * errors / total:.1f} % ({errors}/{total})" if total else "—"


def report(corpus, verbatim_path, clean_path, label):
    clips, verbatim, clean = load(corpus, verbatim_path, clean_path)
    stats = defaultdict(Counter)
    times = defaultdict(lambda: ([], []))
    others, changes, additions = [], [], []
    for file in verbatim:
        clip = clips[file]
        lang = clip["language"]
        v, c = tokens(verbatim[file]["text"], lang), tokens(clean[file]["text"], lang)
        for key in [(lang, group(clip)), (lang, "all")]:
            s = stats[key]
            s["clips"] += 1
            s["v_words"] += len(v)
            s["c_words"] += len(c)
            s["v_hes"] += sum(w in HESITATIONS[lang] for w in v)
            s["c_hes"] += sum(w in HESITATIONS[lang] for w in c)
            s["v_rep"] += repeats(v)
            s["c_rep"] += repeats(c)
            if clip.get("text"):
                ref = tokens(clip["text"], lang)
                s["ref"] += len(ref)
                s["v_err"] += align(ref, v)[0]
                s["c_err"] += align(ref, c)[0]
            if clip.get("verbatim_text"):
                said = tokens(clip["verbatim_text"], lang)
                s["said"] += len(said)
                s["v_err_said"] += align(said, v)[0]
                s["c_err_said"] += align(said, c)[0]
            removed, added = diff(v, c, lang)
            for kind, words, _, _ in removed:
                s[f"rm_{kind}"] += len(words)
            s["added"] += sum(len(w) for w, _ in added)
            rv, rc = rules_1205(v, lang), rules_1205(c, lang)
            s["rules_v"] += len(v) - len(rv)
            s["rules_c"] += len(c) - len(rc)
            s["rules_v_vs_c"] += align(c, rv)[0]
        times[lang][0].append(float(verbatim[file]["seconds"]))
        times[lang][1].append(float(clean[file]["seconds"]))
        removed, added = diff(v, c, lang)
        short = file.split("/")[-1]
        for kind, words, context, replacement in removed:
            if kind == "other":
                others.append((short, lang, context))
            elif kind == "changed":
                changes.append((short, lang, context, " ".join(replacement)))
        for words, context in added:
            additions.append((short, lang, context))

    print(f"## {label}: verbatim vs clean\n")
    print("| language | clips | n | WER verbatim | WER clean | WER vs what was said, verbatim | "
          "WER vs what was said, clean | hesitations left, verbatim → clean | immediate repeats, "
          "verbatim → clean | words verbatim → clean |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for (lang, g), s in sorted(stats.items(), key=lambda kv: (kv[0][0] != "fr", kv[0][1] == "all", kv[0][1])):
        print(f"| {lang} | {g} | {s['clips']} | {pct(s['v_err'], s['ref'])} | {pct(s['c_err'], s['ref'])} "
              f"| {pct(s['v_err_said'], s['said'])} | {pct(s['c_err_said'], s['said'])} "
              f"| {s['v_hes']} → {s['c_hes']} | {s['v_rep']} → {s['c_rep']} | {s['v_words']} → {s['c_words']} |")

    print("\n### Words verbatim has and clean does not\n")
    print("| language | clips | hesitation sounds | repeats, false starts | changed (replaced by another "
          "word) | **other: review** | words clean adds |")
    print("|---|---|---|---|---|---|---|")
    for (lang, g), s in sorted(stats.items(), key=lambda kv: (kv[0][0] != "fr", kv[0][1] == "all", kv[0][1])):
        print(f"| {lang} | {g} | {s['rm_hesitation']} | {s['rm_repeat']} | {s['rm_changed']} "
              f"| **{s['rm_other']}** | {s['added']} |")
    for title, rows in [("Deletions to review (other)", others)]:
        print(f"\n{title}: {len(rows)}" + (":" if rows else "."))
        for short, lang, context in rows:
            print(f"- `{short}` ({lang}): … {context} …")
    print(f"\nWords changed by clean: {len(changes)}" + (":" if changes else "."))
    for short, lang, context, replacement in changes:
        print(f"- `{short}` ({lang}): … {context} … → `{replacement}`")
    print(f"\nWords added by clean: {len(additions)}" + (":" if additions else "."))
    for short, lang, context in additions:
        print(f"- `{short}` ({lang}): … {context} …")

    print("\n### #1205 rules (hesitation sounds + same-word stutters) run on each output\n")
    print("| language | clips | words the rules remove from verbatim | from clean | rules(verbatim) vs clean, "
          "word differences |")
    print("|---|---|---|---|---|")
    for (lang, g), s in sorted(stats.items(), key=lambda kv: (kv[0][0] != "fr", kv[0][1] == "all", kv[0][1])):
        print(f"| {lang} | {g} | {s['rules_v']} | {s['rules_c']} | {s['rules_v_vs_c']} |")

    print("\n### Decode time per dictation, warm pass (Mac)\n")
    print("| language | clips | median verbatim s | median clean s | total verbatim s | total clean s |")
    print("|---|---|---|---|---|---|")
    for lang, (tv, tc) in sorted(times.items(), key=lambda kv: kv[0] != "fr"):
        print(f"| {lang} | {len(tv)} | {statistics.median(tv):.3f} | {statistics.median(tc):.3f} "
              f"| {sum(tv):.2f} | {sum(tc):.2f} |")


def fixtures(corpus, verbatim_path, clean_path, out_dir):
    clips, verbatim, clean = load(corpus, verbatim_path, clean_path)
    os.makedirs(out_dir, exist_ok=True)
    for mode, rows in [("verbatim", verbatim), ("clean", clean)]:
        items = [{"id": file, "raw": rows[file]["text"], "lang": clips[file]["language"], "sttEngine": "CO"}
                 for file in sorted(rows) if rows[file]["text"].strip()]
        json.dump(items, open(f"{out_dir}/{mode}.json", "w"), ensure_ascii=False, indent=1)
        print(f"{out_dir}/{mode}.json: {len(items)} fixtures")


def parse_show(path):
    """`polish-harness show` output → {fixture id: (polished text, outcome)}."""
    results, current, lines = {}, None, None
    with open(path) as source:
        for line in source:
            line = line.rstrip("\n")
            head = re.match(r"━━ \[(.+?)\] lang=", line)
            if head:
                if current is not None or head[1] in results:
                    raise ValueError(f"Incomplete or duplicate fixture in {path}: {head[1]}")
                current = head[1]
            elif lines is not None:
                marker = re.fullmatch(r" {12}\((\w+), \d+ms, detected=.+→.+\)", line)
                if marker:
                    results[current] = ("\n".join(lines), marker[1])
                    current, lines = None, None
                else:
                    lines.append(line)
            elif current and line.startswith("  polished: "):
                lines = [line[len("  polished: "):]]
    if current is not None:
        raise ValueError(f"Missing outcome for {current} in {path}")
    return results


def polish(corpus, verbatim_path, clean_path, show_verbatim, show_clean):
    clips, verbatim, clean = load(corpus, verbatim_path, clean_path)
    shown = {"verbatim": parse_show(show_verbatim), "clean": parse_show(show_clean)}
    totals = defaultdict(Counter)
    cases = []
    for mode, rows in [("verbatim", verbatim), ("clean", clean)]:
        for file, row in rows.items():
            if not row["text"].strip():
                continue
            lang = clips[file]["language"]
            text, outcome = shown[mode][file]
            raw, out = tokens(row["text"], lang), tokens(text, lang)
            removed, added = diff(raw, out, lang)
            t = totals[(mode, lang)]
            t["inputs"] += 1
            t[outcome] += 1
            t["hes_in"] += sum(w in HESITATIONS[lang] for w in raw)
            t["hes_out"] += sum(w in HESITATIONS[lang] for w in out)
            for kind, words, context, _ in removed:
                t[f"rm_{kind}"] += len(words)
                if kind in ("other", "changed"):
                    cases.append((mode, file.split("/")[-1], lang, kind, context))
            t["added"] += sum(len(w) for w, _ in added)
            for words, context in added:
                cases.append((mode, file.split("/")[-1], lang, "added", context))
    print("## Natural polish (Apple Foundation Models) on each output\n")
    print("| input | language | inputs | outcomes | hesitations in → out | polish removed: hesitations "
          "| repeats | changed | **other (review)** | words polish adds |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for (mode, lang), t in sorted(totals.items(), key=lambda kv: (kv[0][1] != "fr", kv[0][0] != "verbatim")):
        outcomes = ", ".join(f"{k} {v}" for k, v in sorted(t.items())
                             if k not in {"inputs", "hes_in", "hes_out", "added"} and not k.startswith("rm_"))
        print(f"| {mode} | {lang} | {t['inputs']} | {outcomes} | {t['hes_in']} → {t['hes_out']} "
              f"| {t['rm_hesitation']} | {t['rm_repeat']} | {t['rm_changed']} | **{t['rm_other']}** | {t['added']} |")
    print(f"\nCases ({len(cases)}):")
    for mode, short, lang, kind, context in sorted(cases, key=lambda c: (c[1], c[0])):
        print(f"- `{short}` ({lang}, {mode}, {kind}): … {context} …")


def main():
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    command, rest = args[0], args[1:]
    if command == "report":
        label = "run"
        if "--label" in rest:
            i = rest.index("--label")
            label = rest[i + 1]
            del rest[i:i + 2]
        report(*rest, label)
    elif command == "fixtures":
        fixtures(*rest)
    elif command == "polish":
        polish(*rest)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
