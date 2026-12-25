"""#1387: Apple's keyboard on iPad, a letter held and lifted. No Dictus involved."""
import os, sys, subprocess, plistlib, json, shutil, time
B = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, B)
import simlib; from simlib import *
KBD = {"fr": "fr_FR@sw=AZERTY-French;hw=Automatic", "es": "es_ES@sw=QWERTY-Spanish;hw=Automatic", "de": "de_DE@sw=QWERTZ-German;hw=Automatic"}
D = f"{B}/m87"
def guard(start=False):
    free = shutil.disk_usage("/System/Volumes/Data").free / 1e9  # GB, as df -H
    if free < (30 if start else 25): sys.exit(f"STOP disk {free:.1f} GB")
    b = sh("pgrep", "-x", "xcodebuild|cargo|tauri").stdout.strip()
    if b: sys.exit(f"STOP build running: {b}")
class Pad(Sim):
    def lang(s, code):
        sim("shutdown", s.u); g = f"{s.d}/Library/Preferences/.GlobalPreferences.plist"
        d = plistlib.load(open(g, "rb")) if os.path.exists(g) else {}
        d.update(AppleKeyboards=[KBD[code]], AppleKeyboardsExpanded=1, AppleLanguages=["fr"], AppleLocale="fr_FR")
        plistlib.dump(d, open(g, "wb"), fmt=plistlib.FMT_BINARY); s.boot()
        sim("ui", s.u, "appearance", "light"); sim("status_bar", s.u, "override", "--time", "09:41", "--batteryLevel", "100", "--batteryState", "charged"); s.open()
    def open(s, tries=8):
        for n in range(tries):
            if n == 4: print("reboot, launch refused", flush=True); sim("shutdown", s.u); s.boot(); time.sleep(5)
            sim("terminate", s.u, s.hostid); r = sim("launch", s.u, s.hostid); time.sleep(4); s.read()
            if r.returncode: print("launch", r.returncode, r.stderr[-200:], flush=True); time.sleep(4)
            if "e" in s.keys: print("mode", s.mode, "keys", len(s.keys), flush=True); return
            c = next((q[2] for q in s.ax() if q[1] in ("Continuer", "Continue")), None)
            if c: s.tap(c["x"] + c["width"]/2, c["y"] + c["height"]/2); time.sleep(1)
        s.shot(f"{D}/caps/none.png"); sys.exit("no keyboard: " + str([q[1] for q in s.ax()][-30:]))
    def read(s):
        a = s.ax(); s.keys = {}; s.mode = next((q[1].split("mode=")[-1] for q in a if "mode=" in q[1]), "?"); s.screen = a[0][2]
        for i, l, f, v in a:
            if f.get("width", 0) > 0 and l and i != "probe.text" and f["y"] > 90 and l not in s.keys: s.keys[l] = (f["x"] + f["width"]/2, f["y"] + f["height"]/2, f["width"], f["height"])
    def k(s, *names): return next(s.keys[n] for n in names if n in s.keys)
    def clean(s, base="Bonjour tout le mon"):
        for _ in range(6):
            t = s.text() or ""
            if t == base: return
            if not t.startswith(base): break
            x = next((s.keys[n] for n in s.keys if n.lower() in ("supprimer", "effacer", "delete", "borrar", "eliminar", "suprimir", "löschen")), None)
            if not x: print("no delete key in", [n for n in s.keys if len(n) > 1], flush=True); break
            s.tap(x[0], x[1]); time.sleep(.4)
        sim("terminate", s.u, s.hostid); sim("launch", s.u, s.hostid); time.sleep(3.5)
    def bg(s, *a): return subprocess.Popen(["axe", *a, "--udid", s.u], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    def shift(s): x = s.k("majuscule", "Majuscule", "maj", "shift"); s.tap(x[0], x[1]); time.sleep(.9)
    def typed(s, base="Bonjour tout le mon"): t = s.text() or ""; return t[len(base):] if t.startswith(base) else "FIELD " + t
    def hold(s, key, png=None, upper=False, path=None, secs=1.0):
        """Holds the key; path: points to go through after the hold (then lifts there)."""
        guard(); s.clean()
        if upper: s.shift()
        x, y = s.keys[key][:2]; long = 2.2 if png else secs
        if path: p = s.bg("drag", "--start-x", f"{x:.1f}", "--start-y", f"{y:.1f}", "--end-x", f"{path[0]:.1f}", "--end-y", f"{path[1]:.1f}", "--hold", f"{long}", "--duration", ".5", "--steps", "25")
        else: p = s.bg("touch", "-x", f"{x:.1f}", "-y", f"{y:.1f}", "--down", "--up", "--delay", f"{long}")
        blue = None
        if png: time.sleep(1.3); s.shot(png); 
        p.wait(); time.sleep(.6)
        if png: blue = highlight(png, s.screen)
        return s.typed(), blue
def highlight(png, screen):
    """The selected option's rectangle, in points: iOS's blue over the keyboard half."""
    w0, h0 = map(int, sh("magick", "identify", "-format", "%w %h", png).stdout.split()); w, h = w0//3, h0//3; sc = w / screen["width"]; xs, ys = [], []
    px = subprocess.run(["magick", png, "-alpha", "off", "-sample", f"{w}x{h}!", "-colorspace", "sRGB", "-depth", "8", "rgb:-"], capture_output=True).stdout
    for yy in range(int(h*.35), h):
        for xx in range(w):
            o = 3*(yy*w + xx)
            if px[o] < 40 and 110 < px[o+1] < 160 and px[o+2] > 230: xs.append(xx); ys.append(yy)
    return None if len(xs) < 60 else tuple(round(v/sc, 1) for v in ((min(xs)+max(xs))/2, (min(ys)+max(ys))/2, max(xs)-min(xs), max(ys)-min(ys)))
def make(name, dev):
    guard(True); s = Pad(name, dev, runtime="iOS-26-5"); open(f"{D}/{name}.udid", "w").write(s.u); s.boot()
    sh("simslim", "on", s.u, "--keep", "com.apple.remindd", t=300); s.install(f"{B}/work/bin/KbProbe.app"); return s
def get(name):
    s = Pad(name, udid=open(f"{D}/{name}.udid").read().strip()); s.read(); return s
