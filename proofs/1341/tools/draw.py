#!/usr/bin/env python3
"""draw.py: read-only measures on the captures. Letter and icon ink inside keycaps (glyph), the
empty band above Dictus's first row with K3, and the .?123 rows (keyscan)."""
import os, subprocess
S = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R, D = f"{S}/run", f"{S}/ref/proofs/1315"
def run(tool, *a): return subprocess.run([f"{S}/bin/{tool}", *map(str, a)], capture_output=True, text=True).stdout.rstrip()
for name, png, *box in [
    ("apple air P d", f"{R}/air11/portrait-letters.png", 223.5, 970, 55, 54.5),
    ("apple air L d", f"{R}/air11/landscape-letters.png", 322.5, 548.5, 79, 72),
    ("apple pro13 P d", f"{R}/pro13/portrait-letters.png", 271, 1164, 64, 58),
    ("apple pro13 L d", f"{R}/pro13/landscape-letters.png", 361.5, 765, 84.5, 75),
    ("apple mini delete", f"{R}/mini/portrait-letters.png", 669, 881, 81, 55.5),
    ("apple air delete", f"{R}/air11/portrait-letters.png", 723.5, 906, 87.5, 55),
    ("apple pro13 delete", f"{R}/pro13/portrait-letters.png", 926, 1034, 102.5, 58),
    ("dictus mini delete", f"{D}/mini/1-fresh-portrait.png", 648.5, 1010, 101.5, 55.5),
    ("dictus air delete", f"{D}/air11/1-fresh-portrait.png", 699, 1033, 112, 55),
    ("dictus pro13 delete", f"{D}/pro13/1-fresh-portrait.png", 880.5, 1229, 148, 58),
]: print(name, run("glyph", png, 2, *box))
print("--- empty band above row 1, Dictus with K3")
for n, H, frame, top, gap in [("mini P", 1158, 413, 881, 9), ("mini L", 756, 500.5, 394, 11), ("air P", 1180, 411, 905, 9),
                              ("air L", 820, 495.2, 463.5, 11.8), ("pro13 P", 1376, 411, 1099, 7), ("pro13 L", 1032, 487, 681, 9)]:
    bar = H - frame + 55 + 52
    print(f"{n}: bar ends {bar:.1f}, row 1 starts {top}, empty {top - bar:.1f}, row gap {gap}, excess {top - bar - gap:.1f}")
print("--- .?123 rows")
for d, a, b in [("mini", 870, 1158), ("air11", 895, 1180), ("pro13", 1025, 1376)]:
    print(d); print(run("keyscan", f"{R}/{d}/portrait-123.png", 2, a, b, 3))
