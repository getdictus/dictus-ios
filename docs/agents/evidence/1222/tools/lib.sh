# lib.sh: sourced by the #1200 drivers. Needs S.
U=$(cat $S/udid)
GROUP=$(cat $S/group)
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; sleep ${HS:-4}; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
now() { date +%H:%M:%S; }
N() { xcrun simctl spawn $U notifyutil -p kbprobe.$1; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe "$@" >/dev/null; sleep 8; }
shot() { xcrun simctl io $U screenshot --display=$2 $1 >/dev/null 2>&1; }
page() { $S/bin/page $1 | awk '{print $2}'; }
# The two built-in digitizers backboardd registered last: the cover's, then the inner panel's.
senders() {
  local s=($(xcrun simctl spawn $U log show --last 2h --style compact \
    --predicate 'process == "backboardd" AND eventMessage CONTAINS "digitizer attached"' 2>/dev/null \
    | grep "eventSource: builtin" | grep -oE "sender [0-9A-F]+" | awk '{print $2}' | tail -3))
  COVER=${s[1]}; INNER=${s[2]}
}
# Taps in each panel's native portrait points: cover 466x678, inner 669x951.
tapCover() { xcrun simctl spawn $U $S/bin/simtap $(echo "$1/466" | bc -l) $(echo "$2/678" | bc -l) $COVER; sleep 1.5; }
tapInner() { xcrun simctl spawn $U $S/bin/simtap $(echo "$1/669" | bc -l) $(echo "$2/951" | bc -l) $INNER; sleep 1.5; }
# The 123 / ABC key in each posture (Duo switches off, number row off).
key_plie() { tapCover 88 620; }
key_plie_tourne() { tapCover 37 212; }      # scene 678x466 (x, y) -> cover (466 - y, x)
key_ouvert_debout() { tapInner 633 691; }   # scene 951x669 (x, y) -> inner (y, 951 - x)
key_ouvert_tourne() { tapInner 124 856; }
