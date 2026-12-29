#!/bin/bash
# Run under heavy.sh. Case a) of #1393 on the real extension, in MY simulator only.
# No model, no microphone permission: nothing can record.
S=$HOME/.t3/scratch/dictus-1393; UDID=$(cat $S/udid); W=/Users/pierre/.t3/worktrees/dictus/fix-1393-expired-mic-re-73e3186407f67fb0
cd $W; . .claude/skills/verify-dictus-ios/scripts/lib.sh; set +e
SIDE=$1; APP_PATH=$S/apps/$SIDE.app; P=$S/proofs/$SIDE; mkdir -p $P; exec > >(tee $P/run.txt) 2>&1
[ "$(df -g /System/Volumes/Data | awk 'END{print $4}')" -ge 30 ] || { echo "STOP under 30 GB"; exit 9; }
trap 'cp "$LOG_FILE" $P/dictus_debug.log; xcrun simctl shutdown $UDID; echo "shutdown $(date +%T)"' EXIT
say() { echo "[$(python3 -c 'import datetime;print(datetime.datetime.now().strftime("%H:%M:%S.%f")[:-3])')] $*"; }
shot() { xcrun simctl io $UDID screenshot $P/$1.png >/dev/null 2>&1; say "shot $1"; }
plutil -p $APP_PATH/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | grep SHA
xcrun simctl shutdown $UDID 2>/dev/null; xcrun simctl erase $UDID || exit 1; python3 $S/prefs.py $UDID
simslim on $UDID --keep com.apple.remindd >/dev/null 2>&1
xcrun simctl bootstatus $UDID -b >/dev/null || exit 1
xcrun simctl install $UDID $APP_PATH || exit 1
xcrun simctl launch $UDID $APP_ID; sleep 6; xcrun simctl terminate $UDID $APP_ID; sleep 1
GROUP_DIR=$(xcrun simctl get_app_container $UDID $APP_ID groups | awk -F'\t' -v g=$APP_GROUP '$1==g{print $2}')
LOG_FILE=$GROUP_DIR/dictus_debug.log; PL=$GROUP_DIR/Library/Preferences/$APP_GROUP.plist
xcrun simctl spawn $UDID defaults write $PL dictus.hasCompletedOnboarding -bool YES
DB=$HOME/Library/Developer/CoreSimulator/Devices/$UDID/data/Library/TCC/TCC.db
sqlite3 $DB "INSERT OR REPLACE INTO access(service,client,client_type,auth_value,auth_reason,auth_version,flags) VALUES('kTCCServiceKeyboardNetwork','$APP_ID',0,2,2,1,0);" || say "TCC write failed"
xcrun simctl spawn $UDID launchctl kill TERM user/foreground/com.apple.tccd
kbd() { pgrep -f "Devices/$UDID/.*DictusKeyboard.appex/DictusKeyboard"; }
safari() { pgrep -f "MobileSafari.app/MobileSafari" | while read p; do ps -E -p $p -o command= | grep -q "$UDID" && echo $p; done; }
state() { xcrun simctl spawn $UDID defaults read $PL 2>/dev/null | grep -E "dictationStatus|keyboardRequestID|cancelledRequestID|coldStartActive" | tr -s ' \n' ' '; }
focus() { # open Safari's address field; the last keyboard used comes back
  xcrun simctl launch $UDID com.apple.mobilesafari >/dev/null; sleep 2
  local f=$(wait_for id TabBarItemTitle 15); [ -n "$f" ] || f=$(wait_for id URL 5); read -r x y w h <<<"$f"
  axe tap -x $(center $x $w) -y $(center $y $h) --tap-style physical --udid $UDID >/dev/null; }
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
source ${CASES:-$S/cases.sh}
