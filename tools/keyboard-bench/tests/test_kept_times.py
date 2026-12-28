"""The two comparisons read a kept develop result, which has no times: the words and letters are
compared, the times print n/a and never count as 0.

Run: python3 -I -m unittest discover -s tools/keyboard-bench/tests
"""
import os
import subprocess
import sys
import tempfile
import unittest

BENCH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
COLUMNS = "lang\tsentence\ttap\tintended\tresolved\tx\ty\tengine_us\tplain\thit_ns\tvisited\tjournal_ns\tadaptive_ns\tlm_ms\n"


class KeptTimesTest(unittest.TestCase):

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.top = folder.name

    def replay(self, name, *times):
        """A replay of one tap per (engine_us, hit_ns, lm_ms); the second letter is typed wrong."""
        out = os.path.join(self.top, name)
        os.mkdir(out)
        taps = "".join(f"fr\t0\t{i}\tu\t{'ui'[i == 1]}\t1\t1\t{engine}\tu\t{hit}\t3\t\t\t{lm}\n"
                       for i, (engine, hit, lm) in enumerate(times))
        for file, content in {"taps.tsv": COLUMNS + taps, "texts.tsv": "lang\tsentence\tintended\tfinal\nfr\t0\tun\tin\n",
                              "commits.tsv": "lang\tsentence\tintended\ttyped\tfinal\tnext\tpredicted\n"
                                             "fr\t0\tun\tin\tin\t\t\n"}.items():
            with open(os.path.join(out, file), "w", encoding="utf-8") as f:
                f.write(content)
        return out

    def output(self, script, *arguments):
        done = subprocess.run([sys.executable, "-I", os.path.join(BENCH, script), *arguments], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stderr)
        return done.stdout

    def test_compare_hits(self):
        kept = self.replay("kept", ("", "", ""), ("", "", ""))
        timed = self.replay("timed", (2000, 4000, "0.00"), (2000, 4000, "0.00"))
        part = self.replay("part", ("", "", ""), (2000, 4000, "0.00"))
        for plain, model, times in ((kept, kept, "n/a | n/a | n/a | n/a"), (kept, timed, "n/a | 4.0 | 4.0 | 4.0"),
                                    (timed, kept, "4.0 | n/a | n/a | n/a"), (part, part, "4.0 | 4.0 | 4.0 | 4.0")):
            with self.subTest(times):
                report = self.output("compare_hits.py", "--plain", plain, "--model", model)
                self.assertIn(f"| fr | 2 | {times} | 3 | 3 | 3 |", report)
                self.assertIn("| fr | 2 | 1 | 1 | 0 | **1** | 1 (50.0%) | 1 of 1 | 1 of 1 |", report)

    def test_the_language_model_comparison(self):
        kept = self.replay("off", ("", "", ""), ("", "", ""))
        timed = self.replay("on", (2000, 4000, "1.50"), ("", "", ""))
        report = self.output("../keyboard-lm/compare.py", f"off={kept}", f"on={timed}")
        self.assertIn("| fr | off | 1 / 1 | 0 | 0 | 0 | 1 | n/a | n/a / n/a | n/a / n/a | n/a / n/a (0) | n/a / n/a (0) |", report)
        self.assertIn("| n/a / n/a | 2.00 / 2.00 | n/a / n/a (0) | 1.50 / 1.50 (1) |", report)


if __name__ == "__main__":
    unittest.main()
