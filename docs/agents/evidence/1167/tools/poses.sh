#!/bin/zsh
# poses.sh <label>: the current keyboard (first in the list) in the native iPad host and in the
# iPhone-only (compat) host: fresh portrait, hot to landscape, fresh landscape, hot to portrait.
# The device is turned with `rotate` (Simulator's own orientation GSEvent).
source ${0:h}/lib.sh
L=$1; OUT=$S/run/$DEV/$L; mkdir -p $OUT
R() { $S/bin/rotate $U $1; }
startlog
hosts=(native compat); [ -n "$HOSTS" ] && hosts=(${=HOSTS})
for host in $hosts; do
  b=study.kbprobe; [ $host = compat ] && b=study.kbprobe.phone
  R 1; sleep 2
  T=$(now); fresh $b;      step $host-1-fresh-portrait
  T=$(now); R 4;           step $host-2-hot-to-landscape
  T=$(now); fresh $b;      step $host-3-fresh-landscape
  T=$(now); R 1;           step $host-4-hot-to-portrait
done
xcrun simctl terminate $U study.kbprobe 2>/dev/null; xcrun simctl terminate $U study.kbprobe.phone 2>/dev/null
R 1
stoplog
