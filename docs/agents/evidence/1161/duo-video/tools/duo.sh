# duo.sh: shared functions for the #1161 proofs (sourced). B = this build/ folder.
B=${B:-/Users/pierre/.t3/worktrees/dictus/feature-1157-duo-key-pl-f8def5960ca554f3/build}
U=$(cat $B/udid)
OUT=$B/proofs; mkdir -p $OUT
GROUP=$(xcrun simctl get_app_container $U com.pivi.dictus group.solutions.pivi.dictus)
H() { xcrun simctl spawn $U $B/tools/hinge "$@" >/dev/null; sleep 3; }
sw() { xcrun simctl spawn $U defaults write $GROUP/Library/Preferences/group.solutions.pivi.dictus dictus.keyboard.duoKeyPlane -bool $([ $1 = on ] && echo YES || echo NO); }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep 8; }
shot() { sleep 1; xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1; echo $1; }
# Taps on the inner panel (the only display hosttap reaches). Wide pose: a point (x, y) of the
# 951x669 scene is (y, 951 - x) on the panel's portrait frame. Tall pose: the point itself.
TW() { $B/tools/hosttap $U $2 $((951 - $1)) 669 951; sleep 1.5; }
TT() { $B/tools/hosttap $U $1 $2 669 951; sleep 1.5; }
# Postures.
cover() { H rotate portrait; H angle 0; }
coverturned() { H rotate portrait; H angle 0; H rotate landscape-left; }
upright() { H rotate portrait; H angle 180; }
turned() { H rotate portrait; H angle 180; H rotate landscape-left; }
