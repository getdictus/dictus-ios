#!/usr/bin/env python3
"""Tests for typing_session_report.py on fixtures/: session lines (both switch states, two
overlapping exports, a collapsed `repeated=N` line, an invalid repeat, two identical lines, a
session past midnight UTC, a malformed line) and daily totals (an A/B/A end-of-protocol
export, undos taken by the day and state of their correction, the JSON file, an overlap
between them, two snapshots with equal sessions but a later origin undo, a malformed
entry).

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
FINAL = os.path.join(HERE, "fixtures", "ab-protocol-final-export.log")
DAILY_JSON = os.path.join(HERE, "fixtures", "typing-session-daily.json")
INVALID_REPEAT = os.path.join(HERE, "fixtures", "invalid-repeat.log")
IDENTICAL = os.path.join(HERE, "fixtures", "identical-sessions.log")
MONDAY = os.path.join(HERE, "fixtures", "monday-export.log")
TUESDAY = os.path.join(HERE, "fixtures", "tuesday-export.log")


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

    def test_an_invalid_repeat_skips_the_line(self):
        with contextlib.redirect_stderr(io.StringIO()):
            for repeat in ("x", "0", "-2"):
                self.assertIsNone(report.parse_line(
                    "[2026-12-13T20:19:34Z] DEBUG   [keyboard] <KBD> typingSession keys=1 backspaces=0 "
                    "autocorrections=0 autocorrectionsUndone=0 suggestionsPicked=0 retroRevisions=0 "
                    f"retroUndone=0 adaptive=on retro=off repeated={repeat}"
                ))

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
        self.assertEqual(rows(text, "Session lines: per day (Europe/Paris) and switch state"), [
            ["2026-12-14", "on", "on", "4", "250", "14", "5.6", "7", "1", "14.3", "2", "2", "1", "50.0"],
            # 23:30 UTC on the 14th is the 15th in Paris.
            ["2026-12-15", "off", "off", "2", "300", "32", "10.7", "15", "6", "40.0", "4", "0", "0", "-"],
            ["2026-12-16", "on", "on", "1", "40", "1", "2.5", "2", "0", "0.0", "1", "1", "0", "0.0"],
        ])

    def test_per_day_in_utc(self):
        text = run(FIRST, tz="UTC")
        days = [r[:3] for r in rows(text, "Session lines: per day (UTC) and switch state")]
        self.assertEqual(days, [["2026-12-14", "off", "off"], ["2026-12-14", "on", "on"],
                                ["2026-12-15", "off", "off"]])

    def test_per_switch_state(self):
        text = run(FIRST, NEXT)
        self.assertEqual(rows(text, "Session lines: per Adaptive touch state"), [
            ["all", "off", "*", "2", "300", "32", "10.7", "15", "6", "40.0", "4", "0", "0", "-"],
            ["all", "on", "*", "5", "290", "15", "5.2", "9", "1", "11.1", "3", "3", "1", "33.3"],
        ])
        self.assertEqual([r[2] for r in rows(text, 'Session lines: per "Fix the previous word" state')], ["off", "on"])

    def test_a_line_in_two_exports_counts_once(self):
        both = rows(run(FIRST, NEXT), "Session lines: per Adaptive touch state")
        again = rows(run(FIRST, NEXT, NEXT), "Session lines: per Adaptive touch state")
        self.assertEqual(both, again)

    def test_two_identical_lines_are_two_sessions(self):
        # Two short sessions ending in the same second with the same counts write the same
        # line; a line between them keeps the log from collapsing them into `repeated=2`.
        once = rows(run(IDENTICAL), "Session lines: per Adaptive touch state")
        self.assertEqual(once, [["all", "on", "*", "2", "10", "0", "0.0", "0", "0", "-", "0", "0", "0", "-"]])
        # The same export given twice is still two sessions, not four.
        self.assertEqual(rows(run(IDENTICAL, IDENTICAL), "Session lines: per Adaptive touch state"), once)

    def test_an_invalid_repeat_does_not_stop_the_report(self):
        text = run(INVALID_REPEAT)
        # The two lines with `repeated=x` and `repeated=0` are skipped, the third is read...
        self.assertEqual([r[3:5] for r in rows(text, "Session lines: per Adaptive touch state")],
                         [["1", "30"]])
        # ...and the daily row after them too.
        self.assertEqual([r[:5] for r in rows(text, "Daily totals: per day (Europe/Paris) and switch state")],
                         [["2026-12-18", "off", "off", "4", "400"]])

    def test_no_session(self):
        self.assertEqual(run(os.devnull), "No typingSessionDaily or typingSession line found.")

    def test_session_lines_alone_print_no_daily_table(self):
        self.assertNotIn("Daily totals", run(FIRST))


class DailyTotalsTests(unittest.TestCase):
    def test_a_daily_line(self):
        entry = report.parse_daily_line(
            "typingSessionDaily day=2026-12-14 adaptive=on retro=off sessions=3 keys=120 backspaces=8 "
            "autocorrections=4 autocorrectionsUndone=1 suggestionsPicked=2 retroRevisions=1 retroUndone=0 "
            "originAutocorrectionsUndone=2 originRetroUndone=0"
        )
        self.assertEqual(entry[:4], ("2026-12-14", "on", "off", 3))
        self.assertEqual(entry[4]["keys"], 120)
        # The undos come from the origin fields: those of this day and state's corrections.
        self.assertEqual(entry[4]["autocorrectionsUndone"], 2)

    def test_the_end_of_protocol_export(self):
        text = run(FINAL)
        days = rows(text, "Daily totals: per day (Europe/Paris) and switch state")
        self.assertEqual([r[:4] for r in days], [
            ["2026-12-15", "on", "on", "30"],
            ["2026-12-16", "on", "on", "20"],
            ["2026-12-17", "off", "off", "25"],
            ["2026-12-18", "off", "off", "25"],
            ["2026-12-19", "off", "off", "2"],
            ["2026-12-19", "on", "on", "28"],
            ["2026-12-20", "on", "on", "1"],
        ])
        # The malformed `adaptive=maybe` entry of the 21st is skipped.
        self.assertNotIn("2026-12-21", text)
        # A revision made on the 16th (retro on) was undone on the 17th, in a session that
        # ended with both switches off: it counts against the 16th's row, not the 17th's.
        by_day = {(r[0], r[1]): r for r in days}
        self.assertEqual(by_day[("2026-12-16", "on")][12], "2")
        self.assertEqual(by_day[("2026-12-17", "off")][12], "0")
        self.assertEqual(rows(text, "Daily totals: per Adaptive touch state"), [
            ["all", "off", "*", "52", "5200", "428", "8.2", "218", "44", "20.2", "67", "0", "0", "-"],
            ["all", "on", "*", "79", "7880", "472", "6.0", "237", "22", "9.3", "99", "25", "5", "20.0"],
        ])
        # The export's session line is still read, for detail.
        self.assertIn("Session lines: per day", text)

    def test_a_daily_line_without_origin_undos_is_skipped(self):
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertIsNone(report.parse_daily_line(
                "typingSessionDaily day=2026-12-14 adaptive=on retro=off sessions=3 keys=120 backspaces=8 "
                "autocorrections=4 autocorrectionsUndone=1 suggestionsPicked=2 retroRevisions=1 retroUndone=0"
            ))

    def test_the_json_file(self):
        days = rows(run(DAILY_JSON), "Daily totals: per day (Europe/Paris) and switch state")
        self.assertEqual([r[:5] for r in days], [
            ["2026-12-14", "on", "on", "2", "100"],
            ["2026-12-15", "on", "on", "15", "1500"],
        ])

    def test_an_overlap_keeps_the_latest_cumulative_entry(self):
        days = rows(run(DAILY_JSON, FINAL), "Daily totals: per day (Europe/Paris) and switch state")
        by_day = {(r[0], r[1]): r[3] for r in days}
        self.assertEqual(by_day[("2026-12-15", "on")], "30")  # the export's 30, not the file's 15
        self.assertEqual(by_day[("2026-12-14", "on")], "2")   # only in the file

    def test_an_undo_that_adds_no_session_survives_the_overlap(self):
        # Tuesday's export holds Monday's entry with the same 3 sessions but one more origin
        # undo: a revision of Monday undone on Tuesday. Whatever the order, the undo stays.
        for paths in ((MONDAY, TUESDAY), (TUESDAY, MONDAY)):
            days = rows(run(*paths), "Daily totals: per day (Europe/Paris) and switch state")
            monday = next(r for r in days if r[0] == "2026-12-14")
            self.assertEqual(monday[3], "3")
            self.assertEqual(monday[11:14], ["2", "1", "50.0"])

    def test_an_unreadable_json_file_is_skipped(self):
        import tempfile
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as handle:
            handle.write("{not json")
        try:
            self.assertEqual(run(handle.name), "No typingSessionDaily or typingSession line found.")
        finally:
            os.unlink(handle.name)


if __name__ == "__main__":
    unittest.main()
