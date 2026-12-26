#!/usr/bin/env python3
"""
baseline_cache.py -- Keeps the replay of a develop checkout, so that a before/after does
not replay a develop that has not changed. Called by run.sh, never by hand.

  begin   before the build. Prints one line, a word and a note for the report:
            off <reason>     this replay is not kept and nothing kept is used
            replay <note>    a develop checkout with nothing kept: replay it
            kept <note>      the kept files were copied into --out: replay nothing
  finish  after the replay. Checks that nothing changed meanwhile and that the replay is
          complete, then keeps it. Prints the note for the report.

Only a clean checkout of a commit of develop's own history (first parents of
origin/develop) is ever kept or reused: a branch is always replayed, even once merged.

The key is everything that can change what the replay writes: the commit, the content of the
sources, the bench, the corpus and the runs, the options, the simulator's model and iOS
build, the keyboard settings it holds, Xcode, the SDK, the compiler and macOS. One
difference is another key. An option this file does not know is never kept, so a new
option of run.sh cannot be served the result of a replay made without it.

A result is one file, `<key>.json`, written beside its name and put in place by one rename.
Files are deleted by `remove_own` alone, one by one, by name.

Times are not kept: they measure the Mac's load at that moment, not the code. Their
columns come back empty and the report prints n/a. `run.sh --fresh` measures them.
"""

import argparse
import csv
import datetime
import hashlib
import json
import os
import plistlib
import re
import subprocess
import sys
import time

FORMAT = 1
MAX_ENTRIES = 60
MAX_BYTES = 200 * 1024 * 1024

# run.sh's options that a kept replay may have, and whether each takes a value.
OPTIONS = {
    "--langs": True, "--width": True, "--height": True, "--hit": True, "--model": True,
    "--spatial": False, "--layout": True, "--spatial-tune": True, "--pair": True,
    "--bilingual": False, "--types-french": False, "--adaptive": True, "--adaptive-tune": True,
    "--lexicon": True, "--apple-dictionary": False, "--capital-i": False,
    "--elision-letter": False, "--french-everyday": False, "--contractions": False,
    "--retroactive": False, "--field": True,
}
# Left out of the key: where the result goes, which simulator of the same model and iOS
# runs it, and the corpus and runs, which the key holds by content.
OUTSIDE_KEY = {"--udid": True, "--out": True, "--fresh": False, "--corpus": True, "--runs": True}

# What the replay reads from the checkout. Hashed on disk: git does not report an ignored
# file or one marked assume-unchanged, and run.sh would still compile it.
SOURCES = ["DictusCore/Sources/DictusCore", "DictusKeyboard", "tools/keyboard-bench"]

# Columns that hold a time.
TIMES = {"taps.tsv": ["engine_us", "hit_ns", "journal_ns", "adaptive_ns", "lm_ms"], "pair-cost.tsv": ["us"]}


# Settings every replay overwrites before it reads them, or only writes: the active language,
# set for each run; the date the adaptive profile was reset; the n-gram loader's last message.
WRITTEN_BY_THE_BENCH = {"dictus.language", "adaptiveTouch.resetAt", "ngramDiagnostic"}


class NotKept(Exception):
    """Why this replay is neither kept nor served from a kept one."""


class Refused(Exception):
    """A deletion that is not one of this file's own: the bench stops."""


def output(*command):
    return subprocess.run(command, check=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout


def text(*command):
    return output(*command).decode().strip()


def cache_dir():
    return os.environ.get("DICTUS_BENCH_CACHE") or os.path.expanduser("~/Library/Caches/dictus-keyboard-bench")


# MARK: - Deleting

RESULT = r"[0-9a-f]{64}\.json"
DRAFT = RESULT + r"\.draft-[0-9]+"
STATE = ".baseline-key.json"


def own_path(folder, name):
    """`name` in `folder`, or Refused unless it is one of the names this file writes and
    neither an empty path, a link nor anything but a file stands there."""
    if not folder or not name:
        raise Refused("empty path")
    if not re.fullmatch(f"{RESULT}|{DRAFT}|{re.escape(STATE)}", name):
        raise Refused(f"{name} is not a file of the kept results")
    real = os.path.realpath(folder)
    path = os.path.join(real, name)
    if os.path.realpath(path) != path:
        raise Refused(f"{path} is a link to {os.path.realpath(path)}")
    if os.path.lexists(path) and not os.path.isfile(path):
        raise Refused(f"{path} is not a file")
    return path


def remove_own(folder, name):
    path = own_path(folder, name)
    if os.path.lexists(path):
        os.remove(path)


# MARK: - The key

def kept_options(arguments):
    """The options that change the replay, or NotKept for one that is never kept."""
    options = {}
    rest = list(arguments)
    while rest:
        name = rest.pop(0)
        if name in OUTSIDE_KEY:
            if OUTSIDE_KEY[name]:
                rest.pop(0)
        elif name in OPTIONS:
            options[name] = rest.pop(0) if OPTIONS[name] else True
        else:
            raise NotKept(f"{name} is always replayed")
    return options


def digest_file(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def digest_tree(*folders):
    """One digest of every file under the folders: names, relative to each folder, and content."""
    total = hashlib.sha256()
    for folder in folders:
        if not os.path.isdir(folder):
            raise NotKept(f"no folder {folder}")
        for here, subfolders, files in os.walk(folder, followlinks=True):
            subfolders[:] = sorted(s for s in subfolders if s != "__pycache__")
            for name in sorted(files):
                if name == ".DS_Store":
                    continue
                path = os.path.join(here, name)
                total.update(f"{os.path.relpath(path, folder)}\0{digest_file(path)}\n".encode())
        total.update(b"\0")
    return total.hexdigest()


def develop_commit(root):
    git = ("git", "-C", root)
    head = text(*git, "rev-parse", "HEAD")
    try:
        history = text(*git, "rev-list", "--first-parent", "refs/remotes/origin/develop").split()
    except subprocess.CalledProcessError:
        raise NotKept("no origin/develop here")
    if head not in history:
        raise NotKept("not a develop commit")
    if text(*git, "status", "--porcelain", "--untracked-files=all"):
        raise NotKept("the checkout has changes")
    return head


def simulator(udid):
    """The simulator's model, iOS build and the settings the replay can read off it."""
    listed = json.loads(output("xcrun", "simctl", "list", "-j"))
    for runtime, devices in listed["devices"].items():
        for device in devices:
            if device["udid"] == udid:
                build = [r["buildversion"] for r in listed["runtimes"] if r["identifier"] == runtime]
                if len(build) != 1:
                    raise NotKept(f"unknown build of {runtime}")
                return {"model": device["deviceTypeIdentifier"], "ios": runtime, "ios build": build[0],
                        "settings": settings(udid)}
    raise NotKept(f"unknown simulator {udid}")


def settings(udid):
    def domain(name):
        return plistlib.loads(output("xcrun", "simctl", "spawn", udid, "defaults", "export", name, "-"))

    keyboard = domain("group.solutions.pivi.dictus")
    system = domain("-g")
    return {"keyboard": digest_settings(keyboard),
            "languages": [str(system.get(k)) for k in ("AppleLanguages", "AppleLocale", "AppleKeyboards")]}


def digest_settings(values):
    """Without what a replay itself leaves behind, or the second replay on a simulator would
    never have the first one's key: WRITTEN_BY_THE_BENCH, and the stores it empties."""
    values = {k: v for k, v in values.items() if k not in WRITTEN_BY_THE_BENCH and v not in ({}, [])}
    return hashlib.sha256(json.dumps(values, sort_keys=True, default=repr).encode()).hexdigest()


def key_of(root, udid, corpus, runs, arguments):
    options = kept_options(arguments)
    return {
        "format": FORMAT,
        "commit": develop_commit(root),
        "sources and bench": digest_tree(*(os.path.join(root, s) for s in SOURCES)),
        "corpus": digest_tree(corpus),
        "runs": digest_tree(runs),
        "options": options,
        "simulator": simulator(udid),
        "xcode": text("xcodebuild", "-version"),
        "sdk": text("xcrun", "--sdk", "iphonesimulator", "--show-sdk-build-version"),
        "swift": text("xcrun", "swiftc", "--version"),
        "toolchain": [os.environ.get(k, "") for k in ("SDKROOT", "TOOLCHAINS", "CPATH", "LIBRARY_PATH")],
        "macos": text("sw_vers", "-buildVersion"),
    }


def name_of(key):
    return hashlib.sha256(json.dumps(key, sort_keys=True).encode()).hexdigest()


# MARK: - The kept files

def rows(path):
    """The rows of a tab-separated file. A run file opens with a `#` line that says how it was made."""
    with open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader((line for line in f if not line.startswith("#")),
                                   delimiter="\t", quoting=csv.QUOTE_NONE))


def expected_files(options):
    if "--pair" in options:
        return ["pair.tsv", "pair-cost.tsv"]
    return ["taps.tsv", "commits.tsv", "texts.tsv", "register.tsv"] + (
        ["adaptive.tsv", "adaptive-status.txt"] if "--adaptive" in options else [])


def check_complete(out, options, langs, runs, since):
    """NotKept unless `out` holds this replay's files, with every sentence of every run."""
    for name in expected_files(options):
        path = os.path.join(out, name)
        if not os.path.isfile(path) or os.path.getmtime(path) < since:
            raise NotKept(f"the replay did not write {name}")
    column, name = ("run", "pair.tsv") if "--pair" in options else ("lang", "texts.tsv")
    replayed = {}
    for row in rows(os.path.join(out, name)):
        replayed.setdefault(row[column], set()).add(row["sentence"])
    # Asked as `en:qwerty` and `en`, a pair's runs are written `en@qwerty` and `en@azerty`.
    asked = [lang.split(":")[0] for lang in langs.split(",")]
    for lang in asked:
        sentences = {row["sentence"] for row in rows(os.path.join(runs, f"{lang}.tsv"))}
        written = [found for run, found in replayed.items() if run.split("@")[0] == lang]
        if not sentences or len(written) != asked.count(lang) or any(found != sentences for found in written):
            raise NotKept(f"the replay of {lang} is not complete")


def without_times(path):
    """The text of a result file, its time columns emptied."""
    with open(path, encoding="utf-8", newline="") as f:
        content = f.read()
    times = TIMES.get(os.path.basename(path))
    if not times:
        return content
    lines = content.split("\n")
    blank = [i for i, column in enumerate(lines[0].split("\t")) if column in times]
    for n, line in enumerate(lines[1:], 1):
        if line:
            cells = line.split("\t")
            for i in blank:
                cells[i] = ""
            lines[n] = "\t".join(cells)
    return "\n".join(lines)


def digest_files(files):
    return hashlib.sha256(json.dumps(files, sort_keys=True).encode()).hexdigest()


def read_result(path, key):
    """The kept result if it is whole and made for this key, or None."""
    try:
        with open(path, encoding="utf-8") as f:
            result = json.load(f)
        whole = (result["key"] == key and sorted(result["files"]) == sorted(expected_files(key["options"]))
                 and digest_files(result["files"]) == result["digest"])
        return result if whole else None
    except (OSError, ValueError, KeyError, TypeError):
        return None


def restore(key, out):
    """Writes the kept files into `out` and returns the date they were made, or None."""
    path = os.path.join(cache_dir(), name_of(key) + ".json")
    result = read_result(path, key)
    if not result:
        return None
    for name, content in result["files"].items():
        with open(os.path.join(out, name), "w", encoding="utf-8", newline="") as f:
            f.write(content)
    try:
        os.utime(path)
    except OSError:  # another run dropped it meanwhile: it was read whole
        pass
    return result["date"]


def keep(key, out):
    """Keeps `out` under the key. Returns whether the kept result it replaces said otherwise."""
    cache = cache_dir()
    os.makedirs(cache, mode=0o700, exist_ok=True)
    name = name_of(key) + ".json"
    path = own_path(cache, name)
    before = read_result(path, key)
    files = {n: without_times(os.path.join(out, n)) for n in expected_files(key["options"])}
    draft = f"{name}.draft-{os.getpid()}"
    try:
        with open(own_path(cache, draft), "w", encoding="utf-8") as f:
            json.dump({"key": key, "date": datetime.datetime.now().strftime("%Y-%m-%d %H:%M"),
                       "digest": digest_files(files), "files": files}, f, sort_keys=True)
        os.replace(own_path(cache, draft), path)
    except OSError:
        remove_own(cache, draft)
        raise
    prune(cache, name)
    return bool(before) and before["files"] != files


def prune(cache, newest):
    """Drops the results used longest ago, past MAX_ENTRIES or MAX_BYTES, and day-old drafts."""
    results = []
    for name in os.listdir(cache):
        try:
            seen = os.lstat(os.path.join(cache, name))
        except OSError:  # another run dropped it meanwhile
            continue
        if re.fullmatch(DRAFT, name) and seen.st_mtime < time.time() - 86400:
            remove_own(cache, name)
        elif re.fullmatch(RESULT, name):
            results.append((name == newest, seen.st_mtime, seen.st_size, name))
    total = 0
    for count, (_, _, size, name) in enumerate(sorted(results, reverse=True), 1):
        total += size
        if name != newest and (count > MAX_ENTRIES or total > MAX_BYTES):
            remove_own(cache, name)


# MARK: - Commands

def begin(args):
    remove_own(args.out, STATE)
    # Here only: by the time of finish, run.sh has set its own for the replay.
    for name in sorted(os.environ):
        if name.startswith(("KB_", "BENCH_", "SIMCTL_CHILD_")):
            raise NotKept(f"{name} is set")
    key = key_of(args.root, args.udid, args.corpus, args.runs, args.arguments)
    if "--fresh" not in args.arguments:
        date = restore(key, args.out)
        if date:
            return f"kept develop, kept result {name_of(key)[:12]} of {date}, times not kept"
    with open(own_path(args.out, STATE), "w", encoding="utf-8") as f:
        json.dump({"key": key, "since": time.time()}, f)
    return "replay develop, replayed now"


def finish(args):
    with open(own_path(args.out, STATE), encoding="utf-8") as f:
        started = json.load(f)
    remove_own(args.out, STATE)
    # The same key as before the build: nothing the replay read changed while it ran.
    key = key_of(args.root, args.udid, args.corpus, args.runs, args.arguments)
    if key != started["key"]:
        changed = [k for k in key if key[k] != started["key"].get(k)]
        raise NotKept(f"changed during the replay: {', '.join(changed)}")
    check_complete(args.out, key["options"], args.langs, args.runs, started["since"] - 1)
    if keep(key, args.out):
        print(f"WARNING: this replay differs from the result kept as {name_of(key)[:12]}, which it replaces: "
              "the bench did not repeat itself", file=sys.stderr)
    return f"develop, replayed now, kept as {name_of(key)[:12]}"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["begin", "finish"])
    parser.add_argument("--root", required=True)
    parser.add_argument("--udid", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--corpus", required=True)
    parser.add_argument("--runs", required=True)
    parser.add_argument("--langs", required=True)
    split = sys.argv.index("--")
    args = parser.parse_args(sys.argv[1:split])
    args.arguments = sys.argv[split + 1:]
    try:
        print(begin(args) if args.command == "begin" else finish(args))
    except Refused as reason:
        sys.exit(f"baseline_cache.py: nothing deleted, stopped: {reason}")
    except (NotKept, OSError, ValueError, LookupError, subprocess.CalledProcessError) as reason:
        # Never in the way of a replay: without a sure key, the bench runs as it always did.
        print(f"off {reason}" if args.command == "begin" else f"develop, replayed now, not kept: {reason}")


if __name__ == "__main__":
    main()
