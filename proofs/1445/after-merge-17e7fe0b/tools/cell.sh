#!/bin/bash
# cell.sh <udid> <x> <y> <out> <NO|YES|-> <what> <expect>: one cell, under heavy.sh. "-" is Apple's keyboard, already chosen.
S=$(cd "$(dirname "$0")"; pwd); U=$1 O=$S/out/$4; mkdir -p $O
xcrun simctl terminate $U local.trackpadhost 2>/dev/null; [ "$5" = - ] || $S/h/switch.sh $U $5 || exit 1
xcrun simctl launch $U local.trackpadhost -field NO >/dev/null; sleep 4; xcrun simctl io $U screenshot $O/start.png >/dev/null 2>&1; sips -Z 700 $O/start.png >/dev/null
plutil -extract GitCommitSHA raw "$(xcrun simctl get_app_container $U com.pivi.dictus)/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist" | tee $O/build.txt
python3 $S/h/measure2.py $U $2 $3 $O $([ "$5" = - ] && echo apple || echo dictus) $6 $7 ${8:+"$8"} >> $O/stdout.txt 2>&1; rc=$?
echo "$4 exit $rc $(date +%T) $(df -k /System/Volumes/Data | awk 'END{printf "free %.2f GiB",$4/1048576}')"; exit $rc
