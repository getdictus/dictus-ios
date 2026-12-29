#!/bin/bash
# Update over the top: the "before" build learns words, then "after" is installed on it.
source ~/.t3/scratch/1293/sim.sh
kbopen; sleep 1.5; word ^zorblax_ kuberno_ zorblax_ kuberno_ ^grokzub_ ^grokzub_ wisprix_; sleep 1.5
axe tap -x 99 -y 64 --udid $U >/dev/null; sleep 1.2; axe tap --id settings.keyboard.learnedWords --udid $U >/dev/null; sleep 1.8; rows; shot maj-1-avant; store | tee $S/proofs/maj-avant.txt
xcrun simctl install $U $S/apps/after.app; sleep 1; store | tee $S/proofs/maj-installe.txt; cmp $S/proofs/maj-avant.txt $S/proofs/maj-installe.txt && echo "same store after install"
xcrun simctl launch $U com.pivi.dictus >/dev/null; sleep 4; store > $S/proofs/maj-lance.txt; cmp $S/proofs/maj-avant.txt $S/proofs/maj-lance.txt && echo "same store after launch"; ls -la "$(G)" | grep lock
plutil -p "$(xcrun simctl get_app_container $U com.pivi.dictus app)/DictusBuildInfo.plist" | grep SHA
