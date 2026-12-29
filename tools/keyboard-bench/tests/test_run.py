"""run.sh from end to end, twice at once: what is kept under a key is what that run wrote.

The real run.sh and scripts, in a scratch checkout that is a develop commit; stubs for
`xcrun`, `xcodebuild` and `sw_vers` compile nothing and type nothing.

Run: python3 -I -m unittest discover -s tools/keyboard-bench/tests
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

BENCH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

# The simulator's side. A replay writes its own label as the text of every sentence. With MEET
# set, the first replay to type starts the second one and leaves it to write the first one's
# files, late: after the second one's own, before the second one's `finish`.
STUB = r'''#!%s -I
import json, os, plistlib, subprocess, sys
name, a = os.path.basename(sys.argv[0]), sys.argv[1:]

def write(out, label, pair):
    files = {"pair.tsv": ["run", "policy", "sentence", "gold", "decided", "meant", "typed", "final"],
             "pair-cost.tsv": ["run", "policy", "kind", "us"]} if pair else {
             "taps.tsv": ["lang", "sentence", "tap", "intended", "resolved", "x", "y", "engine_us", "plain", "hit_ns",
                          "visited", "journal_ns", "adaptive_ns", "lm_ms"],
             "commits.tsv": ["lang", "sentence", "intended", "typed", "final", "next", "predicted"],
             "texts.tsv": ["lang", "sentence", "intended", "final"],
             "register.tsv": ["lang", "before", "typed", "expected", "reported", "lexicon", "final"]}
    row = {"lang": "fr", "run": "fr@azerty", "policy": "detect", "sentence": "0", "gold": "fr", "decided": "fr",
           "meant": "un", "typed": "un", "intended": "un", "final": label, "kind": "letter", "us": "5"}
    for file, columns in files.items():
        lines = ["\t".join(columns)]
        if file in ("pair.tsv", "pair-cost.tsv", "texts.tsv"):
            lines.append("\t".join(row[c] for c in columns))
        with open(os.path.join(out, file), "w") as f:
            f.write("\n".join(lines) + "\n")

if name != "xcrun":
    print("1")
elif a[:3] == ["simctl", "list", "devices"]:
    print("one two")
elif a[:2] == ["simctl", "list"]:
    print(json.dumps({"devices": {"ios": [{"udid": u, "deviceTypeIdentifier": "iPhone"} for u in ("one", "two")]},
                      "runtimes": [{"identifier": "ios", "buildversion": "1"}]}))
elif a[:2] == ["simctl", "spawn"] and a[3] == "defaults":
    sys.stdout.buffer.write(plistlib.dumps({}))
elif a[:2] == ["simctl", "spawn"]:
    out, pair = a[6], bool(os.environ.get("SIMCTL_CHILD_KB_PAIR"))
    if os.environ.get("MEET"):
        clean = {k: v for k, v in os.environ.items() if k != "MEET" and not k.startswith("SIMCTL_CHILD_")}
        subprocess.run(json.loads(os.environ["MEET"]), check=True, env={**clean, "LATE": out})
    else:
        write(out, a[2], pair)
        if os.environ.get("LATE"):
            write(os.environ["LATE"], "one", pair)
elif "-o" in a:
    path = a[a.index("-o") + 1]
    open(path, "w").close()
    os.chmod(path, 0o755)
else:
    print("1")
'''


class RunTest(unittest.TestCase):

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.top = os.path.realpath(folder.name)
        self.root = os.path.join(self.top, "checkout")
        bench = os.path.join(self.root, "tools", "keyboard-bench")
        shutil.copytree(BENCH, bench, ignore=shutil.ignore_patterns("tests", "__pycache__", "corpus*", "runs"))
        for path, content in {
                "tools/keyboard-bench/corpus/fr.txt": "un\n", "tools/keyboard-bench/runs/fr.tsv": "sentence\ttap\n0\t0\n",
                "DictusCore/Sources/DictusCore/A.swift": "", ".gitignore": "build/\n__pycache__/\n",
                "DictusKeyboard/Vendored/AOSPTrie/src/a.cpp": "", "DictusKeyboard/Vendored/AOSPTrie/bridge/AOSPTrieBridge.mm": "",
                "DictusKeyboard/Resources/fr_spellcheck.dict": "", "DictusKeyboard/Resources/fr_ngrams.dict": "",
                "DictusKeyboard/Resources/fr_frequency.json": "", "DictusKeyboard/Resources/fr.hextm": ""}.items():
            path = os.path.join(self.root, path)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as f:
                f.write(content)
        tools = os.path.join(self.top, "bin")
        os.mkdir(tools)
        for name in ("xcrun", "xcodebuild", "sw_vers"):
            with open(os.path.join(tools, name), "w", encoding="utf-8") as f:
                f.write(STUB % sys.executable)
            os.chmod(os.path.join(tools, name), 0o755)
        for command in (["init", "-q", "-b", "develop"], ["add", "-A"], ["commit", "-q", "-m", "first"],
                        ["update-ref", "refs/remotes/origin/develop", "HEAD"]):
            subprocess.run(["git", "-C", self.root, "-c", "user.name=t", "-c", "user.email=t@t",
                            "-c", "commit.gpgsign=false", *command], check=True, capture_output=True)
        self.environment = {k: v for k, v in os.environ.items() if not k.startswith(("KB_", "BENCH_", "SIMCTL_CHILD_"))}
        self.environment.update(PATH=tools + os.pathsep + os.environ["PATH"],
                                DICTUS_BENCH_CACHE=os.path.join(self.top, "cache"))

    def command(self, udid, out, *options):
        return [os.path.join(self.root, "tools", "keyboard-bench", "run.sh"), "--udid", udid, "--langs", "fr",
                "--out", os.path.join(self.root, "build", out), *options]

    def run_bench(self, *command, **more):
        done = subprocess.run(command, env={**self.environment, **more}, capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stderr)
        return done.stdout

    def test_two_replays_to_one_folder_never_keep_the_other_ones_files(self):
        for mode, file in (((), "texts.tsv"), (("--bilingual",), "texts.tsv"), (("--pair", "fr,en"), "pair.tsv")):
            with self.subTest(mode):
                one = self.command("one", "shared", "--capital-i", *mode)
                two = self.command("two", "shared", "--spatial", *mode)
                self.run_bench(*one, MEET=json.dumps(two))
                for udid, option in (("two", "--spatial"), ("one", "--capital-i")):
                    report = self.run_bench(*self.command(udid, f"again-{udid}", option, *mode))
                    with open(os.path.join(self.root, "build", f"again-{udid}", file), encoding="utf-8") as f:
                        text = f.read().split()[-1]
                    self.assertEqual(text, udid, f"kept under the key of `{option}`, but typed by the other replay")
                    self.assertIn("kept result", report)


if __name__ == "__main__":
    unittest.main()
