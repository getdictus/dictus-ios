"""Held symbols of the 13" page: holds.py <name> <en|de|fr> <portrait|landscape>"""
import sys, os; from sess import *
name, l, o = sys.argv[1:4]; short = len(sys.argv) > 4; k = {"en": "qwerty", "de": "qwertz", "fr": "azerty"}[l]; s = attach(name)
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"; d = lambda *a: sim("spawn", s.u, "defaults", "write", PL, *a)
sim("terminate", s.u, s.hostid); d("dictus.language", l); d("dictus.keyboardLayout", k); d("dictus.keyboardLayoutsByLanguage", "-dict", l, k); sim("spawn", s.u, "pkill", "-f", "DictusKeyboard"); time.sleep(1)
os.environ["LAYOUT"] = k; sys.argv = [sys.argv[0], name, "13", o, "holds-" + l, "none"]
from run4b import *
t(K, "space", "pageSwitch"); N = keymap("numbers"); s.shot(C + "-123.png")
for c in (".&" if short else "=.?!&-"): say(f"tap {c}", t(N, c)); say(f"hold {c}", hold(N, c))
if short: sys.exit()
def slide(c, dx, dy, png=None):
    x, y = N[c][:2]; st = [f"touch -x {x:.1f} -y {y:.1f} --down", "sleep 1"]
    s.batch(*st)
    s.shot(C + f"-popup{png}.png") if png else None
    s.batch(f"touch -x {x+dx:.1f} -y {y+dy:.1f} --up"); time.sleep(.6); return s.text()
say("popup =", slide("=", 0, 0, "-equal")); say("popup .", slide(".", 0, 0, "-period")); say("popup -", slide("-", 0, 0, "-hyphen"))
for c, dx in (("-", 0), ("-", 1), ("-", 2), ("-", -1), ("=", 0)):
    x, y, w = N[c][:3]
    s.axe("drag", "--start-x", f"{x:.1f}", "--start-y", f"{y:.1f}", "--end-x", f"{x+dx*w:.1f}", "--end-y", f"{y-65:.1f}", "--hold", "1", "--duration", "0.5"); time.sleep(.6)
    say(f"hold {c}, slide up and {dx} keys", s.text())
t(K, "pageSwitch"); K = keymap()
say("letters: slow tap .", hold(K, "." if "." in K else ";", 1.0))
