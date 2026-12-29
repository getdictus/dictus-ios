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

say "=== setup: close the trial announcement a fresh install shows once"
xcrun simctl launch $UDID $APP_ID >/dev/null
f=$(stable_frame label "Commencer mon essai gratuit") && { read -r x y w h <<<"$f"; axe tap -x $(center $x $w) -y $(center $y $h) --tap-style physical --udid $UDID >/dev/null; sleep 3; }
shot 1-home; quit_app

say "=== H: a valid URL, from a real mic tap, Dictus already running behind Safari"
back
for n in 1 2 3; do
  xcrun simctl launch $UDID $APP_ID >/dev/null; sleep 4; mark; before=$(apppid); say "try $n, Dictus pid in front: [$before]"
  safari_front; sleep 1.3; say "Safari in front, Dictus pid: [$(apppid)]"; micmic; sleep 6; shot H-valid-open-$n; say "Dictus pid after the tap: [$(apppid)]"; end H$n
  [ "$before" = "$(apppid)" ] && break
done
say "=== how long Dictus lives behind Safari"
quit_app; xcrun simctl launch $UDID $APP_ID >/dev/null; sleep 4; safari_front
for t in 1 2 3 4 5 6 8 10; do sleep 1; say "[$(apppid)]"; done
xcrun simctl spawn $UDID log show --last 40s --style compact --predicate '(process == "runningboardd" OR process == "SpringBoard") AND eventMessage CONTAINS "com.pivi.dictus"' 2>/dev/null | grep -iE "terminat|exit|suspend|kill|dead" | cut -c1-400 | tail -25
