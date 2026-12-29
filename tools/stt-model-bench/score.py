#!/usr/bin/env python3
"""Scores stt-model-bench rows against the dictus-test-voices manifest (#1164).

usage: score.py <dictus-test-voices> <rows.tsv>[@<label>]... [--lid <lid.tsv>]

`rows.tsv@<label>` appends the label to the engine of every row of that file, so one
engine run on two builds stays two columns: `parakeet-v3.tsv@0.15.8` and
`parakeet-v3-186.tsv@0.18.6` are scored apart instead of pooled.

Text is normalized by `tokens` from tools/closing-phrase-bench/score.py, the same
function for every engine: lowercase, punctuation stripped, numbers not normalized
(so "9h30" against "9 heures 30" costs every engine alike). WER is pooled over the
clips of a group (errors / reference words), from the `warm` pass; the `first` pass
gives the same text.
"""
import csv
import importlib.util
import json
import os
import sys
from collections import defaultdict

_spec = importlib.util.spec_from_file_location(
    "closing_phrase_score",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "closing-phrase-bench", "score.py"))
_score = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_score)
tokens, align = _score.tokens, _score.align


def group(clip):
    if clip["file"].startswith("pierre/"):
        return "Pierre reading (real mic)"
    if clip.get("category") == "dense":
        return "TTS dense"
    return "TTS long" if clip.get("category") == "long-codeswitch" else "TTS short"


def main():
    args = sys.argv[1:]
    lid_path = None
    if "--lid" in args:
        i = args.index("--lid")
        lid_path = args[i + 1]
        del args[i:i + 2]
    corpus, paths = args[0], args[1:]
    clips = {c["file"]: c for c in json.load(open(f"{corpus}/manifest.json"))["clips"]}

    wer = defaultdict(lambda: [0, 0])
    timing = defaultdict(lambda: defaultdict(list))
    loads, lifetime, texts = {}, {}, defaultdict(dict)
    for argument in paths:
        path, _, label = argument.partition("@")
        for row in csv.DictReader(open(path), delimiter="\t"):
            engine, run, phase = row["engine"], row["run"], row["pass"]
            if label:
                engine = f"{engine} {label}"
            if phase == "load":
                loads[(engine, run)] = row
                continue
            if phase == "lifetime":
                lifetime[(engine, run)] = float(row["peak_mb"])
                continue
            timing[(engine, run)][phase].append(row)
            if phase != "warm" or run != "cached":
                continue
            clip = clips[row["file"]]
            if not clip.get("text"):
                continue  # `--unreferenced` rows (#1268): nothing to score against
            lang = row["language"]
            errors, _, ref_len = align(tokens(clip["text"], lang), tokens(row["text"], lang))
            for key in [(engine, lang, group(clip)), (engine, lang, "all")]:
                wer[key][0] += errors
                wer[key][1] += ref_len
            texts[row["file"]][engine] = row["text"]

    engines = sorted({k[0] for k in wer})
    groups = ["TTS short", "TTS long", "TTS dense", "Pierre reading (real mic)", "all"]
    print("## WER (warm pass of the `cached` run)\n")
    print("| language | clips | " + " | ".join(engines) + " |")
    print("|---|---|" + "---|" * len(engines))
    for lang in ("fr", "en"):
        for g in groups:
            n = sum(1 for c in clips.values() if c["language"] == lang and c["text"]
                    and (g == "all" or group(c) == g))
            if not n:
                continue
            cells = []
            for e in engines:
                errors, ref_len = wer[(e, lang, g)]
                cells.append(f"{100 * errors / ref_len:.1f} % ({errors}/{ref_len})" if ref_len else "")
            print(f"| {lang} | {g} ({n}) | " + " | ".join(cells) + " |")

    print("\n## Load, speed, memory (Mac, not an iPhone)\n")
    print("| engine | run | model on disk | load s | footprint after load MB | peak during load MB "
          "| first decode RTFx | warm RTFx | warm s, shortest clip | warm s, longest clip "
          "| peak during a decode MB | process lifetime peak MB |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|")
    for (engine, run), load in sorted(loads.items()):
        extra = dict(kv.split("=") for kv in load["text"].split())
        phases = timing[(engine, run)]

        def rtfx(rows):
            audio = sum(float(r["audio_s"]) for r in rows)
            spent = sum(float(r["seconds"]) for r in rows)
            return f"{audio / spent:.0f}x" if spent else ""
        warm = sorted(phases["warm"], key=lambda r: float(r["audio_s"]))
        peak = max(float(r["peak_mb"]) for r in phases["first"] + phases["warm"])
        print(f"| {engine} | {run} | {int(extra['model_bytes']) / 1e6:.0f} MB | {float(load['seconds']):.2f} "
              f"| {float(load['after_mb']):.0f} | {float(load['peak_mb']):.0f} | {rtfx(phases['first'])} "
              f"| {rtfx(warm)} | {float(warm[0]['seconds']):.2f} ({float(warm[0]['audio_s']):.1f} s audio) "
              f"| {float(warm[-1]['seconds']):.2f} ({float(warm[-1]['audio_s']):.1f} s audio) | {peak:.0f} "
              f"| {lifetime.get((engine, run), 0):.0f} |")

    if lid_path:
        rows = list(csv.DictReader(open(lid_path), delimiter="\t"))
        print("\n## Language-slot probe (Nano)\n")
        print("| clips | language | probe right | probability of its pick, median | overall top token is a language token |")
        print("|---|---|---|---|---|")
        lang_ids = {28, 76, 77, 62, 169, 69, 97, 98, 110, 60, 148, 149, 194, 50}
        for label, subset in [("short (< 4 s)", [r for r in rows if float(r["audio_s"]) < 4]),
                              ("4 s and longer", [r for r in rows if float(r["audio_s"]) >= 4]),
                              ("all", rows)]:
            for lang in sorted({r["language"] for r in rows}, key=lambda x: (x not in ("fr", "en"), x)):
                s = [r for r in subset if r["language"] == lang]
                if not s:
                    continue
                right = sum(r["probe_language"] == lang for r in s)
                probs = sorted(float(r["probe_probability"]) for r in s)
                top = sum(int(r["top_token"]) in lang_ids for r in s)
                print(f"| {label} | {lang} | {right}/{len(s)} | {probs[len(probs) // 2]:.2f} | {top}/{len(s)} |")
        wrong = [r for r in rows if r["probe_language"] != r["language"]]
        if wrong:
            print("\nWrong picks: " + ", ".join(
                f"`{r['file']}` ({r['audio_s']} s → {r['probe_language']}, p={float(r['probe_probability']):.2f})"
                for r in wrong))


if __name__ == "__main__":
    main()
