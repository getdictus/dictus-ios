from lib87 import *
s = get("k1387-mini"); print("width of e", s.keys["e"][2])
for l in "eao": r = [s.hold(l)[0] for _ in range(2)]; print("float", l, r, flush=True); open(f"{D}/float23.jsonl", "a").write(json.dumps([l, r], ensure_ascii=False)+"\n")
s.hold("y", f"{D}/caps/mini/float-y.png"); print("float y", s.typed())
x = s.keys["g"]; s.axe("gesture", "pinch", "-x", f"{x[0]:.0f}", "-y", f"{x[1]:.0f}", "--radius", "60", "--scale", "4", "--duration", "1"); time.sleep(2); s.open(); s.read(); print("docked again, width of e", s.keys["e"][2])
