"""score.py's case-sensitive count of the English pronoun mid-sentence (#1103).

Run: python3 -I -m unittest discover -s tools/keyboard-bench/tests
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import score  # noqa: E402


def row(intended, final, lang="en"):
    return {"lang": lang, "intended": intended, "final": final}


class CapitalITest(unittest.TestCase):

    def test_counts_the_pronoun_mid_sentence_with_and_without_its_capital(self):
        counts = score.capital_i_counts([
            row("so i think i'm late", "So i think I'm late"),
            row("ok i'll call you", "Ok I’ll call you"),
        ])
        self.assertEqual(counts["en"], [3, 2])

    def test_the_first_word_and_a_wrong_word_are_not_counted(self):
        counts = score.capital_i_counts([
            row("i think so", "I think so"),
            row("so i'm home", "So in home"),
        ])
        self.assertEqual(dict(counts), {})

    def test_a_language_without_the_pronoun_adds_no_section(self):
        self.assertEqual(score.capital_i_section([row("je pense que oui", "Je pense que oui", "fr")]), [])

    def test_the_section_reports_each_language(self):
        lines = score.capital_i_section([row("yes i do", "Yes i do")])
        self.assertIn("| en | 1 | 0 | 1 |", lines)


if __name__ == "__main__":
    unittest.main()
