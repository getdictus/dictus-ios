#!/bin/bash
# proof.sh before|after <udid>: A1 records, Dictus is frozen, the keyboard gives up, a real tap on the mic. Reminders, real Dictus keyboard.
R=<scratch>/sim; v=$1; U=$2; UDID=$U; . $R/common.sh; APP=$R/$v.app; O=$R/$v; mkdir -p $O
lg() { tail -n +$N "$L"; }
until_log() { for _ in $(seq $(($2 * 5))); do lg | grep -qE "$1" && return 0; sleep 0.2; done; echo "no log line: $1"; return 1; }
fresh
xcrun simctl launch $U $B >/dev/null; sleep 4; tapel label "Commencer mon essai gratuit"; sleep 1; xcrun simctl terminate $U $B
xcrun simctl terminate $U com.apple.reminders 2>/dev/null; xcrun simctl launch $U com.apple.reminders >/dev/null; sleep 3
tapel label Continuer >/dev/null && sleep 2; tapel label "Plus tard" >/dev/null && sleep 1.5
tapat 350 822; sleep 2.5; shot 0-new; for _ in 1 2; do labels | grep -qE "Type (français|both)" && { tapat 201 828; sleep 1.5; }; done; axe type "Rendez-vous " --udid $U >/dev/null; sleep 0.5
ui; read -r x y w h <<<"$(find_frame label "Clavier suivant" < $O/ui.json)"
[ -z "$x" ] || { gx=$(center $x $w); gy=$(center $y $h); axe batch --udid $U --step "touch -x $gx -y $gy --down" --step "sleep 1.8" --step "touch -x $gx -y $gy --up" >/dev/null; sleep 1; shot 0-menu; tapel label "Dictus, multilingue"; sleep 2.5; }
shot 0-keyboard; grep -q "<KBD>" "$L" || { echo "NO DICTUS KEYBOARD"; labels | head -40; exit 1; }
newline() { tapel label "Plus tard" >/dev/null && sleep 1; ui; F=$(find_frame id inputView < $O/ui.json); [ -n "$F" ] || { tapat 350 822; sleep 2; ui; F=$(find_frame id inputView < $O/ui.json); }; [ -n "$F" ] || { echo "PROOF INVALID: no keyboard"; labels | head -30; exit 1; }; read -r x y w h <<<"$F"; MX=$(python3 -c "print(round($x+$w-45))"); MY=$(python3 -c "print(round($y+28))"); }
newline; echo "mic at $MX $MY"
for run in ${RUNS:-1 2}; do
  O=$R/$v/run$run; mkdir -p $O; echo "--- $v run $run"
  xcrun simctl terminate $U $B 2>/dev/null; sleep 1; N=$(($(wc -l < "$L") + 1))
  PID=$(xcrun simctl launch $U $B -TEMPProof give -AppleLanguages '(fr)' | awk '{print $2}'); sleep 3; xcrun simctl launch $U com.apple.reminders >/dev/null; sleep 1.5; newline
  until_log "<APP> statusChanged .*to=recording" 8; sleep 1.5; shot 1-recording
  N0=$N; N=$(($(wc -l < "$L") + 1)); kill -STOP $PID; echo "$(date +%T) Dictus frozen"; until_log "<KBD> dictationStateReconciled" 12 || { echo "PROOF INVALID: the keyboard did not give up"; kill -CONT $PID; exit 1; }; sleep 0.8; shot 2-given-up
  N=$N0; K=$(($(lg | wc -l) + 1)); tapat $MX $MY; for _ in $(seq 15); do lg | tail -n +$K | grep -q "<KBD> keyboardMicTapped" && break; sleep 0.2; done; lg | tail -n +$K | grep -q "<KBD> keyboardMicTapped" || { echo "PROOF INVALID: mic not tapped"; kill -CONT $PID; shot invalid; exit 1; }; sleep ${THAW:-0.3}; kill -CONT $PID; echo "$(date +%T) Dictus runs again"
  sleep 1.2; shot 3-after-the-tap; sleep 4; shot 4-five-seconds-later
  [ "$(xcrun simctl spawn $U launchctl list | awk '/UIKitApplication:com.pivi.dictus\[/{print $1}')" = "$PID" ] && echo "same process" || echo "PROOF INVALID: Dictus was relaunched"
  lg > $O/log.txt; sed -n "$K,\$p" $O/log.txt | grep -q "<APP> statusChanged .*to=recording" && echo "RESULT: the new dictation records" || echo "RESULT: the new dictation is LOST"
  grep -E "statusChanged|keyboardMicTapped|Reconciled|dictationDeferred|coldStart|hostReturn|dictationStarted|cancel" $O/log.txt | cut -c1-200
done
