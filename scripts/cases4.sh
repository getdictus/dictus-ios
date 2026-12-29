# tap the mic; the instant the App Group log shows the tap, run "$1"
tap_then() {
  local n=$(($(wc -c <$LOG_FILE)+1))
  KP=$(kbd | tr '\n' ' '); SP=$(safari | tr '\n' ' '); say "keyboard pid $KP safari pid $SP"
  ( axe tap -x $MX -y $MY --tap-style physical --udid $UDID >/dev/null ) &
  python3 - "$LOG_FILE" $n "$1" $KP $SP <<'PY'
import sys,time,os,signal,datetime
log,n,mode,pids=sys.argv[1],int(sys.argv[2])-1,sys.argv[3],[int(p) for p in sys.argv[4:]]
end=time.time()+15
while time.time()<end:
    with open(log,'rb') as f: f.seek(n); d=f.read()
    if b'markRequested' in d:
        if mode=='kill':
            for p in pids: os.kill(p,signal.SIGKILL)
        if mode=='stop': os.kill(pids[0],signal.SIGSTOP)
        print(mode,'at',datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3]); sys.exit(0)
    time.sleep(0.003)
print('tap never seen'); sys.exit(1)
PY
}
new_log() { tail -c +$1 $LOG_FILE | grep -E "keyboardMicTapped|markRequested|coldStartDarwinFallback|fallbackOpenURL|statusChanged|KeyboardState.*init|dictationStarted|dictationDeferred|registerController(App|Dis)|refreshFromDefaults|watchdogReset|dictationStateReconciled|dictationMessageSet|appLaunched|coldStartURLReceived|coldStartFlagSet|hostReturn|dictationFailed|requestCancel" | cut -c1-260; }

running() { xcrun simctl spawn $UDID launchctl list | grep -q "UIKitApplication:$APP_ID\[" && echo yes || echo no; }
quit_app() { xcrun simctl terminate $UDID $APP_ID 2>/dev/null; sleep 1; }
mark() { M=$(($(wc -c <$LOG_FILE)+1)); }
end() { new_log $M > $P/$1.log; cat $P/$1.log; say "state: $(state) DictusApp running: $(running)"; }
back() { focus; sleep 3; f=$(stable_frame id inputView); say "keyboard back at ${f:-NONE}"; }
micmic() { axe tap -x $MX -y $MY --tap-style physical --udid $UDID >/dev/null; }

open_url() { # iOS asks « Ouvrir dans Dictus ? » for a URL sent from outside
  xcrun simctl openurl $UDID "$1"; local f=$(wait_for label Ouvrir 4) x y w h
  [ -n "$f" ] && { read -r x y w h <<<"$f"; axe tap -x $(center $x $w) -y $(center $y $h) --tap-style physical --udid $UDID >/dev/null; say "opened"; }; }
apppid() { pgrep -f "Devices/$UDID/.*DictusApp.app/DictusApp" | tr '\n' ' '; }
safari_front() { xcrun simctl launch $UDID com.apple.mobilesafari >/dev/null; }

micapp() { xcrun simctl spawn $UDID launchctl list | awk -v a="UIKitApplication:$APP_ID[" 'index($3,a){print $1}'; }
say "=== setup: close the trial announcement a fresh install shows once"
xcrun simctl launch $UDID $APP_ID >/dev/null
f=$(stable_frame label "Commencer mon essai gratuit") && { read -r x y w h <<<"$f"; axe tap -x $(center $x $w) -y $(center $y $h) --tap-style physical --udid $UDID >/dev/null; sleep 3; }
shot 1-home; quit_app
# I: real tap; Dictus is stopped when its launch logs $2, the request is made 31 s old, Dictus goes on
freeze() { python3 - "$LOG_FILE" $(($(wc -c <$LOG_FILE))) "$1" "$LSIM" <<'PY'
import sys,time,os,signal,subprocess,datetime
log,n,pat,lsim=sys.argv[1],int(sys.argv[2]),sys.argv[3].encode(),sys.argv[4]
end=time.time()+20
while time.time()<end:
    with open(log,'rb') as f: f.seek(n); d=f.read()
    if b'appLaunched' in d and pat in d[d.index(b'appLaunched'):]:
        o=subprocess.run(['pgrep','-x','-P',lsim,'DictusApp'],capture_output=True,text=True).stdout.split()
        for p in o: os.kill(int(p),signal.SIGSTOP)
        with open(log,'rb') as f: f.seek(n); d=f.read()
        print('stopped',o,datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3],'URL already handled:',b'coldStartURLReceived' in d,flush=True); sys.exit(0)
    time.sleep(0.002)
print('launch never seen'); sys.exit(1)
PY
}
LSIM=$(pgrep -f "launchd_sim.*$UDID" | head -1); say "launchd_sim $LSIM, Dictus found: [$(xcrun simctl launch $UDID $APP_ID >/dev/null; sleep 1; pgrep -x -P $LSIM DictusApp)]"
n=0
for pat in "trigger=launch" "appLaunchState" "trigger=launch"; do
  n=$((n+1)); say "=== I$n: request over between the overlay and the URL; Dictus stopped at « $pat »"
  quit_app; back; mark
  xcrun simctl io $UDID recordVideo --codec=h264 --force $P/I$n.mp4 >/dev/null 2>&1 & VP=$!
  sleep 1.5; freeze "$pat" > $P/I$n.freeze & FP=$!; sleep 0.3; micmic; wait $FP; cat $P/I$n.freeze
  sleep 1; shot I$n-stopped
  xcrun simctl spawn $UDID defaults write $PL dictus.keyboardRequestedAt -float $(python3 -c 'import time;print(time.time()-31)')
  for p in $(pgrep -x -P $LSIM DictusApp); do kill -CONT $p; done; say "request made 31 s old, Dictus goes on"
  sleep 5; shot I$n-later; kill -INT $VP; wait $VP; end I$n
  grep -q "dictate URL refused" $P/I$n.log && break
done
say "=== G: a valid URL, from a real mic tap, Dictus closed (filmed)"
quit_app; back; mark
xcrun simctl io $UDID recordVideo --codec=h264 --force $P/G-valid-closed.mp4 >/dev/null 2>&1 & VP=$!
sleep 2; micmic; sleep 6; shot G-valid-closed; kill -INT $VP; wait $VP; end G
say "=== H: a valid URL, from a real mic tap, Dictus already running behind Safari"
back
for n in 1 2 3; do
  xcrun simctl launch $UDID $APP_ID >/dev/null; sleep 4; mark; before=$(micapp); say "try $n, Dictus pid in front: [$before]"
  safari_front; sleep 1.3; micmic; sleep 6; shot H-valid-open; say "Dictus pid after the tap: [$(micapp)]"; end H
  [ -n "$before" ] && [ "$before" = "$(micapp)" ] && break
done
