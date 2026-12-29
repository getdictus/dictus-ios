# Helpers for the iPad run. source me.
S=~/.t3/scratch/1293; U=$(cat $S/udid)
G() { xcrun simctl get_app_container $U com.pivi.dictus groups | awk -F'\t' '$1=="group.solutions.pivi.dictus"{print $2}'; }
shot() { xcrun simctl io $U screenshot "$S/proofs/$1.png" >/dev/null 2>&1; echo "shot $1"; }
labels() { axe describe-ui --udid $U 2>/dev/null | python3 -c '
import json,sys
def w(n):
    f=n["frame"] if "frame" in n else {}
    t=n.get("AXLabel") or n.get("AXUniqueId")
    if t: print(n.get("type"),"|",n.get("AXLabel"),"|",n.get("AXUniqueId"),"|",n.get("AXValue"),"|",[round(f.get(k,0)) for k in ("x","y","width","height")])
    for c in n.get("children") or []: w(c)
d=json.load(sys.stdin)
for n in d: w(n)'; }
store() { # the four keys, read from inside the device through cfprefsd
  xcrun simctl spawn $U defaults export "$(G)/Library/Preferences/group.solutions.pivi.dictus" - | python3 -c '
import plistlib,sys,datetime
d=plistlib.loads(sys.stdin.buffer.read())
for k in ("dictus.userDictionary","dictus.userDictionary.lastUsed","dictus.userDictionary.casing","dictus.userDictionary.pending"): print(k,dict(sorted(d.get(k,{}).items())))'; }
word() { python3 - "$U" "$@" <<'PY'
import sys,subprocess
u=sys.argv[1]; k={}
for r,y,xs in (("azertyuiop",932,[86,141,196,251,306,361,416,471,526,581]),("qsdfghjklm",996,[102,157,212,267,322,377,432,487,542,597]),("wxcvbn",1060,[141,196,251,306,361,416])):
    for c,x in zip(r,xs): k[c]=(round(x*1.18),y)
k["_"]=(415,1124); k["^"]=(68,1060)
a=["axe","batch","--udid",u]
for w in sys.argv[2:]:
    for c in w: a+=["--step",f"tap -x {k[c][0]} -y {k[c][1]}","--step","sleep 0.09"]
r=subprocess.run(a,capture_output=True,text=True); print("typed",sys.argv[2:],r.returncode,r.stderr[-200:])
PY
}
small() { sips -Z 1000 $S/proofs/$1.png --out /private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-fix-1293-dictionary-two-852bd2913302ce62/8f8a8cf0-eb76-498c-90b5-a3e5b22b3f9c/scratchpad/$1.png >/dev/null; }
kbopen() { axe tap -x 766 -y 486 --udid $U >/dev/null; sleep 1.8; }   # new reminder: the keyboard comes up
kbup() { labels | grep -q SystemInputAssistantView && echo "keyboard UP" || echo "keyboard DOWN"; }
openlist() { # Dictus window at Réglages › Clavier
  for i in $(seq 8); do labels | grep -q "learnedWords |" && break; axe swipe --start-x 200 --start-y 560 --end-x 200 --end-y 260 --duration 0.3 --udid $U >/dev/null; sleep .4; done
  sleep .6; axe tap --id settings.keyboard.learnedWords --udid $U >/dev/null; sleep 1.8; }
rows() { labels | grep -oE "learnedWords\.(row\.[^ ]+|empty)" | sort -u | tr '\n' ' '; echo; }
klog() { grep -aE "component=KeyboardViewController.*action=(viewDidDisappear|viewWillAppear_after)" "$(G)/dictus_debug.log" | tail -${1:-2} | sed -E 's/.*T([0-9:]+)Z.*instanceID=([0-9A-F]+) action=([A-Za-z_]+).*/  kbd \1 \2 \3/'; }
