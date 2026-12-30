P=/Users/pierre/.t3/scratch/dictus-933-suite/sim; B=com.pivi.dictus
. /Users/pierre/.t3/worktrees/dictus/fix-933-refused-start/.claude/skills/verify-dictus-ios/scripts/lib.sh
shot() { xcrun simctl io $U screenshot $O/$1.png >/dev/null 2>&1; echo "$(date +%T) shot $1"; }
ui() { axe describe-ui --udid $U > $O/ui.json 2>/dev/null; }
tapat() { axe tap -x $1 -y $2 --tap-style physical --udid $U >/dev/null; }
tapel() { ui; read -r x y w h <<<"$(find_frame $1 "$2" < $O/ui.json)"; [ -n "$x" ] || { echo "absent: $2"; return 1; }; tapat $(center $x $w) $(center $y $h); }
labels() { ui; python3 -c '
import json,sys
def w(n):
    f=n.get("frame",{}); l=n.get("AXLabel"); i=n.get("AXUniqueId")
    if l or i: print(n.get("type"),"|",l,"|",i,"|",*(round(f.get(k,0)) for k in ("x","y","width","height")))
    for c in n.get("children") or []: w(c)
for r in json.load(sys.stdin): w(r)' < $O/ui.json; }
appgroup() { G=$(xcrun simctl get_app_container $U $B groups | awk -F'\t' '/pivi.dictus/{print $2}'); D=$(xcrun simctl get_app_container $U $B data); P="$G/Library/Preferences/group.solutions.pivi.dictus.plist"; L="$G/dictus_debug.log"; }
fresh() { # install, onboarded, Full Access
  xcrun simctl bootstatus $U -b >/dev/null || exit 1
  xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 >/dev/null 2>&1
  xcrun simctl terminate $U $B >/dev/null 2>&1; xcrun simctl uninstall $U $B; xcrun simctl install $U $APP || exit 1; appgroup
  xcrun simctl spawn $U defaults write "$P" dictus.hasCompletedOnboarding -bool true
  T=$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/TCC/TCC.db
  sqlite3 "$T" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,flags) VALUES ('kTCCServiceKeyboardNetwork','com.pivi.dictus',0,2,2,1,0);"
  xcrun simctl spawn $U launchctl kill TERM user/foreground/com.apple.tccd
}
