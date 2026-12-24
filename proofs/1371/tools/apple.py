"""Apple's own iPad mini keyboard in English, Spanish and German: letters, shift, caps lock, 123, #+=."""
import json, os, plistlib, subprocess, time
S = os.path.dirname(os.path.abspath(__file__)); O = f"{S}/apple-lang"; os.makedirs(O, exist_ok=True)
def sh(*a, t=120): return subprocess.run(a, capture_output=True, text=True, timeout=t)
U = sh("xcrun", "simctl", "create", "k4a-apple-mini", "com.apple.CoreSimulator.SimDeviceType.iPad-mini-A20-Pro", "com.apple.CoreSimulator.SimRuntime.iOS-27-2").stdout.strip()
print("udid", U, flush=True)
G = os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{U}/data/Library/Preferences/.GlobalPreferences.plist")
def keys():
    r = sh("axe", "describe-ui", "--udid", U)
    if r.returncode or not r.stdout.strip(): return []
    out = []
    def walk(n):
        for x in n if isinstance(n, list) else [n]:
            f = x.get("frame") or {}; l = x.get("AXLabel") or ""
            if f.get("width", 0) > 20 and f.get("width") < 700 and f.get("y", 0) > 860 and l.strip(): out.append((round(f["y"]), f["x"], f["width"], l))
            walk(x.get("children") or [])
    walk(json.loads(r.stdout)); return sorted(set(out))
def show(name):
    time.sleep(1.2); k = keys(); print(f"== {name}")
    for y in sorted({a[0] for a in k}): print("  ", "  ".join(f"{l}[{x:g},{w:g}]" for yy, x, w, l in k if yy == y))
    sh("xcrun", "simctl", "io", U, "screenshot", f"{O}/{name}.png"); print(flush=True)
def tap(x, y): sh("axe", "tap", "-x", str(x), "-y", str(y), "--udid", U)
try:
    sh("simslim", "on", U, "--keep", "com.apple.remindd")
    for lang, kb in (("en", "en_US@sw=QWERTY;hw=Automatic"), ("es", "es_ES@sw=QWERTY-Spanish;hw=Automatic"), ("de", "de_DE@sw=QWERTZ-German;hw=Automatic"), ("fr", "fr_FR@sw=AZERTY-French;hw=Automatic")):
        sh("xcrun", "simctl", "shutdown", U)
        d = plistlib.load(open(G, "rb")) if os.path.exists(G) else {}
        d.update(AppleKeyboards=[kb, "emoji@sw=Emoji"], AppleKeyboardsExpanded=1, AppleLanguages=[lang], AppleLocale=kb[:5])
        os.makedirs(os.path.dirname(G), exist_ok=True); plistlib.dump(d, open(G, "wb"))
        sh("xcrun", "simctl", "bootstatus", U, "-b", t=400); sh("xcrun", "simctl", "install", U, f"{S}/work/bin/KbProbe.app")
        sh("xcrun", "simctl", "launch", U, "study.kbprobe")
        for _ in range(40):
            if len(keys()) > 25: break
            time.sleep(1)
        else: sh("xcrun", "simctl", "io", U, "screenshot", f"{O}/{lang}-fail.png"); print("no keyboard", lang)
        time.sleep(3); show(f"{lang}-letters")
        tap(35, 1037); show(f"{lang}-shift"); tap(35, 1037); time.sleep(1.5)
        sh("axe", "batch", "--udid", U, "--step", "tap -x 35 -y 1037", "--step", "tap -x 35 -y 1037"); show(f"{lang}-caps"); tap(35, 1037); time.sleep(1)
        tap(105, 1100); show(f"{lang}-123"); tap(35, 1037); show(f"{lang}-symbols")
finally:
    sh("xcrun", "simctl", "shutdown", U); print(sh("xcrun", "simctl", "delete", U))
