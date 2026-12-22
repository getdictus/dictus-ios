#!/usr/bin/env python3
"""queue.py: this study's captures, last on the Mac. One simulator at a time, deleted before the
next; starts only after 45 s with no build and no other simulator, and gives way (kills its run,
deletes its simulator, retries later) as soon as one appears."""
import os, re, signal, subprocess, time
S = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
JOBS = [("ipad9-band", None, None), ("pro129", "iPad-Pro--12-9-inch---4th-generation-", "iOS-27-2"),
        ("air3", "iPad-Air--3rd-generation-", "iOS-26-5"), ("mini5", "iPad-mini--5th-generation-", "iOS-26-5"),
        ("pro13", "iPad-Pro-13-inch-M5-12GB", "iOS-27-2"), ("air11", "iPad-Air-11-inch-M4", "iOS-27-2"),
        ("pro11", "iPad-Pro-11-inch-4th-generation-8GB", "iOS-27-2")]
def out(*a): return subprocess.run(a, capture_output=True, text=True).stdout
def mine(): return re.findall(r"docs/1338-ipad-keyboard-audit \(([0-9A-F-]{36})\)", out("xcrun", "simctl", "list", "devices"))
def busy():
    own = mine()
    for l in out("ps", "axo", "pid=,command=").splitlines():
        pid, cmd = l.split(None, 1)
        if int(pid) == os.getpid() or S in cmd: continue
        if re.search(r"xcodebuild|swift-build|swift-test|\bcargo\b|\btauri\b|launchd_sim", cmd) and not any(u in cmd for u in own):
            return cmd[:90]
def log(*a): print(time.strftime("%H:%M:%S"), *a, flush=True)
def clean():
    for u in mine():
        subprocess.run(["xcrun", "simctl", "shutdown", u], capture_output=True)
        subprocess.run(["xcrun", "simctl", "delete", u], capture_output=True); log("deleted", u)
jobs = [(j, 0) for j in JOBS]; quiet = 0
while jobs:
    b = busy(); quiet = 0 if b else quiet + 1
    if quiet < 9: time.sleep(5); continue
    if int(out("df", "-g", "/System/Volumes/Data").splitlines()[1].split()[3]) < 10: log("disk low"); time.sleep(60); continue
    (slug, dev, rt), n = jobs.pop(0); log("start", slug)
    cmd = f"zsh {S}/tools/band.sh" if slug.endswith("-band") else f"zsh {S}/tools/start.sh {slug} {dev} {rt} && python3 {S}/tools/cap.py {slug}"
    p = subprocess.Popen(cmd, shell=True, start_new_session=True, stdout=open(f"{S}/run/{slug}.log", "w"), stderr=subprocess.STDOUT)
    gave = None
    while p.poll() is None:
        time.sleep(3); gave = busy()
        if gave: os.killpg(p.pid, signal.SIGTERM); p.wait(); break
    clean(); quiet = 0
    if gave: log("gave way to:", gave); jobs.append(((slug, dev, rt), n))
    elif p.returncode or "timeout" in open(f"{S}/run/{slug}.log").read():
        log("failed", slug)
        if n < 1: jobs.append(((slug, dev, rt), n + 1))
    else: log("ok", slug)
log("queue done")
