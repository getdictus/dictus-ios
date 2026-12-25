"""Helpers: one simulator with Dictus as its keyboard. The caller holds the lock."""
import glob, json, os, plistlib, sqlite3, subprocess, time
S = os.path.dirname(os.path.abspath(__file__))
KB, APP = "com.pivi.dictus.keyboard", "com.pivi.dictus"
def sh(*a, t=180): return subprocess.run(a, capture_output=True, text=True, timeout=t)
def sim(*a, **k): return sh("xcrun", "simctl", *a, **k)
class Sim:
    hostid = "study.kbprobe"
    def __init__(s, name, devtype=None, udid=None, runtime="iOS-27-2", locale="fr_FR"):
        P = "com.apple.CoreSimulator."
        s.name = name; s.locale = locale
        s.u = udid or sim("create", name, P + "SimDeviceType." + devtype, P + "SimRuntime." + runtime).stdout.strip()
        s.d = os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{s.u}/data")
        print("udid", s.u, flush=True)
    def axe(s, *a, t=60): return sh("axe", *a, "--udid", s.u, t=t)
    def boot(s): print(sim("bootstatus", s.u, "-b", t=600).stdout[-60:].strip(), flush=True)
    def install(s, app): r = sim("install", s.u, app, t=300); print("install", r.returncode, r.stderr[-200:], flush=True)
    def setup(s, app):
        s.boot(); sh("simslim", "on", s.u, "--keep", "com.apple.remindd", t=300)
        s.install(app); s.install(f"{S}/work/bin/KbProbe.app")
        c = sqlite3.connect(f"{s.d}/Library/TCC/TCC.db", timeout=20)
        c.execute("INSERT OR REPLACE INTO access(service,client,client_type,auth_value,auth_reason,auth_version,flags) VALUES('kTCCServiceKeyboardNetwork',?,0,2,2,1,0)", (APP,)); c.commit(); c.close()
        sim("shutdown", s.u)
        g = f"{s.d}/Library/Preferences/.GlobalPreferences.plist"
        d = plistlib.load(open(g, "rb")) if os.path.exists(g) else {}
        d.update(AppleKeyboards=["fr_FR@sw=AZERTY-French;hw=Automatic", "emoji@sw=Emoji", KB], AppleKeyboardsExpanded=1, AppleLanguages=[s.locale[:2]], AppleLocale=s.locale)
        plistlib.dump(d, open(g, "wb"), fmt=plistlib.FMT_BINARY); s.boot()
        s.group = sim("get_app_container", s.u, APP, "group.solutions.pivi.dictus").stdout.strip()
        sim("spawn", s.u, "defaults", "write", f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist", "dictus.hasCompletedOnboarding", "-bool", "YES")
        sim("ui", s.u, "appearance", "light")
        sim("status_bar", s.u, "override", "--time", "09:41", "--batteryLevel", "100", "--batteryState", "charged")
    def ax(s):
        r = s.axe("describe-ui"); out = []
        def walk(n):
            for x in n if isinstance(n, list) else [n]:
                out.append((x.get("AXUniqueId") or "", x.get("AXLabel") or "", x.get("frame") or {}, x.get("AXValue") or "")); walk(x.get("children") or [])
        if r.stdout.strip():
            try: walk(json.loads(r.stdout))
            except ValueError: pass
        return out
    def find(s, what, wait=15):
        end = time.time() + wait
        while time.time() < end:
            for i, l, f, v in s.ax():
                if what in (i, l) and f.get("width", 0) > 0: return f
            time.sleep(.7)
    def text(s):
        for i, l, f, v in s.ax():
            if i == "probe.text": return v
    def tap(s, x, y): s.axe("tap", "-x", f"{x:.1f}", "-y", f"{y:.1f}", "--tap-style", "physical")
    def batch(s, *steps):
        a = [z for st in steps for z in ("--step", st)]; r = s.axe("batch", *a); return r.returncode, r.stderr[-200:]
    def shot(s, path): os.makedirs(os.path.dirname(path), exist_ok=True); sim("io", s.u, "screenshot", path)
    def apple(s):
        return next((q[2] for q in s.ax() if q[1] in ("Next keyboard", "Clavier suivant") and q[2].get("width", 0) > 0), None)
    def isapple(s):
        # KbProbe prints the active keyboard; iOS 26.5 shows a « Dictate » label beside Dictus on iPhone.
        labels = [q[1] for q in s.ax()]
        return not any(f"mode={KB}" in l for l in labels) and any(l in ("Dicter", "Dictate") for l in labels)
    def host(s, *args):
        for _ in range(3):
            sim("terminate", s.u, s.hostid); r = sim("launch", s.u, s.hostid, *args); time.sleep(4)
            if r.returncode == 0 and s.find("inputView", 6): break
        for _ in range(3):
            if not s.isapple() and (s.find("inputView", 2) or {}).get("height", 0) > 200: time.sleep(1); return True
            f = s.find("Continuer", .5)
            if f: s.tap(f["x"] + f["width"]/2, f["y"] + f["height"]/2); time.sleep(1)
            f = s.apple()
            if not f: time.sleep(1); continue
            x, y = f["x"] + f["width"]/2, f["y"] + f["height"]/2
            s.batch(f"touch -x {x} -y {y} --down", "sleep 1.8", f"touch -x {x} -y {y} --up")
            m = next((q for q in s.ax() if q[1].startswith("Dictus") and q[2].get("width", 0) > 0), None)
            if m: s.tap(m[2]["x"] + m[2]["width"]/2, m[2]["y"] + m[2]["height"]/2)
            else: print("no Dictus in menu", [q[1] for q in s.ax() if q[1]][-12:])
            time.sleep(3)
        return False
    def log(s, pat="", n=20):
        f = next(iter(glob.glob(s.group + "/**/dictus_debug.log", recursive=True)), None)
        if f: return [l for l in open(f, errors="replace").read().splitlines() if pat in l][-n:]
        return []
    def delete(s): sim("shutdown", s.u); print("deleted", sim("delete", s.u).returncode)
