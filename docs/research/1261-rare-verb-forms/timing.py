#!/usr/bin/env python3
"""
timing.py -- Time per keystroke of each configuration, median over replays.

    python3 -I docs/research/1261-rare-verb-forms/timing.py <timing dir> develop aprime b

<timing dir>/<config>/r<n>/*.md are keyboard bench reports (tools/keyboard-bench/run.sh)
of the same runs. Prints, per run and key, the median over the replays of each
replay's p50 and p95, in milliseconds.
"""

import glob
import os
import statistics
import sys


def rows(md_path):
    lines = open(md_path, encoding="utf-8").read().splitlines()
    for i, line in enumerate(lines):
        if line.startswith("| lang | key | taps | p50"):
            for row in lines[i + 2:]:
                if not row.startswith("|"):
                    return
                cells = [c.strip() for c in row.strip("|").split("|")]
                yield cells[0], cells[1], float(cells[3]), float(cells[4])
            return


def main():
    root, configs = sys.argv[1], sys.argv[2:]
    data = {}  # (lang, key) -> config -> [(p50, p95)]
    replays = {}
    for config in configs:
        mds = sorted(glob.glob(os.path.join(root, config, "r*", "*.md")))
        replays[config] = len({os.path.dirname(m) for m in mds})
        for md in mds:
            for lang, key, p50, p95 in rows(md):
                data.setdefault((lang, key), {}).setdefault(config, []).append((p50, p95))
    print(f"Median of {', '.join(f'{replays[c]} replays of {c}' for c in configs)}; ms, p50 / p95.\n")
    print("| run | key | " + " | ".join(configs) + " |")
    print("|---|---|" + "---:|" * len(configs))
    for (lang, key), per in data.items():
        cells = []
        for config in configs:
            values = per.get(config, [])
            if not values:
                cells.append("")
                continue
            p50 = statistics.median(v[0] for v in values)
            p95 = statistics.median(v[1] for v in values)
            cells.append(f"{p50:.2f} / {p95:.2f}")
        print(f"| {lang} | {key} | " + " | ".join(cells) + " |")


if __name__ == "__main__":
    main()
