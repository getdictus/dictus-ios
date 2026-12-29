#!/bin/bash
# trace.sh <udid> <name> <trace app> <host app> <return x> <y>: one held return on the base plus trace.patch, with the view's trace.
S=$(cd "$(dirname "$0")"; pwd); U=$1; xcrun simctl boot $U; xcrun simctl bootstatus $U >/dev/null
xcrun simctl install $U "$3"; xcrun simctl install $U "$4"; xcrun simctl launch $U local.returnhost -mode view >/dev/null; sleep 6
xcrun simctl spawn $U log stream --predicate 'category == "t1437"' > "$S/../runs/trace/$2.log" 2>/dev/null & T=$!; sleep 2
"$S/gesture.sh" $U "$S/../runs/trace/$2" hold 1 $5 $6 1.2; sleep 1; kill $T; xcrun simctl shutdown $U; cut -c1-25,90- "$S/../runs/trace/$2.log"
