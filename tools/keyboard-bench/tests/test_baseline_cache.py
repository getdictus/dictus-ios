"""baseline_cache.py: what is kept, what every part of the key invalidates, what is refused.

A scratch git repository stands for the checkout and a stub for `xcrun`, `xcodebuild` and
`sw_vers`: no simulator, no Xcode.

Run: python3 -I -m unittest discover -s tools/keyboard-bench/tests
"""
import contextlib
import io
import json
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest
from types import SimpleNamespace
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import baseline_cache as cache  # noqa: E402

REAL_OUTPUT = cache.output
TAPS = "lang\tsentence\tresolved\tengine_us\tplain\thit_ns\tvisited\tjournal_ns\tadaptive_ns\tlm_ms\n"


class BaselineCacheTest(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        """The checkout, made once and copied for each test: starting git is what takes time here."""
        cls.top = cls.template = tempfile.mkdtemp()
        cls.addClassCleanup(shutil.rmtree, cls.template)
        cls.make_repository(cls)

    def setUp(self):
        self.top = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.top)
        shutil.copytree(self.template, self.top, dirs_exist_ok=True)
        self.root, self.out = self.path("repo"), self.path("out")
        self.corpus, self.runs = self.path("corpus"), self.path("runs")
        os.makedirs(self.out)
        self.write(os.path.join(self.corpus, "fr.txt"), "un\ndeux\n")
        self.write(os.path.join(self.runs, "fr.tsv"), "sentence\ttap\n0\t0\n0\t1\n1\t0\n")
        self.tools = {"model": "iPhone-17", "runtime": "iOS-26-5", "build": "23F77", "xcode": "Xcode 27.2",
                      "sdk": "24B1", "swift": "Swift 6.4", "macos": "26A1", "keyboard": {}, "language": "fr"}
        environment = {k: v for k, v in os.environ.items() if not k.startswith(("KB_", "BENCH_", "SIMCTL_CHILD_"))}
        environment["DICTUS_BENCH_CACHE"] = self.path("cache")
        for patch in (mock.patch.dict(os.environ, environment, clear=True),
                      mock.patch.object(cache, "output", self.stub)):
            patch.start()
            self.addCleanup(patch.stop)

    # MARK: Scaffolding

    def make_repository(self):
        self.root = os.path.join(self.top, "repo")
        for source in cache.SOURCES:
            self.write(self, os.path.join(self.root, source, "a.swift"), "let a = 1\n")
        self.write(self, os.path.join(self.root, ".gitignore"), "ignored.swift\n")
        self.git(self, "init", "-q", "-b", "develop")
        self.git(self, "add", "-A")
        self.git(self, "commit", "-q", "-m", "first")
        self.git(self, "update-ref", "refs/remotes/origin/develop", "HEAD")

    def on_develop(self):
        """For the tests git has no part in: the checkout is a clean develop commit."""
        patch = mock.patch.object(cache, "develop_commit", lambda root: "0" * 40)
        patch.start()
        self.addCleanup(patch.stop)

    def path(self, *names):
        return os.path.join(self.top, *names)

    def write(self, path, content):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(content)

    def git(self, *command):
        subprocess.run(["git", "-C", self.root, "-c", "user.name=t", "-c", "user.email=t@t", "-c",
                        "commit.gpgsign=false", *command], check=True, capture_output=True)

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", message)

    def stub(self, *command):
        t = self.tools
        if command[0] == "git":
            return REAL_OUTPUT(*command)
        if command[:3] == ("xcrun", "simctl", "list"):
            return json.dumps({"devices": {t["runtime"]: [{"udid": "U", "deviceTypeIdentifier": t["model"]}]},
                               "runtimes": [{"identifier": t["runtime"], "buildversion": t["build"]}]}).encode()
        if command[:3] == ("xcrun", "simctl", "spawn"):
            return plistlib.dumps({"AppleLanguages": [t["language"]]} if command[-2] == "-g" else t["keyboard"])
        if command[0] == "xcodebuild":
            return t["xcode"].encode()
        if command[0] == "sw_vers":
            return t["macos"].encode()
        return (t["swift"] if "swiftc" in command else t["sdk"]).encode()

    def args(self, *options):
        return SimpleNamespace(root=self.root, udid="U", out=self.out, corpus=self.corpus, runs=self.runs, langs="fr",
                               arguments=["--udid", "U", "--out", self.out, *options])

    def replay(self, sentences=(0, 1), final="un"):
        """What the bench writes."""
        self.write(os.path.join(self.out, "taps.tsv"), TAPS + "fr\t0\tu\t120\tu\t900\t3\t0\t0\t0.00\n")
        self.write(os.path.join(self.out, "commits.tsv"), "lang\tfinal\nfr\tun\n")
        self.write(os.path.join(self.out, "texts.tsv"),
                   "lang\tsentence\tfinal\n" + "".join(f"fr\t{s}\t{final}\n" for s in sentences))
        self.write(os.path.join(self.out, "register.tsv"), "lang\tfinal\n")

    def read(self, name):
        with open(os.path.join(self.out, name), encoding="utf-8") as f:
            return f.read()

    def keep(self, *options):
        self.assertTrue(cache.begin(self.args(*options)).startswith("replay"))
        self.replay()
        self.assertIn("kept as", cache.finish(self.args(*options)))
        self.assertServed(True, *options)

    def assertServed(self, served, *options):
        try:
            word = cache.begin(self.args(*options)).split()[0]
        except cache.NotKept:
            word = "off"
        self.assertEqual(word == "kept", served, word)

    # MARK: What is served

    def test_the_second_replay_is_served_without_its_times(self):
        self.keep()
        before = self.read("texts.tsv")
        for name in os.listdir(self.out):
            os.remove(os.path.join(self.out, name))
        self.assertRegex(cache.begin(self.args()), r"^kept develop, kept result [0-9a-f]{12} of \d{4}-\d\d-\d\d \d\d:\d\d")
        self.assertEqual(self.read("texts.tsv"), before)
        self.assertEqual(self.read("taps.tsv"), TAPS + "fr\t0\tu\t\tu\t\t3\t\t\t\n")

    def test_another_checkout_and_the_same_options_in_another_order_are_served(self):
        self.keep("--spatial", "--langs", "fr")
        self.assertServed(True, "--langs", "fr", "--spatial")
        moved = self.path("moved")
        shutil.copytree(self.root, moved)
        self.root = moved
        self.assertServed(True, "--spatial", "--langs", "fr")

    def test_fresh_replays_and_keeps_the_new_result(self):
        self.on_develop()
        self.keep()
        self.assertServed(False, "--fresh")
        self.replay(final="autre")
        errors = io.StringIO()
        with contextlib.redirect_stderr(errors):
            cache.finish(self.args("--fresh"))
        self.assertIn("did not repeat itself", errors.getvalue())
        self.assertServed(True)
        self.assertIn("autre", self.read("texts.tsv"))

    # MARK: Every part of the key

    def test_each_tool_simulator_and_setting_invalidates(self):
        self.on_develop()
        self.keep()
        for part, other in {"model": "iPhone-16e", "runtime": "iOS-27-2", "build": "23F78", "xcode": "Xcode 27.3",
                            "sdk": "24B2", "swift": "Swift 6.5", "macos": "26A2", "language": "en",
                            "keyboard": {"dictus.numberRow": True}}.items():
            with self.subTest(part), mock.patch.dict(self.tools, {part: other}):
                self.assertServed(False)
        self.assertServed(True)

    def test_what_a_replay_leaves_in_the_simulator_does_not_invalidate(self):
        self.on_develop()
        self.keep()
        left = {"dictus.language": "en", "adaptiveTouch.resetAt": 1.5, "ngramDiagnostic": "ok",
                "dictus.userDictionary": {}, "dictus.keyboardLayoutsByLanguage": {}}
        with mock.patch.dict(self.tools, {"keyboard": left}):
            self.assertServed(True)
        for name, value in {"dictus.userDictionary": {"dictus": 2},
                            "dictus.keyboardLayoutsByLanguage": {"en": "azerty"}}.items():
            with self.subTest(name), mock.patch.dict(self.tools, {"keyboard": {**left, name: value}}):
                self.assertServed(False)

    def test_each_option_invalidates(self):
        self.on_develop()
        self.keep()
        for name, takes_value in cache.OPTIONS.items():
            with self.subTest(name):
                self.assertServed(False, name, *(["1"] if takes_value else []))
        self.assertServed(True)

    def test_the_corpus_and_the_runs_invalidate_by_content(self):
        self.on_develop()
        self.keep()
        for path in (os.path.join(self.corpus, "fr.txt"), os.path.join(self.runs, "fr.tsv")):
            with self.subTest(path):
                with open(path, encoding="utf-8") as f:
                    before = f.read()
                self.write(path, before + "2\t0\n")
                self.assertServed(False)
                self.write(path, before)
                self.assertServed(True)

    def test_another_develop_commit_invalidates(self):
        self.keep()
        self.commit("second")
        self.git("update-ref", "refs/remotes/origin/develop", "HEAD")
        self.assertServed(False)

    # MARK: What is always replayed

    def refused(self, *options):
        with self.assertRaises(cache.NotKept) as raised:
            cache.begin(self.args(*options))
        return str(raised.exception)

    def test_a_branch_is_replayed_even_once_merged(self):
        self.git("checkout", "-q", "-b", "feature")
        self.commit("candidate")
        self.assertIn("not a develop commit", self.refused())
        self.git("checkout", "-q", "develop")
        self.git("merge", "-q", "--no-ff", "feature")
        self.git("update-ref", "refs/remotes/origin/develop", "HEAD")
        self.git("checkout", "-q", "feature")
        self.assertIn("not a develop commit", self.refused())

    def test_a_changed_checkout_is_replayed(self):
        self.keep()
        extra = os.path.join(self.root, "note.md")
        self.write(extra, "x")
        self.assertIn("has changes", self.refused())
        os.remove(extra)
        for source in cache.SOURCES:  # what git status does not show, and the build would read
            with self.subTest(source):
                hidden = os.path.join(self.root, source, "ignored.swift")
                self.write(hidden, "x")
                self.assertServed(False)
                os.remove(hidden)
        self.assertServed(True)

    def test_an_unknown_option_and_a_set_variable_are_replayed(self):
        self.on_develop()
        for name in ("--no-build", "--journal", "--lm", "--probe", "--adaptive-load", "--not-written-yet"):
            self.assertIn(name, self.refused(name, "x"))
        for name in ("KB_TRACE", "SIMCTL_CHILD_KB_LM"):
            with mock.patch.dict(os.environ, {name: "1"}):
                self.assertIn(name, self.refused())

    # MARK: What is never kept

    def finish_refused(self):
        with self.assertRaises(cache.NotKept) as raised:
            cache.finish(self.args())
        self.assertServed(False)
        return str(raised.exception)

    def test_a_partial_replay_is_not_kept(self):
        self.on_develop()
        cache.begin(self.args())
        self.replay(sentences=(0,))
        self.assertIn("not complete", self.finish_refused())
        self.replay()
        os.remove(os.path.join(self.out, "commits.tsv"))
        cache.begin(self.args())
        self.assertIn("did not write commits.tsv", self.finish_refused())

    def test_files_left_by_an_earlier_replay_are_not_kept(self):
        self.on_develop()
        self.replay()
        for name in cache.expected_files({}):
            os.utime(os.path.join(self.out, name), (1, 1))
        cache.begin(self.args())
        self.assertIn("did not write", self.finish_refused())

    def test_a_failed_replay_leaves_nothing(self):
        self.on_develop()
        cache.begin(self.args())
        self.replay()  # the bench stops here: run.sh never calls finish
        self.assertServed(False)

    def test_a_change_during_the_replay_is_not_kept(self):
        self.on_develop()
        cache.begin(self.args())
        self.replay()
        self.write(os.path.join(self.corpus, "fr.txt"), "trois\n")
        self.assertIn("corpus", self.finish_refused())

    def test_a_damaged_result_is_replayed(self):
        self.on_develop()
        self.keep()
        entry, = os.listdir(self.path("cache"))
        with open(self.path("cache", entry), encoding="utf-8") as f:
            whole = f.read()
        changed = whole.replace("\\tun\\n", "\\tdeux\\n", 1)
        self.assertNotEqual(changed, whole)
        for name, content in {"cut short": whole[:-20], "changed": changed}.items():
            with self.subTest(name):
                self.write(self.path("cache", entry), content)
                self.assertServed(False)
                self.replay()
                cache.finish(self.args())
                self.assertServed(True)

    def test_the_folder_stays_bounded_and_strangers_stay(self):
        self.on_develop()
        self.write(self.path("cache", "someone-else.txt"), "x")
        with mock.patch.object(cache, "MAX_ENTRIES", 2):
            for n, width in enumerate(("1", "2", "3")):
                self.keep("--width", width)
                for name in os.listdir(self.path("cache")):
                    if name.endswith(".json") and os.path.getmtime(self.path("cache", name)) > 1000:
                        os.utime(self.path("cache", name), (n + 1, n + 1))
        self.assertServed(False, "--width", "1")
        self.assertServed(True, "--width", "2")
        self.assertServed(True, "--width", "3")
        self.assertTrue(os.path.exists(self.path("cache", "someone-else.txt")))

    def test_a_write_that_fails_leaves_the_kept_result_and_no_draft(self):
        self.on_develop()
        self.keep()
        entries = os.listdir(self.path("cache"))
        cache.begin(self.args("--fresh"))
        self.replay()
        with mock.patch.object(cache.os, "replace", side_effect=OSError("disk full")), self.assertRaises(OSError):
            cache.finish(self.args("--fresh"))
        self.assertEqual(os.listdir(self.path("cache")), entries)
        self.assertServed(True)

    # MARK: What is never deleted

    def assertRefused(self, folder, name, *kept):
        with self.assertRaises(cache.Refused):
            cache.remove_own(folder, name)
        for path in kept:
            self.assertTrue(os.path.lexists(path), path)

    def test_an_empty_path_deletes_nothing(self):
        witness = self.path("cache", "a" * 64 + ".json")
        self.write(witness, "x")
        for folder, name in (("", os.path.basename(witness)), (None, os.path.basename(witness)),
                             (self.path("cache"), ""), (self.path("cache"), None)):
            with self.subTest(folder=folder, name=name):
                self.assertRefused(folder, name, witness)

    def test_a_path_outside_the_folder_or_another_name_deletes_nothing(self):
        outside = self.path("a" * 64 + ".json")
        other = self.path("cache", "notes.txt")
        self.write(outside, "x")
        self.write(other, "x")
        for name in ("../" + os.path.basename(outside), outside, "notes.txt", "*", "."):
            with self.subTest(name):
                self.assertRefused(self.path("cache"), name, outside, other)

    def test_a_link_or_a_folder_deletes_nothing(self):
        outside = self.path("outside", "witness.txt")
        self.write(outside, "x")
        os.makedirs(self.path("cache"))
        link, folder = "a" * 64 + ".json", "b" * 64 + ".json"
        os.symlink(outside, self.path("cache", link))
        self.write(self.path("cache", folder, "witness.txt"), "x")
        self.assertRefused(self.path("cache"), link, outside, self.path("cache", link))
        self.assertRefused(self.path("cache"), folder, self.path("cache", folder, "witness.txt"))

    def test_the_command_stops_in_error_on_a_link(self):
        self.on_develop()
        outside = self.path("witness.txt")
        self.write(outside, "x")
        os.symlink(outside, os.path.join(self.out, cache.STATE))
        command = ["baseline_cache.py", "begin", "--root", self.root, "--udid", "U", "--out", self.out,
                   "--corpus", self.corpus, "--runs", self.runs, "--langs", "fr", "--", "--udid", "U"]
        with mock.patch.object(sys, "argv", command), self.assertRaises(SystemExit) as stopped:
            cache.main()
        self.assertIn("nothing deleted, stopped", str(stopped.exception.code))
        with open(outside, encoding="utf-8") as f:
            self.assertEqual(f.read(), "x")


if __name__ == "__main__":
    unittest.main()
