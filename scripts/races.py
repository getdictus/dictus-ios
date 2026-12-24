"""races.py <curate_en_dictionary.py> <empty dir>: the script on small fake shards, with a fake curl.
1. early failure: 25 shards of 2 s each, the second one fails at once.
2. two runs started together in one work directory, 8 rounds, while a reader hashes each cache file as it appears.
3. the same for the SCOWL archive, downloaded slowly.
4. publishing fails (os.replace raises): no temporary file may stay."""
import gzip, hashlib, importlib.util, io, os, stat, subprocess, sys, tarfile, time
SCRIPT, ROOT = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
sha = lambda b: hashlib.sha256(b).hexdigest()
src = open(SCRIPT).read()
CURL = '''#!/usr/bin/env python3
import os, sys, time
D = os.environ["FAKE"]; mode = os.environ["MODE"]; url = [a for a in sys.argv if "://" in a][0]
out = open(sys.argv[sys.argv.index("-o") + 1], "wb", 0) if "-o" in sys.argv else sys.stdout.buffer
name = "/".join(url.split("/")[-2:]) if "scowl" not in url else "scowl"
open(D + "/started", "a").write(f"{os.getpid()} {name}\\n")
if mode == "early":
    if name == "eng/1-00001-of-00024.gz": sys.exit(22)
data = open(D + "/" + name.replace("/", "-"), "rb").read()
if mode in ("slow", "early"):  # early: about 2 s
    for i in range(0, len(data), len(data) // 10 + 1): out.write(data[i:i + len(data) // 10 + 1]); out.flush(); time.sleep(.05 if mode == "slow" else .2)
elif mode == "pair":
    open(f"{D}/ready-{name.replace('/', '-')}-{os.getpid()}", "w").close(); t = time.time()  # both runs publish together
    while sum(f.startswith("ready-" + name.replace("/", "-")) for f in os.listdir(D)) < 2 and time.time() - t < 2: time.sleep(.002)
    out.write(data)
else: out.write(data)
'''
CUT = "    sure, known = scowl(work)\n    words"
def setup(case, data, scowl=b"x", main="book_shares"):
    T = f"{ROOT}/{case}"; os.makedirs(T + "/scripts"); os.makedirs(T + "/bin"); os.makedirs(T + "/tools/misspellings"); os.makedirs(T + "/fake")
    open(T + "/bin/curl", "w").write(CURL); os.chmod(T + "/bin/curl", 0o755)
    call = "book_shares(work)" if main == "book_shares" else "scowl(work)"
    open(T + "/scripts/curate_en_dictionary.py", "w").write(src[:src.index(CUT)] + f"    print('ok', len({call}))\n\n\n" + src[src.index("if __name__"):])
    names = [f"eng/1-{i:05d}-of-00024.gz" for i in range(24)] + ["eng-fiction/1-00000-of-00001.gz"]
    for n in names: open(T + "/fake/" + n.replace("/", "-"), "wb").write(data)
    open(T + "/fake/scowl", "wb").write(scowl)
    open(T + "/scripts/en_dictionary_inputs.sha256", "w").write("".join(f"{sha(data)}  {n}\n" for n in names) + f"{sha(scowl)}  scowl-2020.12.07.tar.gz\n")
    open(T + "/tools/misspellings/removed-en.tsv", "w").write("misspelling\ttarget\n")
    return T
def start(T, work, mode, workers="5"):
    env = dict(os.environ, PATH=T + "/bin:" + os.environ["PATH"], FAKE=T + "/fake", MODE=mode, WORKERS=workers, PYTHONDONTWRITEBYTECODE="1")
    return subprocess.Popen([sys.executable, T + "/scripts/curate_en_dictionary.py", work], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
last = lambda s: (s.strip().splitlines() or [""])[-1].replace(ROOT, "")[:170]
bad = []
def verdict(name, ok): print(("PASS " if ok else "FAIL ") + name); ok or bad.append(name)

small = gzip.compress(b"hello\t2005,3,1\n" * 100)
T = setup("early", small); t = time.time(); p = start(T, T + "/work", "early"); out = p.communicate(timeout=100)[0]; took = time.time() - t
time.sleep(.3); pids = [l.split()[0] for l in open(T + "/fake/started")]; alive = [q for q in pids if subprocess.run(["ps", "-p", q], capture_output=True).returncode == 0]
print(f"early failure: exit {p.returncode} in {took:.1f} s, {len(pids)} of 25 downloads started, {len(alive)} still running; {last(out)}")
verdict("stops at the first failure", p.returncode == 1 and took < 2 and len(pids) <= 10 and not alive)
verdict("leaves no temporary file", not [f for f in os.listdir(T + "/work") if f.endswith(".part")])
kept = 0
T = setup("resume", small); p = start(T, T + "/work", "early", "1"); p.communicate(); kept = set(os.listdir(T + "/work")); n0 = len(open(T + "/fake/started").readlines())
p = start(T, T + "/work", "ok"); out = p.communicate()[0]; n1 = len(open(T + "/fake/started").readlines()) - n0
print(f"rerun: kept {len(kept)} finished shard(s), downloaded {n1}; {last(out)}"); verdict("keeps the finished shards", len(kept) >= 1 and n1 == 25 - len(kept) and p.returncode == 0)

words = ["".join(chr(97 + i // 26 ** k % 26) for k in range(4)) for i in range(120000)]
big = gzip.compress("".join(f"{w}\t2005,{i + 1},1\n" for i, w in enumerate(words)).encode(), 1)
want = "".join(f"{w}\t{i + 1}\n" for i, w in enumerate(words)).encode()
torn = failed = final_bad = parts = 0
for r in range(8):
    T = setup(f"pair{r}", big); W = T + "/work"; ps = [start(T, W, "pair", "4") for _ in "ab"]; seen = {}
    while any(p.poll() is None for p in ps):
        for f in os.listdir(W) if os.path.isdir(W) else []:
            if f.endswith(".tsv") and seen.get(f, 0) < 3:
                seen[f] = seen.get(f, 0) + 1; torn += open(f"{W}/{f}", "rb").read() != want
    outs = [p.communicate()[0] for p in ps]; failed += sum(p.returncode != 0 for p in ps)
    if failed and any(p.returncode for p in ps): err = last(next(o for o, p in zip(outs, ps) if p.returncode))
    final_bad += sum(open(f"{W}/{f}", "rb").read() != want for f in os.listdir(W) if f.endswith(".tsv")); parts += sum(f.endswith(".part") for f in os.listdir(W))
print(f"two runs, 8 rounds: {failed} of 16 runs failed, {torn} damaged reads, {final_bad} damaged files at the end, {parts} temporary files left" + (f"; {err}" if failed else ""))
verdict("two runs never damage the shard cache", not (failed or torn or final_bad or parts))

b = io.BytesIO()
with tarfile.open(fileobj=b, mode="w:gz") as a:
    d = b"hello\nworld\n"; i = tarfile.TarInfo("scowl/final/english-words.10"); i.size = len(d); a.addfile(i, io.BytesIO(d))
failed = 0
for r in range(4):
    T = setup(f"scowl{r}", small, b.getvalue(), "scowl"); ps = [start(T, T + "/work", "slow")]; time.sleep(.35); ps.append(start(T, T + "/work", "slow"))
    outs = [p.communicate()[0] for p in ps]; failed += sum(p.returncode != 0 for p in ps); err = [last(o) for o, p in zip(outs, ps) if p.returncode][:1] or [""]
    ok_file = os.path.exists(T + "/work/scowl-2020.12.07.tar.gz") and open(T + "/work/scowl-2020.12.07.tar.gz", "rb").read() == b.getvalue(); failed += not ok_file
print(f"two runs, SCOWL archive, 4 rounds: {failed} problems {err[0]}"); verdict("two runs never damage the SCOWL archive", not failed)

T = setup("publish", small); os.environ.update(PATH=T + "/bin:" + os.environ["PATH"], FAKE=T + "/fake", MODE="ok"); sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("curate", T + "/scripts/curate_en_dictionary.py"); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
os.makedirs(T + "/work"); real = os.replace
def refuse(*a): raise OSError("refused")
os.replace = refuse
try: m.count_shard((T + "/work", "eng", "1-00000-of-00024.gz")); r = "no error"
except OSError as e: r = str(e)
os.replace = real; print(f"publishing refused: {r}, left behind: {os.listdir(T + '/work')}"); verdict("a failed publication leaves nothing", r == "refused" and not os.listdir(T + "/work"))
print("RED: " + ", ".join(bad) if bad else "GREEN"); sys.exit(bool(bad))
