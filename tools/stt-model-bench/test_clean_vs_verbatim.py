import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from clean_vs_verbatim import diff, parse_show, tokens


class RemovalTests(unittest.TestCase):
    def kinds(self, before, after):
        removed, _ = diff(tokens(before, "en"), tokens(after, "en"), "en")
        return [kind for kind, *_ in removed]

    def test_permission_for_a_different_person_needs_review(self):
        self.assertEqual(self.kinds("I can go, you can stay", "I can go, you stay"), ["other"])

    def test_adjacent_phrase_survives(self):
        self.assertEqual(self.kinds("we can we can go", "we can go"), ["repeat"])
        self.assertEqual(self.kinds("go go now", "go now"), ["repeat"])

    def test_partial_or_unretained_copy_needs_review(self):
        self.assertEqual(self.kinds("we can we go", "we go"), ["other"])
        self.assertEqual(self.kinds("go go now", "now"), ["other"])

    def test_hesitation(self):
        self.assertEqual(self.kinds("we um go", "we go"), ["hesitation"])


class ShowTests(unittest.TestCase):
    def parse(self, text):
        with TemporaryDirectory() as directory:
            path = Path(directory) / "show.txt"
            path.write_text(text)
            return parse_show(path)

    def test_multiline_and_next_fixture(self):
        result = self.parse(
            "━━ [a] lang=en stt=CO\n  polished: First.\n\n(Aside.)\nLast.\n"
            "            (success, 17ms, detected=en→polish)\n"
            "━━ [b] lang=fr stt=CO\n  polished: Oui.\n"
            "            (rejectedGuardrail, 9ms, detected=fr→polish, check=prefix)\n"
            "  engineOut: Non.\n")
        self.assertEqual(result, {"a": ("First.\n\n(Aside.)\nLast.", "success"),
                                  "b": ("Oui.", "rejectedGuardrail")})

    def test_paragraph_does_not_create_deletions(self):
        result = self.parse(
            "━━ [a] lang=en stt=CO\n  polished: We can go.\n\nYou can stay.\n"
            "            (success, 12ms, detected=en→natural)\n")
        raw = tokens("We can go. You can stay.", "en")
        self.assertEqual(diff(raw, tokens(result["a"][0], "en"), "en"), ([], []))

    def test_incomplete_fixture_is_not_silently_scored(self):
        with self.assertRaises(ValueError):
            self.parse("━━ [a] lang=en stt=CO\n  polished: First.\n")
