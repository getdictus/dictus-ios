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
WAITS=${WAITS:-40}
XX=$(python3 -c "print(round($X+45))")

say "=== A: mic tap, keyboard and host killed before 500 ms, reopened ${WAITS}s later"
quit_app; mark; tap_then kill; sleep 1; say "keyboard after kill: [$(kbd)] $(state)"
sleep $WAITS; say "before reopening: $(state)"; focus
for i in 1 2 3 4; do shot A-reopened-$i; sleep 0.8; done; sleep 6; shot A-later; end A

say "=== B: normal mic tap"
quit_app; back; mark; micmic; sleep 1; shot B-after-tap; sleep 6; shot B-later; end B

say "=== C: mic, cancel at once, then mic again"
quit_app; back; mark
axe batch --udid $UDID --step "touch -x $MX -y $MY --down" --step "sleep 0.03" --step "touch -x $MX -y $MY --up" --step "sleep 0.15" --step "touch -x $XX -y $MY --down" --step "sleep 0.03" --step "touch -x $XX -y $MY --up" >/dev/null
sleep 1.7; shot C-after-cancel; say "after cancel: $(state) DictusApp running: $(running)"; micmic; sleep 1; shot C-after-second-tap; sleep 6; end C

say "=== D: mic tap, keyboard suspended before 500 ms, resumed ${WAITS}s later"
quit_app; back; mark; tap_then stop; sleep $WAITS; say "before resuming: $(state) DictusApp running: $(running)"
kill -CONT ${KP%% *}; say "resumed"; sleep 2; shot D-resumed; sleep 5; shot D-later; end D

open_url() { # iOS asks « Ouvrir dans Dictus ? » for a URL sent from outside
  xcrun simctl openurl $UDID "$1"; local f=$(wait_for label Ouvrir 4) x y w h
  [ -n "$f" ] && { read -r x y w h <<<"$f"; axe tap -x $(center $x $w) -y $(center $y $h) --tap-style physical --udid $UDID >/dev/null; say "opened"; }; }

say "=== E: the keyboard's URL refused (the request D left, over 30 s old), Dictus closed, then Dictus already running behind Safari"
quit_app; mark; say "before the URL: $(state)"
open_url "dictus://dictate?source=keyboard"; sleep 5; shot E-refused-closed; say "$(state)"
xcrun simctl launch $UDID com.apple.mobilesafari >/dev/null; sleep 3; say "Safari in front, DictusApp running: $(running)"
open_url "dictus://dictate?source=keyboard"; sleep 5; shot E-refused-open; end E

say "=== F: the widget's URL with the same old request stored"
quit_app; mark; open_url "dictus://dictate"; sleep 4; shot F-widget; end F

say "=== G: a valid URL, from a real mic tap, Dictus closed (filmed)"
quit_app; back; mark
xcrun simctl io $UDID recordVideo --codec=h264 --force $P/G-valid-closed.mp4 >/dev/null 2>&1 & VP=$!
sleep 2; micmic; sleep 6; shot G-valid-closed; kill -INT $VP; wait $VP; end G

say "=== H: a valid URL, from a real mic tap, Dictus already running behind Safari"
back; mark; say "DictusApp running before the tap: $(running)"; micmic; sleep 6; shot H-valid-open; end H
