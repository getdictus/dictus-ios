#!/bin/bash
# Under heavy.sh. Fresh simulator, Dictus keyboard in Safari, a model, then the FIRST dictation from the real mic key.
. $HOME/.t3/scratch/dictus-1393/round5/common.sh; exec > >(tee $P/setup.txt) 2>&1
plutil -p $APP_PATH/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | grep SHA
xcrun simctl shutdown $UDID 2>/dev/null; xcrun simctl erase $UDID || exit 1; python3 $S/prefs.py $UDID
simslim on $UDID --keep com.apple.remindd >/dev/null 2>&1
xcrun simctl bootstatus $UDID -b >/dev/null || exit 1
xcrun simctl install $UDID $APP_PATH || exit 1
xcrun simctl privacy $UDID grant microphone $APP_ID || exit 1
xcrun simctl launch $UDID $APP_ID; sleep 6; xcrun simctl terminate $UDID $APP_ID; sleep 1; groups_of
xcrun simctl spawn $UDID defaults write $PL dictus.hasCompletedOnboarding -bool YES
DB=$HOME/Library/Developer/CoreSimulator/Devices/$UDID/data/Library/TCC/TCC.db
sqlite3 $DB "INSERT OR REPLACE INTO access(service,client,client_type,auth_value,auth_reason,auth_version,flags) VALUES('kTCCServiceKeyboardNetwork','$APP_ID',0,2,2,1,0);" || say "TCC write failed"
xcrun simctl spawn $UDID launchctl kill TERM user/foreground/com.apple.tccd
focus; sleep 2
for _ in 1 2 3 4; do f=$(axe describe-ui --udid $UDID | find_frame label Continuer) || break; read -r x y w h <<<"$f"; axe tap -x $(center $x $w) -y $(center $y $h) --tap-style physical --udid $UDID >/dev/null; sleep 1; done
f=$(stable_frame label "Clavier suivant") || { shot no-globe; say "no globe"; exit 1; }
read -r x y w h <<<"$f"; gx=$(center $x $w); gy=$(center $y $h)
axe batch --udid $UDID --step "touch -x $gx -y $gy --down" --step "sleep 1.8" --step "touch -x $gx -y $gy --up" >/dev/null
f=$(stable_frame label "Dictus, multilingue") || { shot no-menu; exit 1; }
read -r x y w h <<<"$f"; axe tap -x $(center $x $w) -y $(center $y $h) --tap-style physical --udid $UDID >/dev/null; sleep 3
f=$(stable_frame id inputView) || { shot no-kbd; exit 1; }
read -r X Y WW H <<<"$f"; MX=$(python3 -c "print(round($X+$WW-45))"); MY=$(python3 -c "print(round($Y+28))")
say "keyboard at $f, mic $MX,$MY; $(grep -c 'fullAccess=true' $LOG_FILE) fullAccess lines"; shot 0-keyboard
printf 'X=%s\nY=%s\nMX=%s\nMY=%s\n' $X $Y $MX $MY > $P/keys.env
say "=== a model: Small (quantifié)"
xcrun simctl launch $UDID $APP_ID >/dev/null; tl "Commencer mon essai gratuit"; sleep 3; mark
(tap_unique label Modèles RadioButton); sleep 2; (tap_unique label "Small (quantifié)"); shot 1-model
waitlog "modelLoadStateChanged from=loading to=ready" 240 || { shot 1-model-failed; exit 2; }; say "model ready"
/usr/bin/say -v Thomas -o $P/a.aiff "Bonjour, ceci est un essai." && afconvert -f WAVE -d LEI16@16000 -c 1 $P/a.aiff $P/clip.wav; ls -l $P/clip.wav
say "=== first dictation: the real mic key in Safari"
xcrun simctl terminate $UDID $APP_ID; sleep 1; focus; sleep 3; mark
xcrun simctl launch $UDID $APP_ID -DictusDebugInjectAudio $P/clip.wav >/dev/null; sleep 4
xcrun simctl launch $UDID com.apple.mobilesafari >/dev/null; sleep 1.3; say "mic tapped, Dictus pid [$(micapp)]"; ptap $MX $MY
waitlog dictationStarted 15 || { shot 2-not-started; tail -c +$M $LOG_FILE | tail -40; exit 3; }
sleep 2; shot 2-first-started; say "Dictus pid [$(micapp)]"
xcrun simctl launch $UDID com.apple.mobilesafari >/dev/null; sleep 2; shot 3-back-in-safari; axe describe-ui --udid $UDID | find_frame id inputView
say "✓ tapped"; ptap 357 $(python3 -c "print(round($Y+28))")
sleep 12; shot 4-first-done; say "state: $(state) pid [$(micapp)]"
date +%s > $P/background.at
tail -c +$M $LOG_FILE > $P/first.log; cut -c1-220 $P/first.log | tail -60
say "setup done; Safari in front, Dictus behind, simulator left on"
