"""simtype.py <udid> <grid top y> <qwerty|azerty> <taps.tsv> <png or -> <sentence>...
Types each sentence on the Dictus keyboard shown by Reminders, at the key centres of the bench, and prints the result."""
import csv, subprocess, sys, time
sys.path.insert(0, "tools/keyboard-bench")
from sim_replay import new_reminder, tree, titles
udid, top, layout, taps, png, *sentences = sys.argv[1:]
keys = {}
for r in csv.DictReader(open(taps), delimiter="\t", quoting=csv.QUOTE_NONE):
    keys.setdefault(r["intended"], (float(r["x"]), float(r["y"]) + float(top)))
keys.setdefault("j", tuple((a + b) / 2 for a, b in zip(keys["h"], keys["k"])))
# The first field after a keyboard restart loses taps while the extension loads: typed, not kept.
for i, s in enumerate(["we go to the park"] + sentences, -1):
    new_reminder(udid)
    time.sleep(1.5)
    steps = []
    for c in s + " ":
        x, y = keys["space" if c == " " else c]
        steps += ["--step", f"tap -x {x:.1f} -y {y:.1f}", "--step", "sleep 0.18"]
    subprocess.run(["axe", "batch", "--udid", udid] + steps, check=True, capture_output=True)
    time.sleep(0.6)
    if i < 0:
        continue
    print(f"{layout}\t{s}\t{[t for t in titles(tree(udid)) if t]}", flush=True)
    if png != "-":
        subprocess.run(["xcrun", "simctl", "io", udid, "screenshot", f"{png}-{i+1}.png"], capture_output=True)
