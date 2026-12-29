"""stall.py <curate_en_dictionary.py> <empty dir> [cap seconds]: the script against a small local HTTP server.
Cases run side by side; a run still alive after the cap is killed and reported as blocked."""
import gzip, hashlib, http.server, io, os, re, signal, subprocess, sys, tarfile, threading, time
SCRIPT, ROOT = sys.argv[1], os.path.abspath(sys.argv[2]); CAP = float(sys.argv[3]) if len(sys.argv) > 3 else 100
sha = lambda b: hashlib.sha256(b).hexdigest()
src = open(SCRIPT).read()
small = gzip.compress(b"hello\t2005,3,1\n" * 100)
noise = os.urandom(150000).hex().encode()
trickled = gzip.compress(b"hello\t2005,3,1\n" + b"\n".join(b"X%d_%s\t2005,1,1" % (i, noise[i * 60:i * 60 + 60]) for i in range(5000)))
def archive(word):
    b = io.BytesIO()
    with tarfile.open(fileobj=b, mode="w:gz") as a:
        i = tarfile.TarInfo("scowl/final/english-words.10"); i.size = len(word); a.addfile(i, io.BytesIO(word))
    return b.getvalue()
GOOD, BAD = archive(b"good"), archive(b"evil")
hits = {}; lock = threading.Lock(); gate = threading.Event()
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def head(self, code, n): self.send_response(code); self.send_header("Content-Length", str(n)); self.end_headers(); self.wfile.flush()
    def do_GET(self):
        _, case, *rest = self.path.split("/"); f = rest[-1]
        with lock: k = (case, f); hits[k] = hits.get(k, 0) + 1; n = hits[k]
        try:
            if "scowl" in f:
                if case == "scowl-stall": self.head(200, len(GOOD)); self.wfile.write(GOOD[:20]); self.wfile.flush(); time.sleep(CAP + 5); return
                if case == "scowl-swap" and n == 2: gate.wait(20); self.head(200, len(BAD)); self.wfile.write(BAD); return
                self.head(200, len(GOOD)); self.wfile.write(GOOD); return
            if "00000-of" in f and case in ("fail+stall", "stall"): self.head(200, len(small)); self.wfile.write(small[:20]); self.wfile.flush(); time.sleep(CAP + 5); return
            if "00000-of" in f and case == "fail+silent": time.sleep(CAP + 5); return
            if "00001-of" in f and case.startswith("fail"): time.sleep(1); self.head(404, 0); return
            if "00000-of" in f and case == "slow":  # 2 KB/s with a silence of 25 s
                self.head(200, len(trickled))
                for i in range(0, len(trickled), 4096): self.wfile.write(trickled[i:i + 4096]); self.wfile.flush(); time.sleep(25 if i == 4096 * 5 else 2 if i < 4096 * 30 else 0)
                return
            self.head(200, len(small)); self.wfile.write(small)
        except (BrokenPipeError, ConnectionResetError): pass
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); server.daemon_threads = True
threading.Thread(target=server.serve_forever, daemon=True).start(); BASE = f"http://127.0.0.1:{server.server_port}"
CUT = "    sure, known = scowl(work)\n    words"
def tree(case, call, hook="", base=None):
    T = f"{ROOT}/{case}"
    for d in ("scripts", "tools/misspellings"): os.makedirs(f"{T}/{d}")
    s = src[:src.index(CUT)] + f"    print('RESULT', {call})\n\n\n" + hook + src[src.index("if __name__"):]
    s = re.sub(r'BOOKS = "[^"]+"', f'BOOKS = "{base or BASE}/{case}"', s); s = re.sub(r'SCOWL = "[^"]+/', f'SCOWL = "{base or BASE}/{case}/', s, count=1)
    s = s.replace('{"eng": 24, "eng-fiction": 1}', '{"eng": 4}'); open(f"{T}/scripts/curate_en_dictionary.py", "w").write(s)
    names = [f"eng/1-{i:05d}-of-00004.gz" for i in range(4)]
    open(f"{T}/scripts/en_dictionary_inputs.sha256", "w").write("".join(f"{sha(trickled if case == 'slow' and i == 0 else small)}  {n}\n" for i, n in enumerate(names)) + f"{sha(GOOD)}  scowl-2020.12.07.tar.gz\n")
    open(f"{T}/tools/misspellings/removed-en.tsv", "w").write("misspelling\ttarget\n"); return T
def start(T): return subprocess.Popen([sys.executable, T + "/scripts/curate_en_dictionary.py", T + "/work"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, start_new_session=True, env=dict(os.environ, WORKERS="4", PYTHONDONTWRITEBYTECODE="1"))
def finish(T, p, t):
    try: out = p.communicate(timeout=CAP)[0]; state = f"exit {p.returncode}"
    except subprocess.TimeoutExpired: state = "BLOCKED"; took = time.time() - t; os.killpg(p.pid, signal.SIGKILL); p.communicate(); return state, took, "", 0, []
    took = time.time() - t; time.sleep(.3)
    curls = [l for l in subprocess.run(["ps", "-axo", "command"], capture_output=True, text=True).stdout.splitlines() if l.startswith("curl ") and f"/{T.split(chr(47))[-1]}/" in l and (f":{server.server_port}/" in l or f":{hole.getsockname()[1]}/" in l)]
    return state, took, (out.strip().splitlines() or [""])[-1], len(curls), [f for f in os.listdir(T + "/work") if f.endswith(".part")]
rows = {}
def case(name, call, limit, ok, base=None):
    T = tree(name, call, base=base); t = time.time(); r = finish(T, start(T), t); state, took, line, curls, parts = r
    rows[name] = (state != "BLOCKED" and took < limit and ok(state, line) and not curls and not parts, f"{state} after {took:.1f} s, curl left {curls}, temporary files left {len(parts)}; {line[:120]}")
def swap():
    # The first run waits, just before tarfile opens, for the second run's archive to arrive (3 s at most).
    hook = "import time\nreal_open = tarfile.open\ndef late(*a, **k):\n    open(OPENING, 'w').close()\n    t = time.time()\n    while time.time() - t < 3 and hashlib.sha256(open(PATH, 'rb').read()).hexdigest() == GOOD: time.sleep(.01)\n    return real_open(*a, **k)\ntarfile.open = late\nreal_remove = os.remove\ndef slow_remove(p):  # the removal of a bad archive comes a little later\n    time.sleep(.5)\n    real_remove(p)\nos.remove = slow_remove\n\n\n"
    W = f"{ROOT}/scowl-swap"; path = W + "/work/scowl-2020.12.07.tar.gz"
    T = tree("scowl-swap", "sorted(scowl(work)[1])", hook.replace("OPENING", repr(W + "/opening")).replace("PATH", repr(path)).replace("== GOOD", f"== {sha(GOOD)!r}")); t = time.time()
    a = start(T)
    while not hits.get(("scowl-swap", "scowl-2020.12.07.tar.gz")): time.sleep(.001)
    b = start(T)  # B must find the cache empty: A's answer is held until B has asked too
    def release():
        while not os.path.exists(W + "/opening") and time.time() - t < 15: time.sleep(.005)
        gate.set()
    threading.Thread(target=release, daemon=True).start()
    ra, rb = finish(T, a, t), finish(T, b, t); cached = os.path.exists(path) and open(path, "rb").read() == GOOD
    rows["scowl-swap"] = (ra[2] == "RESULT ['good']" and rb[0] == "exit 1" and cached and not ra[4], f"first run: {ra[0]}, {ra[2][:90]}; second run: {rb[0]}, {rb[2][:60]}; requests {hits[('scowl-swap', 'scowl-2020.12.07.tar.gz')]}; good archive in the cache: {cached}")
    # An archive already bad in the cache.
    T = tree("scowl-badcache", "sorted(scowl(work)[1])"); os.makedirs(T + "/work"); open(T + "/work/scowl-2020.12.07.tar.gz", "wb").write(BAD)
    r1 = finish(T, start(T), time.time()); r2 = finish(T, start(T), time.time())
    rows["scowl-badcache"] = ("RESULT ['good']" == r2[2] and "evil" not in r1[2], f"first: {r1[0]}, {r1[2][:60]}; again: {r2[0]}, {r2[2]}")
err = lambda what: lambda s, l: s == "exit 1" and what in l
# B is held at its request, but A must not finish before B looks at the cache: A's first answer waits for the second request.
real_get = H.do_GET
def do_GET(self):
    if "/scowl-swap/" in self.path and not hits.get(("scowl-swap", "first")):
        hits[("scowl-swap", "first")] = 1; hits[("scowl-swap", "scowl-2020.12.07.tar.gz")] = 1; t = time.time()
        while hits[("scowl-swap", "scowl-2020.12.07.tar.gz")] < 2 and time.time() - t < 10: time.sleep(.005)
        self.head(200, len(GOOD)); self.wfile.write(GOOD); return
    real_get(self)
H.do_GET = do_GET
shares = "dict(book_shares(work))"
jobs = [("fail+stall", shares, 5, err("00001-of-00004.gz: incomplete download")), ("fail+silent", shares, 5, err("00001-of-00004.gz: incomplete download")),
        ("stall", shares, 80, err("curl exit 28")), ("scowl-stall", "scowl(work)", 80, err("download failed")), ("slow", shares, 999, lambda s, l: s == "exit 0" and "RESULT" in l)]
ts = [threading.Thread(target=case, args=j) for j in jobs] + [threading.Thread(target=swap)]
import socket
hole = socket.socket(); hole.bind(("127.0.0.1", 0)); hole.listen(16)  # connects, then never answers the TLS handshake
ts.append(threading.Thread(target=case, args=("no-tls-answer", shares, 40, err("curl exit 28"), f"https://127.0.0.1:{hole.getsockname()[1]}")))
[t.start() for t in ts]; [t.join() for t in ts]
for k, (ok, text) in rows.items(): print("PASS" if ok else "FAIL", k + ":", text.replace(ROOT, ""))
print("GREEN" if all(ok for ok, _ in rows.values()) else "RED: " + ", ".join(k for k, (ok, _) in rows.items() if not ok))
