"""Dictus, French 13": what space, return and tab do to a mistyped word, and tab to a right one. tab6.py <name>"""
import sys, os; from sess import *
s = attach(sys.argv[1]); sys.argv = [sys.argv[0], sys.argv[1], "13", "portrait", "tab-fr", "none"]; os.environ["LAYOUT"] = "azerty"
from run4b import *
for w, k in (("bureai", "space"), ("bureai", "returnKey"), ("bureai", "tab"), ("bureai", "tab"), ("bureai", "tab"), ("prendrr", "tab"), ("bureau", "tab"), ("maison", "tab")):
    t(K, "space")
    for c in w: s.tap(*K[c][:2]); time.sleep(.12)
    time.sleep(.5); b = s.text(); t(K, k); time.sleep(.4); print(f"  {w} + {k}: {b[-16:]!r} -> {s.text()[-16:]!r}", flush=True)
s.shot(C + "-after.png")
