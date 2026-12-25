"""Another language's layout on one docked iPad: lang.py <name> <size> <en|de|fr> <portrait|landscape>"""
import sys, os; from sess import *
name, size, l, o = sys.argv[1:5]; k = {"en": "qwerty", "de": "qwertz", "fr": "azerty"}[l]; s = attach(name)
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"; d = lambda *a: sim("spawn", s.u, "defaults", "write", PL, *a)
sim("terminate", s.u, s.hostid); d("dictus.language", l); d("dictus.keyboardLayout", k); d("dictus.keyboardLayoutsByLanguage", "-dict", l, k); sim("spawn", s.u, "pkill", "-f", "DictusKeyboard"); time.sleep(1)
if l == "fr": sys.exit()
os.environ["LAYOUT"] = k; sys.argv = [sys.argv[0], name, size, o, l, "caps"]
from run4b import *
if size == "13": say("number row 1 0 -", t(K, "1", "0", "-"))
elif l == "de": say("ß", t(K, "ß"))
say("tab a", t(K, "tab", "a")) if "tab" in K else say("a", t(K, "a"))
say("flick ,", swipe(K, ",", 0, 26))
N = keymap("numbers"); t(K, "pageSwitch"); say("hold - ->", hold(N, "-"))
