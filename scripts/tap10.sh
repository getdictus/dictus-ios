#!/bin/bash
# Under heavy.sh. The mic key of the Dictus keyboard, pressed in Safari.
. $HOME/.t3/scratch/dictus-1393/round5/common.sh; exec > >(tee $P/tap.txt) 2>&1; groups_of; . $P/keys.env
say "$(( $(date +%s) - $(cat $P/background.at) )) s since the first dictation ended; Dictus pid before [$(micapp)]"
shot 5-before-tap; f=$(axe describe-ui --udid $UDID | find_frame id inputView); say "keyboard: ${f:-NONE} (setup y=$Y)"
[ -n "$f" ] || { say "keyboard not on screen"; focus; sleep 3; shot 5b-refocused; }
mark; xcrun simctl io $UDID recordVideo --codec=h264 --force $P/tap.mp4 >/dev/null 2>&1 & VP=$!
sleep 2; mark; say "mic tapped at $MX,$MY"; ptap $MX $MY
waitlog "dictationStarted|refused|dictationFailed" 20; say "Dictus pid after [$(micapp)]"; sleep 1.5; shot 6-after-tap; say "state: $(state)"
sleep 2; kill -INT $VP; wait $VP; xcrun simctl terminate $UDID $APP_ID; say 'Dictus closed: the take is not transcribed'; tail -c +$M $LOG_FILE > $P/tap.log; cp $LOG_FILE $P/dictus_debug.log; cut -c1-260 $P/tap.log | head -90
