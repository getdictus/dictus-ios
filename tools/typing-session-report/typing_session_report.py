#!/usr/bin/env python3
"""Summarize the keyboard's `typingSession` log lines, per day and per switch state.

The Adaptive touch (#1014) / "Fix the previous word" (#980) measurement: one line per
keyboard session, written when the keyboard goes away, e.g.

    [2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=42 backspaces=3 \
        autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=1 retroRevisions=1 \
        retroUndone=0 adaptive=on retro=off

Input: one or more Dictus log exports. Lines seen in more than one export (an export taken
each day overlaps the next) are counted once. A line the log collapsed (`... repeated=N`,
PersistentLog's closing line for N identical lines after the first) counts N sessions.

Days are calendar days in Europe/Paris by default (`--tz UTC` for UTC): a phone typing
session belongs to the day it was typed on, and the timestamps are UTC.

Standard library only. Usage: see README.md.
"""

from __future__ import annotations

import argparse
import re
import sys
from collections import OrderedDict
from dataclasses import dataclass, field
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

LINE = re.compile(
    r"^\[(?P<ts>[^\]]+)\]\s+\S+\s+\[keyboard\]\s+<[^>]*>\s+typingSession\s+(?P<fields>.*?)\s*$"
)
COUNTS = (
    "keys",
    "backspaces",
    "autocorrections",
    "autocorrectionsUndone",
    "suggestionsPicked",
    "retroRevisions",
    "retroUndone",
)


@dataclass
class Totals:
    sessions: int = 0
    counts: dict = field(default_factory=lambda: {name: 0 for name in COUNTS})

    def add(self, fields: dict, weight: int) -> None:
        self.sessions += weight
        for name in COUNTS:
            self.counts[name] += fields[name] * weight


def parse_line(line: str):
    """(timestamp, fields, weight) for a typingSession line, None for any other line."""
    match = LINE.match(line)
    if not match:
        return None
    fields = dict(part.split("=", 1) for part in match["fields"].split() if "=" in part)
    weight = int(fields.pop("repeated", "1"))
    try:
        parsed = {name: int(fields[name]) for name in COUNTS}
        parsed["adaptive"] = fields["adaptive"]
        parsed["retro"] = fields["retro"]
        stamp = datetime.strptime(match["ts"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
    except (KeyError, ValueError):
        print(f"skipped malformed line: {line.rstrip()}", file=sys.stderr)
        return None
    return stamp, parsed, weight


def read_sessions(paths):
    """Every typingSession line of `paths`, each distinct line once, in file order."""
    seen = set()
    for path in paths:
        with open(path, encoding="utf-8", errors="replace") as handle:
            for line in handle:
                line = line.rstrip("\n")
                if line in seen:
                    continue
                parsed = parse_line(line)
                if parsed is None:
                    continue
                seen.add(line)
                yield parsed


def ratio(numerator: int, denominator: int, scale: float = 100.0) -> str:
    return "-" if denominator == 0 else f"{numerator * scale / denominator:.1f}"


HEADER = (
    ("day", "<"),
    ("adaptive", "<"),
    ("retro", "<"),
    ("sessions", ">"),
    ("keys", ">"),
    ("bksp", ">"),
    ("bksp/100k", ">"),
    ("autocorr", ">"),
    ("undone", ">"),
    ("undone%", ">"),
    ("picked", ">"),
    ("retroRev", ">"),
    ("retroUndone", ">"),
    ("retroUndone%", ">"),
)


def row(day: str, adaptive: str, retro: str, totals: Totals) -> list:
    c = totals.counts
    return [
        day,
        adaptive,
        retro,
        str(totals.sessions),
        str(c["keys"]),
        str(c["backspaces"]),
        ratio(c["backspaces"], c["keys"]),
        str(c["autocorrections"]),
        str(c["autocorrectionsUndone"]),
        ratio(c["autocorrectionsUndone"], c["autocorrections"]),
        str(c["suggestionsPicked"]),
        str(c["retroRevisions"]),
        str(c["retroUndone"]),
        ratio(c["retroUndone"], c["retroRevisions"]),
    ]


def render(title: str, rows: list) -> str:
    widths = [max(len(name), *(len(r[i]) for r in rows)) for i, (name, _) in enumerate(HEADER)]

    def fmt(cells):
        out = []
        for (_, align), width, cell in zip(HEADER, widths, cells):
            out.append(cell.ljust(width) if align == "<" else cell.rjust(width))
        return "  ".join(out).rstrip()

    lines = [title, fmt([name for name, _ in HEADER]), fmt(["-" * w for w in widths])]
    lines += [fmt(r) for r in rows]
    return "\n".join(lines)


def report(paths, tz_name: str) -> str:
    zone = timezone.utc if tz_name.upper() == "UTC" else ZoneInfo(tz_name)
    by_day: "OrderedDict[tuple, Totals]" = OrderedDict()
    by_adaptive: "OrderedDict[str, Totals]" = OrderedDict()
    by_retro: "OrderedDict[str, Totals]" = OrderedDict()
    sessions = 0
    for stamp, fields, weight in read_sessions(paths):
        sessions += weight
        day = stamp.astimezone(zone).strftime("%Y-%m-%d")
        by_day.setdefault((day, fields["adaptive"], fields["retro"]), Totals()).add(fields, weight)
        by_adaptive.setdefault(fields["adaptive"], Totals()).add(fields, weight)
        by_retro.setdefault(fields["retro"], Totals()).add(fields, weight)

    if sessions == 0:
        return "No typingSession line found."

    zone_label = "UTC" if zone is timezone.utc else tz_name
    day_rows = [row(day, a, r, t) for (day, a, r), t in sorted(by_day.items())]
    adaptive_rows = [row("all", a, "*", t) for a, t in sorted(by_adaptive.items())]
    retro_rows = [row("all", "*", r, t) for r, t in sorted(by_retro.items())]
    legend = (
        "bksp/100k = backspaces per 100 keys; undone% = autocorrectionsUndone / autocorrections; "
        "retroUndone% = retroUndone / retroRevisions; '-' = nothing to divide by."
    )
    return "\n\n".join([
        render(f"Per day ({zone_label}) and switch state", day_rows),
        render("Per Adaptive touch state", adaptive_rows),
        render('Per "Fix the previous word" state', retro_rows),
        legend,
    ])


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("logs", nargs="+", help="Dictus log export(s)")
    parser.add_argument(
        "--tz", default="Europe/Paris",
        help="time zone the days are counted in (default Europe/Paris; UTC accepted)",
    )
    args = parser.parse_args(argv)
    print(report(args.logs, args.tz))
    return 0


if __name__ == "__main__":
    sys.exit(main())
