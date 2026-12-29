#!/bin/bash
# signal.sh REPO REVIEWED3_REV — TERM reaches the parent of `bounded` before its handlers are
# in place. The parent is delayed by 2 s after the fork, here only, to make that window wide.
set -u
REPO=$1 REV=$2 BAD=0
try() { # before|after
  local src sub parent child state rc
  if [ "$1" = before ]; then src=$(git -C "$REPO" show "$REV:scripts/promote-to-appstore.sh"); else src=$(cat "$REPO/scripts/promote-to-appstore.sh"); fi
  src=$(awk '/^bounded\(\)/{p=1} p&&/setpgrp\(\$pid, \$pid\)/{print "    select undef, undef, undef, 2;"} p{print} p&&/^}/{exit}' <<<"$src")
  [ "$(grep -c 'select undef' <<<"$src")" = 1 ] || { echo "=== BAD: delay not inserted"; return 1; }
  eval "$src"
  bounded 30 /bin/sleep 12 & sub=$!
  sleep 0.7
  parent=$(pgrep -P $sub) child=$(pgrep -P "$parent")
  echo "## $1: TERM to the parent, 0.7 s after the start (command: sleep 12, limit: 30 s)"
  [ -n "$child" ] || { echo "=== BAD: no child to look at"; return 1; }
  kill -TERM "$parent"; wait $sub 2>/dev/null; rc=$?; sleep 0.5
  if kill -0 "$child" 2>/dev/null; then state="still running, parent $(ps -o ppid= -p "$child" | tr -d ' ')"; kill -KILL "$child"; else state=gone; fi
  echo "  parent ended with $rc; child: $state"
  case "$1 $state" in "before still"*"parent 1"|"after gone") echo "=== OK: as expected" ;; *) echo "=== BAD"; return 1 ;; esac
}
A=$(try before 2>/dev/null) || BAD=1; B=$(try after) || BAD=1; printf '%s\n' "$A" "$B"
if [ $BAD = 0 ]; then echo "ALL AS EXPECTED"; else echo "SOME FAILED"; fi
exit $BAD
