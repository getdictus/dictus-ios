"""remove_own.sh, how run.sh deletes: its own two files, and otherwise nothing.

Every file here is a witness the test makes in its own temporary folder.

Run: python3 -I -m unittest discover -s tools/keyboard-bench/tests
"""
import os
import subprocess
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "remove_own.sh")


class RemoveOwnTest(unittest.TestCase):

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.top = os.path.realpath(folder.name)
        self.root = os.path.join(self.top, "checkout")
        self.bin = os.path.join(self.root, "build", "keyboard-bench", "bin")
        self.binary = self.witness(self.bin, "keyboard-bench")

    def witness(self, folder, name):
        os.makedirs(folder, exist_ok=True)
        path = os.path.join(folder, name)
        with open(path, "w", encoding="utf-8") as f:
            f.write("x")
        return path

    def remove(self, folder, name, root=None):
        """Whether the script went on after remove_own."""
        done = subprocess.run(
            ["bash", "-c", 'set -euo pipefail; ROOT="$2"; source "$1"; BIN="$3"; remove_own "$BIN" "$4"; echo went on',
             "test", SCRIPT, self.root if root is None else root, folder, name], capture_output=True, text=True)
        self.assertEqual(done.returncode == 0, "went on" in done.stdout, done.stderr)
        return done.returncode == 0

    def assertRefused(self, folder, name, *kept, root=None):
        self.assertFalse(self.remove(folder, name, root))
        for path in (self.binary, *kept):
            self.assertTrue(os.path.lexists(path), path)

    def test_deletes_its_own_file_and_accepts_that_it_is_gone(self):
        stamp = self.witness(self.bin, "commit")
        self.assertTrue(self.remove(self.bin, "commit"))
        self.assertFalse(os.path.exists(stamp))
        self.assertTrue(self.remove(self.bin, "commit"))
        self.assertTrue(os.path.exists(self.binary))

    def test_an_empty_path_stops(self):
        self.assertRefused("", "keyboard-bench")
        self.assertRefused(self.bin, "")
        self.assertRefused(self.bin, "keyboard-bench", root="")

    def test_an_unset_path_stops(self):
        done = subprocess.run(["bash", "-c", 'ROOT="$2"; source "$1"; remove_own "${BIN:?}" commit; echo went on',
                               "test", SCRIPT, self.root], capture_output=True, text=True,
                              env={k: v for k, v in os.environ.items() if k != "BIN"})
        self.assertNotEqual(done.returncode, 0)
        self.assertNotIn("went on", done.stdout)

    def test_another_folder_or_another_name_stops(self):
        elsewhere = self.witness(os.path.join(self.top, "elsewhere"), "keyboard-bench")
        other = self.witness(self.bin, "fr_spellcheck.dict")
        self.assertRefused(os.path.dirname(elsewhere), "keyboard-bench", elsewhere)
        self.assertRefused(os.path.join(self.bin, "..", "..", "..", "..", "elsewhere"), "keyboard-bench", elsewhere)
        for name in ("fr_spellcheck.dict", "../../../../elsewhere/keyboard-bench", "*", "."):
            with self.subTest(name):
                self.assertRefused(self.bin, name, elsewhere, other)

    def test_a_link_out_of_the_folder_stops(self):
        outside = self.witness(os.path.join(self.top, "outside"), "commit")
        os.symlink(outside, os.path.join(self.bin, "commit"))
        self.assertRefused(self.bin, "commit", outside, os.path.join(self.bin, "commit"))

    def test_a_folder_that_is_a_link_stops(self):
        outside = self.witness(os.path.join(self.top, "outside"), "commit")
        os.makedirs(os.path.join(self.root, "build", "keyboard-bench-debug"))
        linked = os.path.join(self.root, "build", "keyboard-bench-debug", "bin")
        os.symlink(os.path.dirname(outside), linked)
        self.assertRefused(linked, "commit", outside)


if __name__ == "__main__":
    unittest.main()
