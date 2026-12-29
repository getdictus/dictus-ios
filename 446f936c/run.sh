# run.sh <folder> <flow|back>: the whole path with the real keyboard, one retry of 36 s
. $WORK/common.sh; O=$WORK/$1; M=$2; mkdir -p $O; trap 'kill -INT $V 2>/dev/null; wait $V 2>/dev/null; xcrun simctl shutdown $U' EXIT
xcrun simctl bootstatus $U -b >/dev/null; appgroup
xcrun simctl launch $U com.apple.reminders >/dev/null; sleep 2; tapel label Rappel && sleep 2
mkdir -p "$D/Library/Application Support/FailedRecordings"; rm -f "$D/Library/Application Support/FailedRecordings/"*; cp $WORK/clip.wav "$D/Library/Application Support/FailedRecordings/$(uuidgen).wav"
xcrun simctl terminate $U $B 2>/dev/null; N=$(($(wc -l < "$L") + 1)); lg() { tail -n +$N "$L"; }
until_log() { for _ in $(seq $(($2 * 5))); do lg | grep -qE "$1" && return 0; sleep 0.2; done; echo "no log line: $1"; return 1; }
PID=$(xcrun simctl launch $U $B -TEMPSlowRetry YES -AppleLanguages '(fr)' | awk '{print $2}'); echo "pid $PID"; sleep 3
tapel label "Commencer mon essai gratuit" >/dev/null && sleep 2.5
xcrun simctl io $U recordVideo --codec=h264 --force $O/run.mp4 >/dev/null 2>&1 & V=$!
tapel id home.failedRecording.retry || { shot no-retry; exit 1; }; T=$SECONDS; sleep 1.5; shot 1-retry
until_log "action=retry" 3 || exit 1
K=$(($(lg | wc -l))); xcrun simctl launch $U com.apple.reminders >/dev/null
sleep 1.5; shot 2-reminders-during-the-retry
sleep 0.5; kill -STOP $PID; echo "$(date +%T) Dictus frozen, as iOS suspends it"
for _ in $(seq 100); do lg | tail -n +$K | grep -q "<KBD> statusChanged.*to=idle" && break; sleep 0.2; done; sleep 0.6; shot 3-keyboard-ready
echo "tap at $((SECONDS-T)) s"; kill -CONT $PID; sleep 0.3; tapat 357 565; until_log "<KBD> keyboardMicTapped" 3
sleep 2.5; shot 4-three-seconds-after-the-tap
if [ $M = back ]; then xcrun simctl launch $U com.apple.reminders >/dev/null; sleep 1; shot 5-back-in-reminders; fi
if [ "$1" != after ]; then for _ in $(seq 150); do lg | grep -q "<KBD> statusChanged from=requested" && break; sleep 0.2; done; sleep 0.7; shot 6-keyboard-gave-up; fi; kill -CONT $PID
until_log "action=deleted" 40; sleep 1; shot 7-retry-over; echo "retry over at $((SECONDS-T)) s"
if [ $M = flow ]; then
  xcrun simctl launch $U com.apple.reminders >/dev/null; sleep 1.2; K=$(($(lg | wc -l))); tapat 357 565; sleep 0.9; shot 8-next-tap; sleep 2; shot 9-next-tap-3-s
fi
[ "$(xcrun simctl spawn $U launchctl list | awk '/UIKitApplication:com.pivi.dictus\[/{print $1}')" = "$PID" ] && echo "same process" || echo "PROOF INVALID: Dictus was relaunched"
lg > $O/log.txt; grep -E "hostReturn|coldStartFlag|statusChanged|FailedRecording|keyboardMicTapped|dictationDeferred|dictationFailed|dictationStarted|Reconciled|watchdogReset|DarwinFallback|appLaunched|appDid|engineDarwinStart" $O/log.txt | cut -c1-190
