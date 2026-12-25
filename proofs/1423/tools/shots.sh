#!/bin/zsh
# shots.sh <size> <tag> <new|-> [parts] : one lock, one simulator, off at the end.
K=~/Library/Caches/k1387; export TMPDIR=$K/tmp PYTHONPYCACHEPREFIX=$K/tmp; . $K/code/lock.zsh; cd $K/code
take; python3 shots.py "$@" 2>&1; rc=$?
[ -s k1387-$1.udid ] && { U=$(cat k1387-$1.udid); xcrun simctl shutdown $U; pkill -f "hid-broker --udid $U"; }
echo "exit $rc $(date +%T)"; exit $rc
