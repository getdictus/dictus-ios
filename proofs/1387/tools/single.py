"""Popups with one option, and three tries of what surprised. single.py <sim>"""
from lib87 import *
s = get(sys.argv[1]); out = open(f"{D}/single.jsonl", "a")
def row(where, name, r): print(where, name, r, flush=True); out.write(json.dumps([where, name, r], ensure_ascii=False)+"\n"); out.flush()
for lang, single, more in (("fr", "y", ""), ("es", "n", "s"), ("de", "y", "us")):
    s.lang(lang); s.read(); x, y = s.keys[single][:2]
    row(lang, single + " lift", [s.hold(single)[0] for _ in range(3)])
    row(lang, single + " slide up onto the option", [s.hold(single, path=(x, y-74))[0] for _ in range(3)])
    for m in more: row(lang, m + " lift", [s.hold(m)[0] for _ in range(3 if lang == "es" else 2)])
print("FIN", time.strftime("%T"))
