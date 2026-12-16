#!/usr/bin/env python3
"""Summarize the keyboard's typing measurement, per day and per switch state.

The Adaptive touch (#1014) / "Fix the previous word" (#980) measurement has two sources:

- **Daily totals** (the main one): the keyboard adds each session to a small App Group file,
  one entry per day (Europe/Paris) and switch state, 14 days kept, outside the rotating log.
  "Exporter les logs" appends them as lines such as

      typingSessionDaily day=2026-12-14 adaptive=on retro=off sessions=3 keys=120 \
          backspaces=8 autocorrections=4 autocorrectionsUndone=1 suggestionsPicked=2 \
          retroRevisions=0 retroUndone=0 originAutocorrectionsUndone=1 originRetroUndone=0

  `autocorrectionsUndone` / `retroUndone` count the undos made in the row's sessions; the
  `origin…` fields count the undos of the row's corrections, wherever they were undone (an
  undo chip outlives its session, so across midnight or a switch change). The tables use
  the origin fields, so an undo rate compares a state's corrections with their own undos.
  The JSON file itself (`TypingSession/typing-session-daily.json`) is read too.
- **Session lines** (detail, while the ~1 MB log still holds them): one per session,

      [2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=42 backspaces=3 \
          autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=1 retroRevisions=1 \
          retroUndone=0 adaptive=on retro=off

Inputs are any mix of exports and JSON files. A session line counts as many times as it
occurs in the export holding it most: two sessions can write the same line, but overlapping
exports do not double it. A collapsed `... repeated=N` line counts N sessions; a line with an
invalid N is skipped, like any malformed line. Daily totals are
cumulative and only grow, so for a day and state found in several inputs each count's
largest value (the latest) is kept.

Days of the daily totals are Europe/Paris, as the keyboard counts them. Days of the session
lines are Europe/Paris by default too (`--tz UTC` for UTC).

Standard library only. Usage: see README.md.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter, OrderedDict
from dataclasses import dataclass, field
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

LINE = re.compile(
    r"^\[(?P<ts>[^\]]+)\]\s+\S+\s+\[keyboard\]\s+<[^>]*>\s+typingSession\s+(?P<fields>.*?)\s*$"
)
DAILY_LINE = re.compile(r"^typingSessionDaily\s+(?P<fields>.*?)\s*$")
COUNTS = (
    "keys",
    "backspaces",
    "autocorrections",
    "autocorrectionsUndone",
    "suggestionsPicked",
    "retroRevisions",
    "retroUndone",
)
# Daily totals only: the undos counted against the day and state of the correction they took
# back. Their tables use these for `undone` and `retroUndone`, so a chip that outlived its
# session across midnight or a switch change lands in the row of the correction (#1250).
ORIGIN_UNDONE = {
    "autocorrectionsUndone": "originAutocorrectionsUndone",
    "retroUndone": "originRetroUndone",
}


@dataclass
class Totals:
    sessions: int = 0
    counts: dict = field(default_factory=lambda: {name: 0 for name in COUNTS})

    def add(self, sessions: int, counts: dict) -> None:
        self.sessions += sessions
        for name in COUNTS:
            self.counts[name] += counts[name]


def _fields(text: str) -> dict:
    return dict(part.split("=", 1) for part in text.split() if "=" in part)


def parse_line(line: str):
    """(timestamp, fields, weight) for a typingSession line, None for any other line."""
    match = LINE.match(line)
    if not match:
        return None
    fields = _fields(match["fields"])
    try:
        weight = int(fields.pop("repeated", "1"))
        if weight < 1:
            raise ValueError
        parsed = {name: int(fields[name]) for name in COUNTS}
        parsed["adaptive"] = fields["adaptive"]
        parsed["retro"] = fields["retro"]
        stamp = datetime.strptime(match["ts"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
    except (KeyError, ValueError):
        print(f"skipped malformed line: {line.rstrip()}", file=sys.stderr)
        return None
    return stamp, parsed, weight


def parse_daily_line(line: str):
    """(day, adaptive, retro, sessions, counts) for a typingSessionDaily line, else None."""
    match = DAILY_LINE.match(line)
    if not match:
        return None
    fields = _fields(match["fields"])
    try:
        datetime.strptime(fields["day"], "%Y-%m-%d")
        if fields["adaptive"] not in ("on", "off") or fields["retro"] not in ("on", "off"):
            raise ValueError
        return fields["day"], fields["adaptive"], fields["retro"], int(fields["sessions"]), _daily_counts(fields)
    except (KeyError, ValueError):
        print(f"skipped malformed line: {line.rstrip()}", file=sys.stderr)
        return None


def _daily_counts(fields: dict) -> dict:
    """A daily entry's counts for the tables, its undos taken by origin (ORIGIN_UNDONE)."""
    counts = {name: int(fields[name]) for name in COUNTS}
    for name, origin in ORIGIN_UNDONE.items():
        counts[name] = int(fields[origin])
    return counts


def daily_from_json(text: str):
    """The entries of a `typing-session-daily.json` file, as parse_daily_line returns them."""
    try:
        entries = json.loads(text)["entries"]
        return [
            (e["day"], "on" if e["adaptive"] else "off", "on" if e["retro"] else "off",
             int(e["sessions"]), _daily_counts(e))
            for e in entries
        ]
    except (ValueError, KeyError, TypeError):
        print("skipped unreadable daily totals file", file=sys.stderr)
        return []


def read_inputs(paths):
    """(session lines, daily entries) of `paths`.

    Session lines: a line can occur several times in one export, as two short sessions ending
    in the same second with the same counts (only consecutive repeats are collapsed), so each
    is counted as often as it occurs in the input holding it most: overlapping exports count
    it once per occurrence, not once per export. Daily entries: per (day, adaptive, retro),
    each count's largest value across the inputs. An entry only grows, but not all at once:
    an undo on Tuesday raises Monday's origin undos without adding a Monday session, so two
    snapshots with equal sessions can still differ."""
    occurrences: Counter = Counter()
    parsed_lines = {}
    daily = {}

    def keep(entry):
        key = entry[:3]
        if key not in daily:
            daily[key] = entry
            return
        held = daily[key]
        counts = {name: max(held[4][name], entry[4][name]) for name in COUNTS}
        daily[key] = (*key, max(held[3], entry[3]), counts)

    for path in paths:
        with open(path, encoding="utf-8", errors="replace") as handle:
            text = handle.read()
        if text.lstrip().startswith("{"):
            for entry in daily_from_json(text):
                keep(entry)
            continue
        here: Counter = Counter()
        for line in text.splitlines():
            entry = parse_daily_line(line)
            if entry is not None:
                keep(entry)
                continue
            if line not in parsed_lines:
                parsed_lines[line] = parse_line(line)
            if parsed_lines[line] is not None:
                here[line] += 1
        for line, count in here.items():
            occurrences[line] = max(occurrences[line], count)
    sessions = [parsed_lines[line] for line, count in occurrences.items() for _ in range(count)]
    return sessions, list(daily.values())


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


def tables(source: str, zone_label: str, items) -> list:
    """The three tables for `items`, each (day, adaptive, retro, sessions, counts)."""
    by_day: "OrderedDict[tuple, Totals]" = OrderedDict()
    by_adaptive: "OrderedDict[str, Totals]" = OrderedDict()
    by_retro: "OrderedDict[str, Totals]" = OrderedDict()
    for day, adaptive, retro, sessions, counts in items:
        by_day.setdefault((day, adaptive, retro), Totals()).add(sessions, counts)
        by_adaptive.setdefault(adaptive, Totals()).add(sessions, counts)
        by_retro.setdefault(retro, Totals()).add(sessions, counts)
    return [
        render(f"{source}: per day ({zone_label}) and switch state",
               [row(d, a, r, t) for (d, a, r), t in sorted(by_day.items())]),
        render(f"{source}: per Adaptive touch state",
               [row("all", a, "*", t) for a, t in sorted(by_adaptive.items())]),
        render(f'{source}: per "Fix the previous word" state',
               [row("all", "*", r, t) for r, t in sorted(by_retro.items())]),
    ]


def report(paths, tz_name: str) -> str:
    zone = timezone.utc if tz_name.upper() == "UTC" else ZoneInfo(tz_name)
    zone_label = "UTC" if zone is timezone.utc else tz_name
    sessions, daily = read_inputs(paths)
    if not sessions and not daily:
        return "No typingSessionDaily or typingSession line found."

    blocks = []
    if daily:
        blocks += tables("Daily totals", "Europe/Paris", daily)
    if sessions:
        items = [
            (stamp.astimezone(zone).strftime("%Y-%m-%d"), f["adaptive"], f["retro"], weight,
             {name: f[name] * weight for name in COUNTS})
            for stamp, f, weight in sessions
        ]
        blocks += tables("Session lines", zone_label, items)
    blocks.append(
        "bksp/100k = backspaces per 100 keys; undone% = autocorrectionsUndone / autocorrections; "
        "retroUndone% = retroUndone / retroRevisions; '-' = nothing to divide by."
    )
    return "\n\n".join(blocks)


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("inputs", nargs="+",
                        help="Dictus log export(s) and/or typing-session-daily.json file(s)")
    parser.add_argument(
        "--tz", default="Europe/Paris",
        help="time zone the session lines' days are counted in (default Europe/Paris; UTC "
             "accepted). Daily totals are always Europe/Paris days.",
    )
    args = parser.parse_args(argv)
    print(report(args.inputs, args.tz))
    return 0


if __name__ == "__main__":
    sys.exit(main())
