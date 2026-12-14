#!/usr/bin/env python3
"""Tests for typing_session_report.py on fixtures/ (both switch states, two overlapping
exports, a collapsed `repeated=N` line, a session past midnight UTC, a malformed line).

    python3 -I tools/typing-session-report/test_typing_session_report.py
"""

import contextlib
import io
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import typing_session_report as report  # noqa: E402

FIRST = os.path.join(HERE, "fixtures", "ab-protocol.log")
NEXT = os.path.join(HERE, "fixtures", "ab-protocol-next-export.log")


def run(*paths, tz="Europe/Paris"):
    with contextlib.redirect_stderr(io.StringIO()):
        return report.report(list(paths), tz)


def rows(text, title):
    """The data rows of the table titled `title`, split into cells."""
    block = text.split(title, 1)[1].strip().split("\n\n", 1)[0].splitlines()
    return [line.split() for line in block[2:]]


class ParseTests(unittest.TestCase):
    def test_a_session_line(self):
        stamp, fields, weight = report.parse_line(
            "[2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=42 backspaces=3 "
            "autocorrections=2 autocorrectionsUndone=1 suggestionsPicked=1 retroRevisions=1 "
            "retroUndone=0 adaptive=on retro=off"
        )
        self.assertEqual(stamp.isoformat(), "2026-12-13T20:19:34+00:00")
        self.assertEqual(fields["keys"], 42)
        self.assertEqual(fields["autocorrectionsUndone"], 1)
        self.assertEqual((fields["adaptive"], fields["retro"]), ("on", "off"))
        self.assertEqual(weight, 1)

    def test_a_collapsed_line_counts_its_repeats(self):
        _, _, weight = report.parse_line(
            "[2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=1 backspaces=0 "
            "autocorrections=0 autocorrectionsUndone=0 suggestionsPicked=0 retroRevisions=0 "
            "retroUndone=0 adaptive=on retro=off repeated=3"
        )
        self.assertEqual(weight, 3)

    def test_other_lines_are_ignored(self):
        self.assertIsNone(report.parse_line(
            "[2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> adaptiveTouchConfigured on=true trigger=newView"
        ))
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertIsNone(report.parse_line(
                "[2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=oops adaptive=on retro=on"
            ))


class ReportTests(unittest.TestCase):
    def test_per_day_in_paris_time(self):
        text = run(FIRST, NEXT)
        self.assertEqual(rows(text, "Per day (Europe/Paris) and switch state"), [
            ["2026-12-14", "on", "on", "4", "250", "14", "5.6", "7", "1", "14.3", "2", "2", "1", "50.0"],
            # 23:30 UTC on the 14th is the 15th in Paris.
            ["2026-12-15", "off", "off", "2", "300", "32", "10.7", "15", "6", "40.0", "4", "0", "0", "-"],
            ["2026-12-16", "on", "on", "1", "40", "1", "2.5", "2", "0", "0.0", "1", "1", "0", "0.0"],
        ])

    def test_per_day_in_utc(self):
        text = run(FIRST, tz="UTC")
        days = [r[:3] for r in rows(text, "Per day (UTC) and switch state")]
        self.assertEqual(days, [["2026-12-14", "off", "off"], ["2026-12-14", "on", "on"],
                                ["2026-12-15", "off", "off"]])

    def test_per_switch_state(self):
        text = run(FIRST, NEXT)
        self.assertEqual(rows(text, "Per Adaptive touch state"), [
            ["all", "off", "*", "2", "300", "32", "10.7", "15", "6", "40.0", "4", "0", "0", "-"],
            ["all", "on", "*", "5", "290", "15", "5.2", "9", "1", "11.1", "3", "3", "1", "33.3"],
        ])
        self.assertEqual([r[2] for r in rows(text, 'Per "Fix the previous word" state')], ["off", "on"])

    def test_a_line_in_two_exports_counts_once(self):
        both = rows(run(FIRST, NEXT), "Per Adaptive touch state")
        again = rows(run(FIRST, NEXT, NEXT), "Per Adaptive touch state")
        self.assertEqual(both, again)

    def test_no_session(self):
        self.assertEqual(run(os.devnull), "No typingSession line found.")


if __name__ == "__main__":
    unittest.main()
