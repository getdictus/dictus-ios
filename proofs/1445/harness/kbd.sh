#!/bin/bash
# kbd.sh <udid> <globe x> <globe y> <apple|dictus>: picks a keyboard from the globe's menu, and checks it.
export PATH=$HOME/.local/bin:$PATH; S=$(cd "$(dirname "$0")"; pwd)
which=$([ $4 = apple ] && echo "Français (France)" || echo "Dictus")
axe batch --udid $1 --step "touch -x $2 -y $3 --down" --step "sleep 1.2" --step "touch -x $2 -y $3 --up" >/dev/null; sleep 0.8
p=$(axe describe-ui --udid $1 | python3 -c '
import json,sys
def w(n):
    if (n.get("AXLabel") or "").startswith(sys.argv[1]): print(n["AXFrame"]); 
    for c in n.get("children",[]): w(c)
d=json.load(sys.stdin); [w(x) for x in (d if isinstance(d,list) else [d])]' "$which" | tail -1 | tr -d '{},' | awk '{print $1+$3/2, $2+$4/2}')
set -- $1 $2 $3 $4 $p; axe tap -x $5 -y $6 --udid $1 >/dev/null; sleep 2
xcrun simctl io $1 screenshot $S/out/kbd-now.png >/dev/null 2>&1; sips -Z 500 $S/out/kbd-now.png >/dev/null
