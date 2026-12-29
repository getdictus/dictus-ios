S=$HOME/.t3/scratch/dictus-1393; UDID=$(cat $S/udid); W=/Users/pierre/.t3/worktrees/dictus/fix-1393-expired-mic-re-73e3186407f67fb0
cd $W; . .claude/skills/verify-dictus-ios/scripts/lib.sh; set +e
P=${P:-$S/round5/tap10}; mkdir -p $P
say() { echo "[$(python3 -c 'import datetime;print(datetime.datetime.now().strftime("%H:%M:%S.%f")[:-3])')] $*"; }
shot() { xcrun simctl io $UDID screenshot $P/$1.png >/dev/null 2>&1; say "shot $1"; }
micapp() { xcrun simctl spawn $UDID launchctl list | awk -v a="UIKitApplication:$APP_ID[" 'index($3,a){print $1}'; }
state() { xcrun simctl spawn $UDID defaults read $PL 2>/dev/null | grep -E "dictationStatus|keyboardRequestID|keyboardRequestedAt|cancelledRequestID|coldStartActive" | tr -s ' \n' ' '; }
ptap() { axe tap -x $1 -y $2 --tap-style physical --udid $UDID >/dev/null; }
groups_of() { GROUP_DIR=$(xcrun simctl get_app_container $UDID $APP_ID groups | awk -F'\t' -v g=$APP_GROUP '$1==g{print $2}'); LOG_FILE=$GROUP_DIR/dictus_debug.log; PL=$GROUP_DIR/Library/Preferences/$APP_GROUP.plist; }
tl() { local f=$(stable_frame label "$1") x y w h; [ -n "$f" ] || { say "no « $1 »"; return 1; }; read -r x y w h <<<"$f"; ptap $(center $x $w) $(center $y $h); say "tapped « $1 »"; }
waitlog() { local n=0; while [ $n -lt $2 ]; do tail -c +$M $LOG_FILE | grep -qE "$1" && return 0; sleep 1; n=$((n+1)); done; say "never in the log: $1"; return 1; }
mark() { M=$(($(wc -c <$LOG_FILE)+1)); }
focus() { xcrun simctl launch $UDID com.apple.mobilesafari >/dev/null; sleep 2
  local f=$(wait_for id TabBarItemTitle 15) x y w h; [ -n "$f" ] || f=$(wait_for id URL 5); read -r x y w h <<<"$f"; ptap $(center $x $w) $(center $y $h); }
