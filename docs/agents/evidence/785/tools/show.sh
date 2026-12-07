#!/bin/zsh
# show.sh <HH:MM:SS> [extra-regex]: relevant lines of the stream after a time
S=${0:h}
awk -v t="$1" '{ split($2,a,"."); if (a[1] >= t) print }' $S/stream.log | grep -E "computeKbHeight|heightRecalc|orientationMismatch|numberRowMismatch|Cache_eval|viewWillTransition|reloadLayout_begin|layoutSnapshot_2000ms|viewDidAppear_settled|KBPROBE kb Did(Show|Hide)|sceneGeometry|KBPROBE state why=(kb:DidShow|sceneGeometry|transitionDone)|keyboardDidAppear|keyboardDidDisappear|viewWillAppear|traitCollectionDidChange${2:+|$2}" | sed -E 's/^[0-9-]+ //; s/\[com.pivi.dictus:keyboard\] diagnosticProbe component=KeyboardViewController //; s/\[kbprobe:probe\] //' | cut -c1-460
