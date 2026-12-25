"""Empty field (automatic capital), then a URL field, then the recording panel's height.
field.py <name> <mini|11|13> <portrait|landscape> <tag>"""
import sys; sys.argv = sys.argv[:5] + ["none"]
from run4b import *
s.host("-start"); K = keymap("capslock"); s.shot(C + "-autocap.png")
if size == "13": say("à at start", t(K, "À")); say("then a", t(K, "A"))
else: say("« , » at start", t(K, ",")); say("then a", t(K, "A"))
s.host("-start"); K = keymap("capslock"); say("shift off, shift on, « , »/é key", t(K, "shift")); time.sleep(.5); say("  ->", t(K, "shift", "É" if size == "13" else ","))
if "tab" in K: s.host("-start"); say("tab at start, a", t(K, "tab", "A"))
s.host("-url"); K = keymap("letters", True); s.shot(C + "-url.png"); say("url: « . » key", t(K, "."))
