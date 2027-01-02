#!/usr/bin/env python3
"""
Builds the English word list, DictusKeyboard/Resources/en_frequency.json: 40,000 words
as {word: count}, a higher count for a commoner word.

Sources and licences (each one allows commercial use and redistribution):
- Counts: Google Books Ngram Viewer, version 3 (2020-02-17), 1-grams of the "English"
  and "English Fiction" corpora. "This compilation is licensed under a Creative Commons
  Attribution 3.0 Unported License."
  https://storage.googleapis.com/books/ngrams/books/datasetsv3.html
- Which tokens are words: SCOWL 2020.12.07 by Kevin Atkinson, sizes up to 70. "Permission
  to use, copy, modify, distribute and sell these word lists, the associated scripts, the
  output created from the scripts, and its documentation for any purpose is hereby granted
  without fee", its notice kept. Those sizes also hold WordNet, VarCon and Ispell material:
  the release's whole Copyright file ships with the app (DictusApp/Licenses/
  SCOWL-Copyright.txt). Sizes 80 and 95 are never read: they add UKACD, whose own document
  must be included verbatim, and ENABLE, whose words may not be restricted.
  http://wordlist.aspell.net/scowl_v1-readme/
- Chat and tech words the books lack: scripts/en_extra_words.tsv, written by the developers
  of Hex (github.com/anomalyco/hex, ios/scripts/en-extra-words.tsv), MIT, Copyright (c)
  2026 Christopher Langton.

It replaces Peter Norvig's count_1w.txt, whose data comes from Google's Web 1T corpus
(LDC2006T13): its agreement (1.2) forbids redistribution and commercial use (#1147).

The approach, books' counts filtered by SCOWL plus Hex's extra words, is Hex's
(ios/scripts/build-typing-model.py). What the keyboard's trie needs on top of it:
- Both corpora weigh the same. Fiction holds the dialogue ("okay", "yeah", "mom") that
  the general corpus, much of it academic, has little of.
- The endings of contractions. The books split "they've" into "they" and "'ve"; the engine
  looks up what follows an apostrophe as a word ("ve"), so each ending's count goes to its
  letters (CLITICS). They count the "n't" of "don't" as "not", twice as common in fiction
  as elsewhere, so "t" takes the count of "not".
- The contractions the keyboard writes from their bare letters ("thats", "dont": the table
  in English.swift), however rare in books. With French on too, a word only the English
  list knows is kept at a sentence's start; unknown, "thats" there became "chats".
- Every one- and two-letter token. To the keyboard a two-letter slip ("jn" for "in") is a
  known word that the spatial decoder corrects on its larger margin. Unknown, it would go
  to Apple's dictionary, which knows most of them as an abbreviation and keeps them.
- Three-letter names and acronyms only when the books use them often (COMMON_RANK).
- Flattened counts (FLATTEN). Books are steeper than typed text: rare words are rarer
  under "the" than on the web, and the autocorrect and bilingual thresholds, in nats
  below the top word, were tuned on web counts. 0.75 is the value that did best on
  tools/keyboard-bench among 0.70 to 0.82: more loses English fixes, less loses French ones.
- The top word at 2^32 - 1, the most the trie's header holds, so the scale the trie stores
  and the one the keyboard reads back are the same (EnglishPairRanking.nat).

Nothing is stored but the counts: about 13 GB of shards are streamed, hashed against
scripts/en_dictionary_inputs.sha256 and dropped. Deterministic for the same inputs. The
per-shard counts are cached in <workdir>, outside the repository, so a rerun resumes. A
cached count is named after its shard's expected hash and COUNT_FORMAT, and written only
once the download is verified.

    python3 scripts/curate_en_dictionary.py <workdir>
    python3 tools/dict_builder.py DictusKeyboard/Resources/en_frequency.json \\
        DictusKeyboard/Resources/en_spellcheck.dict

The misspellings of tools/misspellings/removed-en.tsv (#995) are left out here. Run
tools/misspellings/prune_misspellings.py on the output to look for new ones.
"""
import collections
import contextlib
import csv
import hashlib
import json
import math
import multiprocessing
import os
import re
import select
import subprocess
import sys
import tarfile
import tempfile
import threading
import unicodedata
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUTPUT = os.path.join(HERE, "..", "DictusKeyboard", "Resources", "en_frequency.json")
REMOVED = os.path.join(HERE, "..", "tools", "misspellings", "removed-en.tsv")
ENGLISH = os.path.join(HERE, "..", "DictusCore", "Sources", "DictusCore", "Languages", "English.swift")
INPUTS = os.path.join(HERE, "en_dictionary_inputs.sha256")
EXTRA_WORDS = os.path.join(HERE, "en_extra_words.tsv")

BOOKS = "https://storage.googleapis.com/books/ngrams/books/20200217"
SCOWL = "https://downloads.sourceforge.net/project/wordlist/SCOWL/2020.12.07/scowl-2020.12.07.tar.gz"
CORPORA = {"eng": 24, "eng-fiction": 1}  # corpus: 1-gram shards
# Gives up after 30 s without a connection, or a minute below 1 KB/s: a shard, hundreds of
# megabytes, would take days at that speed. A shorter silence or a slow line is left alone.
CURL = ["curl", "-sSfL", "--connect-timeout", "30", "--speed-limit", "1000", "--speed-time", "60"]

WORDS = 40_000
FIRST_YEAR = b"2000"      # to 2019, the corpus's last year
TOP_COUNT = 2**32 - 1
FLATTEN = 0.75            # count ** FLATTEN
COMMON_RANK = 30_000
MAX_SIZE = 70             # SCOWL's "large"; above it, lists whose notices we can't carry
COUNT_FORMAT = 1          # raise when FIRST_YEAR, WORD, CLITICS or the counting changes
TIER_COST = {"1": 10.0, "2": 12.0, "3": 13.5}  # Hex's: -ln P of an extra word

WORD = re.compile(rb"[a-z]+")
CLITICS = {b"'s": b"s", b"'re": b"re", b"'ve": b"ve", b"'ll": b"ll", b"'m": b"m", b"'d": b"d"}


def shards():
    return [(corpus, f"1-{i:05d}-of-{n:05d}.gz") for corpus, n in CORPORA.items() for i in range(n)]


def expected_sha256():
    with open(INPUTS, encoding="utf-8") as f:
        return {name: digest for digest, name in (line.split() for line in f)}


class InputError(Exception):
    """A download that failed or is not the expected file. A plain exception, not SystemExit:
    a pool worker that exits never reports back, and the parent waits forever."""


def check(name, digest):
    expected = expected_sha256()[name]
    if digest != expected:
        raise InputError(f"{name}: SHA-256 {digest}, expected {expected}")


@contextlib.contextmanager
def published(path):
    """A file to write that becomes `path` once complete. Its name is unique, so two runs
    sharing the work directory never write to the same file; an error removes it."""
    folder, name = os.path.split(path)
    handle, part = tempfile.mkstemp(prefix=name + ".", suffix=".part", dir=folder)
    try:
        with os.fdopen(handle, "w+b") as f:
            yield f
        os.replace(part, path)
    except BaseException:
        os.remove(part)
        raise


stopped = threading.Event()  # in a pool worker, the event book_shares shares with all of them


def share_stopped(event):
    global stopped
    stopped = event


@contextlib.contextmanager
def downloading(url):
    """curl's process, killed on an error: it may be waiting for a server that sends nothing."""
    with subprocess.Popen([*CURL, url], stdout=subprocess.PIPE, bufsize=0) as curl:
        try:
            yield curl
        except BaseException:
            curl.kill()
            raise


def chunks(pipe, shard):
    """What arrives in the pipe, looking at `stopped` twice a second even if nothing does."""
    while True:
        if stopped.is_set():
            raise InputError(f"{shard}: stopped")
        if select.select([pipe], [], [], 0.5)[0]:
            chunk = pipe.read(1 << 20)
            if not chunk:
                return
            yield chunk


def count_shard(job):
    """Streams one shard and caches its words' counts since FIRST_YEAR: (corpus, cache file)."""
    work, corpus, name = job
    shard = f"{corpus}/{name}"
    out = os.path.join(work, f"{corpus}-{name}.v{COUNT_FORMAT}-{expected_sha256()[shard][:16]}.tsv")
    if os.path.exists(out):
        return corpus, out
    if stopped.is_set():
        raise InputError(f"{shard}: stopped")
    digest, gzip, counts, tail = hashlib.sha256(), zlib.decompressobj(31), collections.Counter(), b""
    try:
        with downloading(f"{BOOKS}/{shard}") as curl:
            for chunk in chunks(curl.stdout, shard):
                digest.update(chunk)
                lines = (tail + gzip.decompress(chunk)).split(b"\n")
                tail = lines.pop()
                for line in lines:
                    token, _, years = line.partition(b"\t")
                    token = token.lower()
                    word = CLITICS.get(token) or (token if WORD.fullmatch(token) else None)
                    if word is None:
                        continue
                    # Each field is "year,uses,books".
                    counts[word] += sum(int(f.split(b",")[1]) for f in years.split(b"\t") if f[:4] >= FIRST_YEAR)
    except (zlib.error, ValueError, IndexError) as error:
        raise InputError(f"{shard}: unreadable data ({error})") from None
    if curl.returncode != 0 or not gzip.eof:
        raise InputError(f"{shard}: incomplete download (curl exit {curl.returncode})")
    check(shard, digest.hexdigest())
    with published(out) as f:
        for word, count in counts.items():
            if count:
                f.write(b"%s\t%d\n" % (word, count))
    print(f"[INFO] {shard}: {len(counts)} words", flush=True)
    return corpus, out


def book_shares(work):
    """Each token's share of the text, both corpora weighing the same."""
    jobs = [(work, corpus, name) for corpus, name in shards()]
    stop = multiprocessing.Event()
    with multiprocessing.Pool(int(os.environ.get("WORKERS", "5")), share_stopped, (stop,)) as pool:
        try:
            # As they finish, so the first failure is raised at once.
            caches = list(pool.imap_unordered(count_shard, jobs))
        except Exception:
            # Not terminate(): a worker killed while it writes leaves its temporary file.
            stop.set()
            pool.close()
            pool.join()
            raise
    counts = {corpus: collections.Counter() for corpus in CORPORA}
    for corpus, path in caches:
        with open(path, encoding="ascii") as f:
            for line in f:
                word, count = line.split("\t")
                counts[corpus][word] += int(count)
    shares = collections.Counter()
    for corpus in CORPORA:
        total = sum(counts[corpus].values())
        for word, count in counts[corpus].items():
            shares[word] += count / total / len(CORPORA)
    shares["t"] = max(shares["t"], shares["not"])  # the books' "n't"
    return shares


def plain(word):
    """Lowercase, without accents: "Café" is typed "cafe" on an English keyboard."""
    return "".join(c for c in unicodedata.normalize("NFD", word.lower()) if not unicodedata.combining(c))


def scowl(work):
    """SCOWL's words up to MAX_SIZE, lowercase, no accents: the ones sure to be words, and all of them."""
    name = os.path.basename(SCOWL)
    path = os.path.join(work, name)
    if not os.path.exists(path):
        with published(path) as f:
            if subprocess.run([*CURL, SCOWL], stdout=f).returncode != 0:
                raise InputError(f"{name}: download failed")
            f.seek(0)
            check(name, hashlib.sha256(f.read()).hexdigest())
    sure, known = set(), set()
    # One open file for the check and the reading: another run may replace the one at `path`.
    with open(path, "rb") as f:
        try:
            check(name, hashlib.sha256(f.read()).hexdigest())
        except InputError:
            with contextlib.suppress(FileNotFoundError):  # another run may have removed it
                os.remove(path)  # so that a rerun downloads it again
            raise
        f.seek(0)
        archive = tarfile.open(fileobj=f)
        for member in archive.getmembers():
            size = member.name.rpartition(".")[2]
            if "/final/" not in member.name or not size.isdigit() or int(size) > MAX_SIZE:
                continue
            for word in archive.extractfile(member).read().decode("latin-1").split():
                known.add(plain(word))
                # A name or an acronym of three letters is too close to ordinary words.
                if word == word.lower() or len(word) >= 4:
                    sure.add(plain(word))
    return sure, known


def extra_words():
    with open(EXTRA_WORDS, encoding="utf-8") as f:
        rows = [line.split() for line in f if line.strip() and not line.startswith("#")]
    return {word: math.exp(-TIER_COST[tier]) for word, tier in rows if word.isalpha()}


def bare_contractions():
    """The keys of the keyboard's contraction table: "thats" in `"thats": "that's"`."""
    with open(ENGLISH, encoding="utf-8") as f:
        words = re.findall(r"""^ +"([a-z]+)": "([a-z]+'[a-z]+)",?$""", f.read(), re.MULTILINE)
    if not words:
        raise InputError(f"no contraction found in {os.path.basename(ENGLISH)}")
    return {bare for bare, contraction in words if contraction.replace("'", "") == bare}


def word_list(shares, sure, known, extra, contractions, misspellings):
    ranked = sorted((w for w in shares if w not in misspellings and (len(w) <= 2 or w in known)),
                    key=lambda w: (-shares[w], w))
    kept = {w: shares[w] for rank, w in enumerate(ranked) if len(w) <= 2 or w in sure or rank < COMMON_RANK}
    for word, share in extra.items():
        kept[word] = max(kept.get(word, 0), shares[word], share)
    for word in contractions:
        kept.setdefault(word, shares[word])
    order = sorted(kept, key=lambda w: (-kept[w], w))
    always = {w for w in order if len(w) <= 2} | contractions
    chosen = always | set([w for w in order if w not in always][:WORDS - len(always)])
    top = kept[order[0]]
    return {w: max(1, round(TOP_COUNT * (kept[w] / top) ** FLATTEN)) for w in order if w in chosen}


def main(work):
    os.makedirs(work, exist_ok=True)
    with open(REMOVED, encoding="utf-8", newline="") as f:
        misspellings = {row["misspelling"] for row in csv.DictReader(f, delimiter="\t")}
    sure, known = scowl(work)
    words = word_list(book_shares(work), sure, known, extra_words(), bare_contractions(), misspellings)
    with open(OUTPUT, "w", encoding="utf-8") as f:
        json.dump(words, f, separators=(",", ":"))
    print(f"[DONE] {len(words)} words in {os.path.abspath(OUTPUT)}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    try:
        main(sys.argv[1])
    except InputError as error:
        raise SystemExit(f"[ERROR] {error}. Run again: the verified shards are kept.")
