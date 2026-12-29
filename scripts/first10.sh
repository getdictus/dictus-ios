#!/bin/bash
# Under heavy.sh. Model ready, Dictus open: the FIRST dictation, from the real mic key in Safari, then ✓.
. $HOME/.t3/scratch/dictus-1393/round5/common.sh; exec > >(tee $P/first.txt) 2>&1; groups_of; . $P/keys.env
say "Dictus pid [$(micapp)]"; mark
focus; sleep 3; f=$(stable_frame id inputView); say "keyboard ${f:-NONE}"; [ -n "$f" ] || { shot 2-no-keyboard; exit 1; }
say "mic tapped, Dictus pid [$(micapp)]"; ptap $MX $MY
waitlog dictationStarted 15 || { shot 2-not-started; tail -c +$M $LOG_FILE | tail -40; exit 3; }
sleep 2; shot 2-first-started; say "Dictus pid [$(micapp)]"
xcrun simctl launch $UDID com.apple.mobilesafari >/dev/null; sleep 2; shot 3-back-in-safari; axe describe-ui --udid $UDID | find_frame id inputView
say "✓ tapped"; ptap 357 $(python3 -c "print(round($Y+28))")
sleep 12; shot 4-first-done; say "state: $(state) pid [$(micapp)]"
date +%s > $P/background.at
tail -c +$M $LOG_FILE > $P/first.log; cut -c1-220 $P/first.log | tail -60
say "setup done; Safari in front, Dictus behind, simulator left on"
